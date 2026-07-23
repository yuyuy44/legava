/// 音频播放服务 - 对应原 Android 项目的 service/AudioPlayService.kt
///
/// 负责音频文件的播放控制、媒体会话管理、音频焦点、唤醒锁、通知栏、定时器等
///
/// 在 Flutter 中，此服务作为协调器：
/// - 播放控制委托给 AudioPlayNotifier（models/audio_play.dart，使用 media_kit Player）
/// - MediaSession/通知栏委托给 LegavaAudioHandler（services/audio_service_handler.dart）
/// - 音频焦点通过 audio_session 包管理
/// - WakeLock 通过 wakelock_plus 包管理
library;

import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:audio_service/audio_service.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'package:legava_flutter/constants/constants.dart';
import 'package:legava_flutter/constants/event_bus.dart' as event_constants;
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/models/analyze_rule/analyze_url.dart';
import 'package:legava_flutter/models/audio_play.dart';
import 'package:legava_flutter/services/audio_service_handler.dart';
import 'package:legava_flutter/utils/event_bus_extensions.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

/// 音频播放服务
///
/// 对应原 Android 项目的 AudioPlayService.kt
///
/// 功能：
/// 1. MediaSession 集成（媒体项元数据、媒体按钮事件）
/// 2. AudioFocus 处理（请求/丢失/恢复）
/// 3. WakeLock（播放时保持 CPU 唤醒）
/// 4. 通知栏媒体控制
/// 5. 定时器功能（doDs）
/// 6. upPlayProgress（播放进度上报至数据库）
/// 7. IntentAction 处理
/// 8. AnalyzeUrl 媒体源集成
/// 9. 静态接口（isRun/pause/timeMinute/url）
class AudioPlayService {
  static final AudioPlayService _instance = AudioPlayService._internal();
  factory AudioPlayService() => _instance;
  AudioPlayService._internal();

  // ==================== 静态接口（对应原项目 companion object）====================

  /// 是否正在运行（对应原项目 companion object: var isRun）
  static bool isRun = false;

  /// 定时分钟数（对应原项目 companion object: var timeMinute）
  /// 0 = 不停止, >0 = 按时间停止（倒计时分钟数）
  static int timeMinute = 0;

  /// 当前播放URL（对应原项目 companion object: var url）
  static String url = '';

  /// 暂停播放（静态方法，对应原项目 IntentAction.pause）
  static Future<void> pause() async {
    await _instance._pause();
  }

  // ==================== 内部状态（对应原项目私有字段）====================

  /// 是否暂停（对应原项目 var pause）
  bool _isPaused = true;

  /// 当前播放位置（毫秒，对应原项目 position）
  int _position = 0;

  /// 播放速度（对应原项目 playSpeed）
  double _playSpeed = 1.0;

  /// 音频焦点获得后是否需要恢复播放（对应原项目 needResumeOnAudioFocusGain）
  bool _needResumeOnAudioFocusGain = false;

  /// 封面URL（对应原项目 cover）
  String? _coverUrl;

  // ==================== 音频会话相关（对应原项目 AudioFocus）====================

  /// 音频会话实例
  AudioSession? _audioSession;

  /// 音频会话是否已初始化
  bool _audioSessionInitialized = false;

  /// 音频中断事件订阅（对应原项目 onAudioFocusChange）
  StreamSubscription<AudioInterruptionEvent>? _audioInterruptionSubscription;

  /// becomingNoisy 事件订阅（对应原项目 initBroadcastReceiver ACTION_AUDIO_BECOMING_NOISY）
  StreamSubscription<void>? _becomingNoisySubscription;

  // ==================== 定时任务（对应原项目 dsJob / upPlayProgressJob）====================

  /// 定时器任务（对应原项目 dsJob）
  Timer? _dsJob;

  /// 播放进度上报任务（对应原项目 upPlayProgressJob）
  Timer? _upPlayProgressJob;

  // ==================== MediaSession / 通知栏 ====================

  /// LegavaAudioHandler 引用（用于 MediaSession/通知栏，对应原项目 mediaSessionCompat）
  LegavaAudioHandler? _audioHandler;

  // ==================== 静态 getter ====================

  /// 是否暂停
  static bool get isPaused => _instance._isPaused;

  /// 当前播放位置（毫秒）
  static int get position => _instance._position;

  /// 播放速度
  static double get playSpeed => _instance._playSpeed;

  // ==================== AudioPlayNotifier 访问 ====================

  /// 获取 AudioPlayNotifier 实例（对应原项目 AudioPlay object）
  ///
  /// AudioPlayNotifier 是 Riverpod StateNotifier，需通过 Provider 初始化后才能访问
  AudioPlayNotifier? get _audioPlay {
    try {
      return AudioPlayNotifier.instance;
    } catch (_) {
      return null;
    }
  }

  /// 设置 LegavaAudioHandler（在 main.dart 初始化后调用）
  ///
  /// 对应原项目 AudioPlay.registerService(this)
  void setAudioHandler(LegavaAudioHandler handler) {
    _audioHandler = handler;
  }

  // ==================== 生命周期（对应原项目 onCreate / onDestroy）====================

  /// 初始化服务（对应原项目 onCreate）
  Future<void> onCreate() async {
    isRun = true;
    _isPaused = false;

    // 初始化音频会话（AudioFocus + becomingNoisy 监听）
    await _initAudioSession();

    // 初始化 MediaSession（Flutter 中由 LegavaAudioHandler 管理）
    _initMediaSession();

    // 更新媒体会话播放状态
    _upMediaSessionPlaybackState(isPlaying: true);

    // 注册播放器事件回调（对应原项目 exoPlayer.addListener(this)）
    // 将 AudioPlayNotifier 的 _player.stream 事件转发到服务层处理
    final audioPlay = _audioPlay;
    if (audioPlay != null) {
      audioPlay.setOnError(onPlayerError);
      audioPlay.setOnPlaybackEnded(onPlaybackEnded);
    }

    // 启动定时器
    doDs();

    // 加载封面并更新元数据
    await _loadCoverAndMetadata();
  }

  /// 销毁服务（对应原项目 onDestroy）
  Future<void> onDestroy() async {
    // 释放 WakeLock
    await _releaseWakeLock();

    isRun = false;

    // 放弃音频焦点
    await _abandonFocus();

    // 取消定时任务
    _dsJob?.cancel();
    _dsJob = null;
    _upPlayProgressJob?.cancel();
    _upPlayProgressJob = null;

    // 取消音频会话订阅
    await _audioInterruptionSubscription?.cancel();
    _audioInterruptionSubscription = null;
    await _becomingNoisySubscription?.cancel();
    _becomingNoisySubscription = null;

    // 更新媒体会话播放状态
    _upMediaSessionPlaybackState(isPlaying: false);

    // 发送停止状态事件
    eventBus.emit(event_constants.EventBus.audioState, Status.stop);
  }

  // ==================== IntentAction 处理（对应原项目 onStartCommand）====================

  /// 处理 IntentAction（对应原项目 onStartCommand）
  ///
  /// [action] IntentAction 常量
  /// [extras] 附加参数（对应原项目 Intent extras）
  Future<void> handleAction(String action, {Map<String, dynamic>? extras}) async {
    final audioPlay = _audioPlay;
    if (audioPlay == null) {
      AppLog().put('AudioPlayNotifier 未初始化，无法处理 action: $action');
      return;
    }

    switch (action) {
      case IntentAction.play:
        // 播放当前章节（保留位置，对应原项目 IntentAction.play）
        await audioPlay.stopPlay();
        _upPlayProgressJob?.cancel();
        _isPaused = false;
        _position = audioPlay.currentState.durChapterPos;
        url = audioPlay.currentState.currentPlayUrl ?? '';
        await _play();
        break;

      case IntentAction.playNew:
        // 从头播放新章节（对应原项目 IntentAction.playNew）
        await audioPlay.stopPlay();
        _upPlayProgressJob?.cancel();
        _isPaused = false;
        _position = 0;
        url = audioPlay.currentState.currentPlayUrl ?? '';
        await _play();
        break;

      case IntentAction.stopPlay:
        // 停止播放（对应原项目 IntentAction.stopPlay）
        await audioPlay.stopPlay();
        _upPlayProgressJob?.cancel();
        eventBus.emit(event_constants.EventBus.audioState, Status.stop);
        break;

      case IntentAction.pause:
        // 暂停（对应原项目 IntentAction.pause）
        await _pause();
        break;

      case IntentAction.resume:
        // 恢复（对应原项目 IntentAction.resume）
        await _resume();
        break;

      case IntentAction.prev:
        // 上一曲（对应原项目 IntentAction.prev）
        await audioPlay.prev();
        break;

      case IntentAction.next:
        // 下一曲（对应原项目 IntentAction.next）
        await audioPlay.next();
        break;

      case IntentAction.adjustSpeed:
        // 调整播放速度（对应原项目 IntentAction.adjustSpeed）
        final adjust = (extras?['adjust'] ?? 1.0) as double;
        _upSpeed(adjust);
        break;

      case IntentAction.addTimer:
        // 添加定时器（对应原项目 IntentAction.addTimer）
        _addTimer();
        break;

      case IntentAction.setTimer:
        // 设置定时器（对应原项目 IntentAction.setTimer）
        final minute = (extras?['minute'] ?? 0) as int;
        _setTimer(minute);
        break;

      case IntentAction.adjustProgress:
        // 调整进度（对应原项目 IntentAction.adjustProgress）
        final pos = (extras?['position'] ?? _position) as int;
        await _adjustProgress(pos);
        break;

      case IntentAction.stop:
        // 停止服务（对应原项目 IntentAction.stop -> stopSelf()）
        await onDestroy();
        break;
    }
  }

  // ==================== 播放控制（对应原项目 play / pause / resume）====================

  /// 播放音频（对应原项目 play()）
  Future<void> _play() async {
    // 获取 WakeLock
    await _acquireWakeLock();

    // 更新通知栏
    _upAudioPlayNotification();

    // 请求音频焦点
    if (!await _requestFocus()) {
      return;
    }

    final audioPlay = _audioPlay;
    if (audioPlay == null) return;

    try {
      // 发送停止状态（对应原项目 AudioPlay.status = Status.STOP）
      eventBus.emit(event_constants.EventBus.audioState, Status.stop);
      _upPlayProgressJob?.cancel();

      final playUrl = audioPlay.currentState.currentPlayUrl;
      if (playUrl == null || playUrl.isEmpty) {
        // URL 为空，加载播放地址（对应原项目 resume() 中 url.isEmpty 判断）
        await audioPlay.loadOrUpPlayUrl();
        return;
      }

      url = playUrl;

      // 通过 AnalyzeUrl 解析媒体地址（处理重定向和 Header）
      final headers = await _resolveMediaItem(playUrl);

      // 调用 AudioPlayNotifier 播放（传递解析后的 Header）
      await audioPlay.play(headers: headers);

      // 启动进度上报
      _upPlayProgress();
    } catch (e) {
      AppLog().put('播放出错\n$e', error: e);
      await onDestroy();
    }
  }

  /// 通过 AnalyzeUrl 解析媒体地址（对应原项目 AnalyzeUrl.getMediaItem()）
  ///
  /// 处理重定向和 Header，返回解析后的 HTTP 请求头供 [AudioPlayNotifier._doPlay] 使用。
  /// 对应原项目 `exoPlayer.setMediaItem(analyzeUrl.getMediaItem())` 中的 Header 传递。
  ///
  /// 返回 null 表示无需 Header（book/bookSource/chapter 缺失或解析失败时回退到无 Header 播放）。
  Future<Map<String, String>?> _resolveMediaItem(String playUrl) async {
    final audioPlay = _audioPlay;
    if (audioPlay == null) return null;

    final book = audioPlay.currentState.book;
    final bookSource = audioPlay.currentState.bookSource;
    final chapter = audioPlay.currentState.currentChapter;

    if (book == null || bookSource == null || chapter == null) {
      // 无书源信息时无法解析 Header，回退到无 Header 播放（对应原项目会抛 NPE，Flutter 容错）
      return null;
    }

    try {
      // 构造 AnalyzeUrl（对应原项目 AnalyzeUrl(url, source, ruleData, chapter)）
      final analyzeUrl = AnalyzeUrl(
        mUrl: playUrl,
        source: bookSource,
        ruleData: book,
        chapter: chapter,
      );

      // 获取解析后的 URL 和 Header（对应原项目 analyzeUrl.getMediaItem()）
      // AnalyzeUrl 构造函数同步处理 URL，设置 cookie 和 header
      url = analyzeUrl.url;
      final headers = analyzeUrl.headerMap;

      if (headers.isNotEmpty) {
        AppLog().putDebug(
          'AnalyzeUrl 解析到 Header: ${headers.keys.join(", ")}',
        );
        return headers;
      }
      return null;
    } catch (e) {
      AppLog().put('AnalyzeUrl 解析媒体地址出错\n$e', error: e);
      return null;
    }
  }

  /// 暂停播放（对应原项目 pause(abandonFocus: Boolean = true)）
  Future<void> _pause({bool abandonFocus = true}) async {
    // 释放 WakeLock
    await _releaseWakeLock();

    try {
      _isPaused = true;

      if (abandonFocus) {
        await _abandonFocus();
      }

      _upPlayProgressJob?.cancel();
      _upPlayProgressJob = null;

      final audioPlay = _audioPlay;
      if (audioPlay != null) {
        // 保存当前位置（对应原项目 position = exoPlayer.currentPosition.toInt()）
        _position = audioPlay.currentState.durChapterPos;
        await audioPlay.pause();
      }

      _upMediaSessionPlaybackState(isPlaying: false);
      eventBus.emit(event_constants.EventBus.audioState, Status.pause);
      _upAudioPlayNotification();
    } catch (e) {
      AppLog().put('暂停出错\n$e', error: e);
    }
  }

  /// 恢复播放（对应原项目 resume()）
  Future<void> _resume() async {
    // 获取 WakeLock
    await _acquireWakeLock();

    try {
      _isPaused = false;

      final audioPlay = _audioPlay;
      if (audioPlay == null) return;

      if (url.isEmpty) {
        // URL 为空，加载播放地址（对应原项目 AudioPlay.loadOrUpPlayUrl()）
        await audioPlay.loadOrUpPlayUrl();
        return;
      }

      await audioPlay.play();
      _upPlayProgress();
      _upMediaSessionPlaybackState(isPlaying: true);
      eventBus.emit(event_constants.EventBus.audioState, Status.play);
      _upAudioPlayNotification();
    } catch (e) {
      AppLog().put('恢复播放出错\n$e', error: e);
      await onDestroy();
    }
  }

  /// 调节进度（对应原项目 adjustProgress(position: Int)）
  Future<void> _adjustProgress(int position) async {
    _position = position;
    final audioPlay = _audioPlay;
    if (audioPlay != null) {
      await audioPlay.adjustProgress(position);
    }
  }

  /// 调节速度（对应原项目 upSpeed(adjust: Float)）
  void _upSpeed(double adjust) {
    _playSpeed += adjust;
    final audioPlay = _audioPlay;
    if (audioPlay != null) {
      audioPlay.adjustSpeed(_playSpeed);
    }
    eventBus.emit(event_constants.EventBus.audioSpeed, _playSpeed);
  }

  // ==================== 播放器事件回调（对应原项目 Player.Listener）====================

  /// 播放器错误回调（对应原项目 onPlayerError(error: PlaybackException)）
  ///
  /// 播放错误时设置状态为STOP、发送事件、停止loading、显示错误信息。
  /// 由 [AudioPlayNotifier._errorSub] 在 `_player.stream.error` 触发时调用。
  void onPlayerError(String error) {
    // 设置 AudioPlay 状态为 stop（对应原项目 AudioPlay.status = Status.STOP）
    eventBus.emit(event_constants.EventBus.audioState, Status.stop);
    // 停止 loading（对应原项目 AudioPlay.upLoading(false)）
    _audioPlay?.upLoading(false);
    // 显示错误信息（对应原项目 toastOnUi(errorMsg)）
    final errorMsg = AppI18n.tFormat('audio_play_error_arg', [error]);
    AppLog().put(errorMsg, error: error, toast: true);
  }

  /// 播放完成回调（对应原项目 onPlaybackStateChanged STATE_ENDED）
  ///
  /// 播放结束时取消进度上报、保存最终位置。
  /// 由 [AudioPlayNotifier._completedSub] 在 `_player.stream.completed` 触发时、
  /// 自动下一曲之前调用。自动播放下一曲由 AudioPlayNotifier 的 completed 流监听继续处理
  /// （对应原项目 AudioPlay.next()）。
  void onPlaybackEnded() {
    _upPlayProgressJob?.cancel();
    _upPlayProgressJob = null;
    final audioPlay = _audioPlay;
    if (audioPlay != null) {
      // 保存最终播放位置（对应原项目 AudioPlay.playPositionChanged(exoPlayer.duration.toInt())）
      audioPlay.playPositionChanged(audioPlay.currentState.durAudioSize);
    }
  }

  // ==================== 定时器功能（对应原项目 doDs）====================

  /// 设置定时器（对应原项目 setTimer(minute: Int)）
  void _setTimer(int minute) {
    timeMinute = minute;
    doDs();
  }

  /// 添加定时器（对应原项目 addTimer()）
  ///
  /// 每次增加 10 分钟，最大 180 分钟，到达 180 后归零
  void _addTimer() {
    if (timeMinute == 180) {
      timeMinute = 0;
    } else {
      timeMinute += 10;
      if (timeMinute > 180) timeMinute = 180;
    }
    doDs();
  }

  /// 执行定时任务（对应原项目 doDs()）
  ///
  /// 每 60 秒检查一次，非暂停状态下递减 timeMinute
  /// timeMinute 到达 0 时自动停止播放
  void doDs() {
    eventBus.emit(event_constants.EventBus.audioDs, timeMinute);
    _upAudioPlayNotification();

    _dsJob?.cancel();
    _dsJob = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (!_isPaused) {
        if (timeMinute >= 0) {
          timeMinute--;
        }
        if (timeMinute == 0) {
          // 定时到达，停止播放（对应原项目 AudioPlay.stop()）
          final audioPlay = _audioPlay;
          audioPlay?.stop();
          eventBus.emit(event_constants.EventBus.audioDs, timeMinute);
          timer.cancel();
        }
      }
      eventBus.emit(event_constants.EventBus.audioDs, timeMinute);
      _upAudioPlayNotification();
    });
  }

  // ==================== 播放进度上报（对应原项目 upPlayProgress）====================

  /// 播放进度上报（对应原项目 upPlayProgress()）
  ///
  /// 每隔1秒发送播放进度，保存到 Book 的 durChapterIndex 和 durChapterPos
  void _upPlayProgress() {
    _upPlayProgressJob?.cancel();
    _upPlayProgressJob = Timer.periodic(
      const Duration(seconds: 1),
      (timer) async {
        final audioPlay = _audioPlay;
        if (audioPlay == null) return;

        // 更新播放进度到数据库
        await _upPlayProgressToDb();

        // 发送缓冲进度事件（对应原项目 postEvent(EventBus.AUDIO_BUFFER_PROGRESS, exoPlayer.bufferedPosition)）
        eventBus.emit(
          event_constants.EventBus.audioBufferProgress,
          audioPlay.currentState.bufferProgress,
        );
        // 发送进度事件（对应原项目 postEvent(EventBus.AUDIO_PROGRESS, AudioPlay.durChapterPos)）
        eventBus.emit(
          event_constants.EventBus.audioProgress,
          audioPlay.currentState.durChapterPos,
        );
        eventBus.emit(
          event_constants.EventBus.audioSize,
          audioPlay.currentState.durAudioSize,
        );

        _upMediaSessionPlaybackState(isPlaying: true);
      },
    );
  }

  /// 保存播放进度到数据库（对应原项目 upPlayProgress + AudioPlay.saveRead()）
  ///
  /// 保存到 Book 的 durChapterIndex 和 durChapterPos
  Future<void> _upPlayProgressToDb() async {
    final audioPlay = _audioPlay;
    if (audioPlay == null) return;

    final book = audioPlay.currentState.book;
    if (book == null) return;

    // 更新 Book 的 durChapterIndex 和 durChapterPos（对应原项目 saveRead）
    book.lastCheckCount = 0;
    book.durChapterTime = DateTime.now().millisecondsSinceEpoch;
    book.durChapterIndex = audioPlay.currentState.currentIndex;
    book.durChapterPos = audioPlay.currentState.durChapterPos;

    // 保存到数据库（使用 appDb.bookDao，对应原项目 book.update()）
    await book.save();
  }

  // ==================== MediaSession 集成（对应原项目 initMediaSession / upMediaMetadata）====================

  /// 初始化 MediaSession（对应原项目 initMediaSession()）
  ///
  /// Flutter 中 MediaSession 由 LegavaAudioHandler (audio_service) 管理
  /// 媒体按钮事件回调在 LegavaAudioHandler 中处理（play/pause/skipToNext/skipToPrevious）
  void _initMediaSession() {
    // LegavaAudioHandler 已通过 AudioService.init() 初始化 MediaSession
    // 此处仅确保 audioHandler 引用已设置
    if (_audioHandler == null) {
      AppLog().put('LegavaAudioHandler 未设置，MediaSession 功能不可用');
    }
  }

  /// 更新媒体元数据（对应原项目 upMediaMetadata()）
  ///
  /// 设置媒体项元数据：标题、作者、封面、时长
  void _upMediaMetadata() {
    if (_audioHandler == null) return;

    final audioPlay = _audioPlay;
    if (audioPlay == null) return;

    final book = audioPlay.currentState.book;
    final chapter = audioPlay.currentState.currentChapter;

    // 对应原项目 MediaMetadataCompat.Builder
    final title = chapter?.title ?? 'null';
    final artist = book?.name ?? 'null';
    final album = book?.author ?? 'null';
    final durationMs = audioPlay.currentState.durAudioSize;

    _audioHandler!.updateMediaItem(
      MediaItem(
        id: 'audio_play',
        title: title,
        artist: artist,
        album: album,
        duration: durationMs > 0 ? Duration(milliseconds: durationMs) : null,
        artUri: _coverUrl != null && _coverUrl!.isNotEmpty
            ? Uri.tryParse(_coverUrl!)
            : null,
      ),
    );
  }

  /// 更新媒体会话播放状态（对应原项目 upMediaSessionPlaybackState(state: Int)）
  void _upMediaSessionPlaybackState({required bool isPlaying}) {
    if (_audioHandler == null) return;

    final audioPlay = _audioPlay;
    final positionMs = audioPlay?.currentState.durChapterPos ?? 0;
    final durationMs = audioPlay?.currentState.durAudioSize ?? 0;

    _audioHandler!.updatePlaybackState(
      isPlaying: isPlaying,
      position: Duration(milliseconds: positionMs),
      bufferedPosition: Duration(milliseconds: durationMs),
      speed: _playSpeed,
    );
  }

  /// 加载封面并更新元数据（对应原项目 onCreate 中的封面加载逻辑）
  Future<void> _loadCoverAndMetadata() async {
    final audioPlay = _audioPlay;
    if (audioPlay == null) return;

    final book = audioPlay.currentState.book;
    if (book != null) {
      // 对应原项目 ImageLoader.loadBitmap(this, AudioPlay.book?.getDisplayCover())
      _coverUrl = book.getDisplayCover();
      _upMediaMetadata();
      _upAudioPlayNotification();
    }
  }

  // ==================== 通知栏媒体控制（对应原项目 upAudioPlayNotification）====================

  /// 更新音频播放通知（对应原项目 upAudioPlayNotification()）
  ///
  /// 显示标题、作者、封面，播放/暂停/上一曲/下一曲按钮
  void _upAudioPlayNotification() {
    if (_audioHandler == null) return;

    final audioPlay = _audioPlay;
    if (audioPlay == null) return;

    final book = audioPlay.currentState.book;
    final chapter = audioPlay.currentState.currentChapter;

    if (book == null) return;

    // 构建通知标题（对应原项目 createNotification 中的 nTitle 逻辑）
    String nTitle;
    if (_isPaused) {
      nTitle = AppI18n.t('audio_play_paused');
    } else if (timeMinute >= 1 && timeMinute <= 60) {
      nTitle = AppI18n.tFormat('audio_play_timed_arg', [timeMinute]);
    } else {
      nTitle = AppI18n.t('audio_play');
    }
    nTitle += ': ${book.name}';

    // 构建通知副标题（对应原项目 nSubtitle）
    String nSubtitle = chapter?.title ?? AppI18n.t('audio_play');

    _audioHandler!.updateAudioPlayNotification(
      bookName: nTitle,
      audioTitle: nSubtitle,
      isPlaying: !_isPaused,
      position: Duration(milliseconds: audioPlay.currentState.durChapterPos),
      duration: Duration(milliseconds: audioPlay.currentState.durAudioSize),
    );
  }

  // ==================== AudioFocus 处理（对应原项目 onAudioFocusChange）====================

  /// 初始化音频会话（对应原项目 initMediaSession + initBroadcastReceiver）
  ///
  /// 配置音频会话属性，监听音频中断事件和 becomingNoisy 事件
  Future<void> _initAudioSession() async {
    if (_audioSessionInitialized) return;

    try {
      _audioSession = await AudioSession.instance;

      // 配置音频属性（USAGE_MEDIA + CONTENT_TYPE_MUSIC）
      // 对应原项目 MediaHelp.buildAudioFocusRequestCompat
      await _audioSession!.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.duckOthers,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          avAudioSessionRouteSharingPolicy:
              AVAudioSessionRouteSharingPolicy.defaultPolicy,
          avAudioSessionSetActiveOptions:
              AVAudioSessionSetActiveOptions.none,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            flags: AndroidAudioFlags.none,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: true,
        ),
      );

      // 监听音频中断事件（对应原项目 onAudioFocusChange）
      _audioInterruptionSubscription =
          _audioSession!.interruptionEventStream.listen(_onAudioInterruption);

      // 监听 becomingNoisy 事件（对应原项目 initBroadcastReceiver ACTION_AUDIO_BECOMING_NOISY）
      _becomingNoisySubscription =
          _audioSession!.becomingNoisyEventStream.listen(_onBecomingNoisy);

      _audioSessionInitialized = true;
    } catch (e) {
      AppLog().put('初始化音频会话失败\n$e', error: e);
    }
  }

  /// 请求音频焦点（对应原项目 requestFocus(): Boolean）
  ///
  /// 使用 audio_session 的 AudioSession.instance().setActive(true) 请求焦点
  Future<bool> _requestFocus() async {
    // 对应原项目 if (AppConfig.ignoreAudioFocus) return true
    if (AppConfig.instance.ignoreAudioFocus) {
      return true;
    }

    try {
      if (_audioSession == null) {
        await _initAudioSession();
      }
      // 对应原项目 MediaHelp.requestFocus(mFocusRequest)
      final activated = await _audioSession!.setActive(true);
      return activated;
    } catch (e) {
      AppLog().put('请求音频焦点失败\n$e', error: e);
      return false;
    }
  }

  /// 放弃音频焦点（对应原项目 abandonFocus()）
  Future<void> _abandonFocus() async {
    try {
      // 对应原项目 audioManager.abandonAudioFocus(this)
      await _audioSession?.setActive(false);
    } catch (e) {
      AppLog().put('放弃音频焦点失败\n$e', error: e);
    }
  }

  /// 音频中断事件处理（对应原项目 onAudioFocusChange(focusChange: Int)）
  ///
  /// audio_session 包的中断事件映射：
  /// - event.begin=true, type=pause   → AUDIOFOCUS_LOSS_TRANSIENT（短暂丢失，可恢复）
  /// - event.begin=true, type=duck    → AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK（可压低）
  /// - event.begin=true, type=unknown → AUDIOFOCUS_LOSS（长期丢失）
  /// - event.begin=false              → AUDIOFOCUS_GAIN（获得焦点）
  void _onAudioInterruption(AudioInterruptionEvent event) {
    // 对应原项目 if (AppConfig.ignoreAudioFocus) return
    if (AppConfig.instance.ignoreAudioFocus) {
      AppLog().put('忽略音频焦点处理(有声)');
      return;
    }

    if (event.begin) {
      // 中断开始
      switch (event.type) {
        case AudioInterruptionType.pause:
          // 对应原项目 AUDIOFOCUS_LOSS_TRANSIENT
          // 短暂丢失焦点，标记恢复标志后暂停
          AppLog().put('音频焦点暂时丢失并会很快再次获得,暂停播放');
          if (!_isPaused) {
            _needResumeOnAudioFocusGain = true;
            _pause(abandonFocus: false);
          }
          break;
        case AudioInterruptionType.duck:
          // 对应原项目 AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK
          // 短暂丢失焦点，不做处理
          AppLog().put('音频焦点短暂丢失,不做处理');
          break;
        case AudioInterruptionType.unknown:
          // 对应原项目 AUDIOFOCUS_LOSS
          // 长期丢失焦点，直接暂停
          AppLog().put('音频焦点丢失,暂停播放');
          _pause();
          break;
      }
    } else {
      // 中断结束，对应原项目 AUDIOFOCUS_GAIN
      if (_needResumeOnAudioFocusGain) {
        // 仅在 type 为 pause 时自动恢复（对应原项目可恢复的焦点获取）
        if (event.type == AudioInterruptionType.pause) {
          AppLog().put('音频焦点获得,继续播放');
          _resume();
        } else {
          AppLog().put('音频焦点获得(不可自动恢复)');
        }
        _needResumeOnAudioFocusGain = false;
      } else {
        AppLog().put('音频焦点获得');
      }
    }
  }

  /// becomingNoisy 事件处理（对应原项目 initBroadcastReceiver）
  ///
  /// 耳机断开时暂停播放
  void _onBecomingNoisy(void _) {
    AppLog().put('耳机断开,暂停播放');
    _pause();
  }

  // ==================== WakeLock（对应原项目 wakeLock / wifiLock）====================

  /// 获取 WakeLock（对应原项目 wakeLock.acquire()）
  ///
  /// 播放时保持 CPU 唤醒，使用 wakelock_plus 包
  Future<void> _acquireWakeLock() async {
    // 对应原项目 if (useWakeLock) { wakeLock.acquire(); wifiLock?.acquire(); }
    if (!AppConfig.instance.audioPlayUseWakeLock) return;
    try {
      await WakelockPlus.enable();
    } catch (e) {
      AppLog().put('WakeLock启用失败\n$e', error: e);
    }
  }

  /// 释放 WakeLock（对应原项目 wakeLock.release()）
  ///
  /// 暂停/停止时释放
  Future<void> _releaseWakeLock() async {
    if (!AppConfig.instance.audioPlayUseWakeLock) return;
    try {
      await WakelockPlus.disable();
    } catch (e) {
      AppLog().put('WakeLock关闭失败\n$e', error: e);
    }
  }
}
