/// 音频播放Model - 对应原 Android 项目的 AudioPlay.kt
///
/// 负责管理音频播放状态、播放控制、章节切换等功能
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:math';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:media_kit/media_kit.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/constants/constants.dart';
import 'package:legava/services/audio_service_handler.dart'; // 音频服务处理器（通知栏）
import 'package:legava/data/app_database.dart'; // 添加 AppDatabase
import 'package:legava/helpers/source/source_call_back.dart'; // 书源事件回调
import 'package:legava/view_models/web_book.dart'; // WebBook.getContentAwait
import 'package:legava/helpers/config/app_config.dart'; // AppConfig.audioPlayUseWakeLock
import 'package:legava/helpers/book/content_processor.dart'; // ContentProcessor
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/helpers/audio/audio_cache_manager.dart'; // 音频缓存命中
import 'package:legava/models/debug.dart'; // Debug

part 'audio_play.g.dart';

/// 播放模式枚举
enum PlayMode {
  listEndStop, // 列表末尾停止
  singleLoop, // 单曲循环
  random, // 随机播放
  listLoop, // 列表循环
}

/// 音频播放状态
class AudioPlayState {
  /// 当前书籍
  final Book? book;

  /// 当前书源
  final BookSource? bookSource;

  /// 章节总数（对应原项目 AudioPlay.chapterSize）
  final int chapterSize;

  /// 模拟章节总数（对应原项目 AudioPlay.simulatedChapterSize）
  final int simulatedChapterSize;

  /// 当前章节
  final BookChapter? currentChapter;

  /// 章节列表
  final List<BookChapter> chapterList;

  /// 当前章节索引
  final int currentIndex;

  /// 播放状态
  final int status; // Status.stop, Status.play, Status.pause

  /// 播放模式
  final PlayMode playMode;

  /// 播放速度
  final double speed;

  /// 当前播放位置（秒）
  final double currentPosition;

  /// 总时长（秒）
  final double duration;

  /// 是否正在加载
  final bool isLoading;

  /// 错误信息
  final String? error;

  /// 缓冲进度（0-100）（对应原项目 AudioPlay.bufferProgress）
  final int bufferProgress;

  /// 定时倒计时分钟数（对应原项目 AudioPlay.timeMinute）
  final int timeMinute;

  /// 当前实际播放URL（对应原项目 AudioPlayService.url，解析后的媒体地址）
  final String? currentPlayUrl;

  /// 当前章节播放位置（毫秒，对应原项目 AudioPlay.durChapterPos）
  final int durChapterPos;

  /// 当前章节音频总时长（毫秒，对应原项目 AudioPlay.durAudioSize）
  final int durAudioSize;

  const AudioPlayState({
    this.book,
    this.bookSource,
    this.chapterSize = 0,
    this.simulatedChapterSize = 0,
    this.currentChapter,
    this.chapterList = const [],
    this.currentIndex = 0,
    this.status = Status.stop,
    this.playMode = PlayMode.listLoop,
    this.speed = 1.0,
    this.currentPosition = 0.0,
    this.duration = 0.0,
    this.isLoading = false,
    this.error,
    this.bufferProgress = 0,
    this.timeMinute = 0,
    this.currentPlayUrl,
    this.durChapterPos = 0,
    this.durAudioSize = 0,
  });

  AudioPlayState copyWith({
    Book? book,
    BookSource? bookSource,
    int? chapterSize,
    int? simulatedChapterSize,
    BookChapter? currentChapter,
    List<BookChapter>? chapterList,
    int? currentIndex,
    int? status,
    PlayMode? playMode,
    double? speed,
    double? currentPosition,
    double? duration,
    bool? isLoading,
    String? error,
    int? bufferProgress,
    int? timeMinute,
    String? currentPlayUrl,
    int? durChapterPos,
    int? durAudioSize,
  }) {
    return AudioPlayState(
      book: book ?? this.book,
      bookSource: bookSource ?? this.bookSource,
      chapterSize: chapterSize ?? this.chapterSize,
      simulatedChapterSize: simulatedChapterSize ?? this.simulatedChapterSize,
      currentChapter: currentChapter ?? this.currentChapter,
      chapterList: chapterList ?? this.chapterList,
      currentIndex: currentIndex ?? this.currentIndex,
      status: status ?? this.status,
      playMode: playMode ?? this.playMode,
      speed: speed ?? this.speed,
      currentPosition: currentPosition ?? this.currentPosition,
      duration: duration ?? this.duration,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      bufferProgress: bufferProgress ?? this.bufferProgress,
      timeMinute: timeMinute ?? this.timeMinute,
      currentPlayUrl: currentPlayUrl ?? this.currentPlayUrl,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      durAudioSize: durAudioSize ?? this.durAudioSize,
    );
  }

  /// 是否正在播放
  bool get isPlaying => status == Status.play;

  /// 是否暂停
  bool get isPaused => status == Status.pause;

  /// 是否停止
  bool get isStopped => status == Status.stop;

  /// 是否有上一章节
  bool get hasPrevChapter => currentIndex > 0;

  /// 是否有下一章节
  bool get hasNextChapter => currentIndex < chapterList.length - 1;

  /// 播放进度百分比
  double get progressPercent {
    if (duration <= 0) return 0.0;
    return currentPosition / duration * 100;
  }

  /// 格式化当前时间
  String get currentTimeFormatted {
    final minutes = currentPosition ~/ 60;
    final seconds = currentPosition.toInt() % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// 格式化总时间
  String get totalTimeFormatted {
    final minutes = duration ~/ 60;
    final seconds = duration.toInt() % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
}

/// 音频播放Notifier
@Riverpod(keepAlive: true)
class AudioPlayNotifier extends _$AudioPlayNotifier {
  // 全局音频服务处理器引用（仅用于通知栏更新）
  static LegavaAudioHandler? _audioHandler;

  // media_kit Player 实例，用于真正的音频播放
  final Player _player = Player();

  // 监听订阅
  StreamSubscription? _positionSub;
  StreamSubscription? _durationSub;
  StreamSubscription? _playingSub;
  StreamSubscription? _bufferSub;
  StreamSubscription? _completedSub;
  StreamSubscription<String>? _errorSub;

  /// 播放错误回调（对应原项目 Player.Listener.onPlayerError）
  ///
  /// 由 [AudioPlayService] 注册，在 `_player.stream.error` 触发时调用。
  void Function(String error)? _onPlayerError;

  /// 播放完成回调（对应原项目 Player.Listener.onPlaybackStateChanged STATE_ENDED）
  ///
  /// 由 [AudioPlayService] 注册，在 `_player.stream.completed` 触发时、
  /// 自动下一曲之前调用，用于取消进度上报并保存最终位置。
  void Function()? _onPlaybackEnded;

  /// 更新章节数量（对应原项目 AudioPlay.chapterSize / simulatedChapterSize）
  ///
  /// 供外部模块调用：直接读写 `state` 是 StateNotifier 的受保护成员，
  /// 外部赋值在其他 notifier 迁移到 Riverpod Notifier 后会不合法。
  void updateChapterSize({
    required int chapterSize,
    required int simulatedChapterSize,
  }) {
    state = state.copyWith(
      chapterSize: chapterSize,
      simulatedChapterSize: simulatedChapterSize,
    );
  }

  /// 注册播放错误回调（由 AudioPlayService.onCreate 调用）
  void setOnError(void Function(String error)? callback) {
    _onPlayerError = callback;
  }

  /// 注册播放完成回调（由 AudioPlayService.onCreate 调用）
  void setOnPlaybackEnded(void Function()? callback) {
    _onPlaybackEnded = callback;
  }

  /// 正在加载的章节索引集合（对应原项目 AudioPlay.loadingChapters）
  final Set<int> _loadingChapters = {};

  /// 上次保存位置的时间戳（毫秒，用于节流 playPositionChanged）
  int _lastSavePositionTime = 0;

  // 全局单例实例（用于非 Riverpod 上下文访问）
  /// **只读旁路**：由 [build] 写入，dispose 时清除。
  ///
  /// 供后台 isolate、静态 helper、非 Riverpod 的 view model 等**拿不到 `ref` 的地方**
  /// 读取当前活动实例。这里只是读取，不构造实例——
  /// **绝不要写成 `AudioPlayNotifier()`**：Riverpod Notifier 手工 new 出来的实例
  /// 没有绑定 element，读写 `state` 会抛 StateError（详见评审文档阶段 4-D）。
  static AudioPlayNotifier? _instance;

  /// 获取全局实例（可空，对应原项目 AudioPlay 单例的安全访问）
  ///
  /// 与 [instance] 不同，此 getter 不会抛出异常，
  /// 供 SourceHelp 等外部模块安全检查内存缓存
  static AudioPlayNotifier? get instanceOrNull => _instance;

  /// 获取全局实例（未初始化时抛错）
  ///
  /// 注意：没有 `init()` 可调用——实例由 Riverpod 在 [audioPlayProvider] 首次被
  /// 读取时创建（[build] 里赋值 `_instance`）。旧注释里的 "Call init() first"
  /// 是 StateNotifier 时代的遗留，容易误导，已更正。
  static AudioPlayNotifier get instance {
    if (_instance == null) {
      throw StateError('AudioPlayNotifier 尚未初始化：audioPlayProvider 还没有被读取过。');
    }
    return _instance!;
  }

  /// 设置音频服务处理器（在 main.dart 初始化后调用）
  static void setAudioHandler(LegavaAudioHandler handler) {
    _audioHandler = handler;
  }

  @override
  AudioPlayState build() {
    // 原 provider 里设置的全局单例，改到 build() 内（保证外部访问时序不变）
    _instance = this;
    // 原构造函数 body：回调内会写 state，延迟到下一个 microtask 再注册
    unawaited(
      Future.microtask(() {
        _initPlayerListeners();
      }),
    );
    // 原 dispose()：Notifier 无 dispose 可覆写，改为注册销毁回调
    ref.onDispose(() {
      unawaited(_positionSub?.cancel());
      unawaited(_durationSub?.cancel());
      unawaited(_playingSub?.cancel());
      unawaited(_bufferSub?.cancel());
      unawaited(_completedSub?.cancel());
      unawaited(_errorSub?.cancel());
      _timer?.cancel();
      _updateWakeLock(false);
      unawaited(_player.dispose());
      if (_instance == this) {
        _instance = null;
      }
    });
    return const AudioPlayState();
  }

  /// 初始化 Player 流监听
  /// 本章片尾是否已经处理过（避免位置流每 200ms 重复触发）
  bool _closeCreditsHandled = false;
  /// 本地缓存播放失败只回源自愈一次，避免坏源导致无限重试
  bool _cachedRetryAttempted = false;

  /// 到达「时长 - 跳过片尾秒数」时主动切下一章
  ///
  /// 上游在 `AudioPlay` 的进度回调里做同样的判断；返回 true 表示本次已
  /// 触发切章，调用方应跳过后续的进度上报，避免把已过期的位置写回书籍。
  bool _trySkipCloseCredits(int positionMs) {
    if (_closeCreditsHandled) return false;
    final closeCredits = state.book?.readConfig?.effectiveCloseCredits ?? 0;
    if (closeCredits <= 0) return false;
    final durationMs = (state.duration * 1000).round();
    // 时长还没就绪，或片尾设置超过本章时长：不处理（上游同样按 duration 判断）
    if (durationMs <= 0 || closeCredits * 1000 >= durationMs) return false;
    if (positionMs < durationMs - closeCredits * 1000) return false;

    _closeCreditsHandled = true;
    unawaited(next());
    return true;
  }

  void _initPlayerListeners() {
    // 监听播放位置
    _positionSub = _player.stream.position.listen((position) {
      if (!ref.mounted) return;
      final positionMs = position.inMilliseconds;
      state = state.copyWith(
        currentPosition: positionMs / 1000.0,
        durChapterPos: positionMs,
      );
      // 跳过片尾（对应上游 AudioPlay：到 duration - closeCredits 就切下一章）
      if (_trySkipCloseCredits(positionMs)) return;
      // 发送音频进度事件（对应原项目 AudioPlay.audioProgress）
      postEvent(EventBus.audioProgress, positionMs);
      // 播放位置变更时自动保存进度（对应原项目 playPositionChanged，节流3秒）
      playPositionChanged(positionMs);
      _updateAudioPlayNotification(
        isPlaying: state.isPlaying,
        position: position,
      );
    });

    // 监听总时长
    _durationSub = _player.stream.duration.listen((duration) {
      if (!ref.mounted) return;
      final durationMs = duration.inMilliseconds;
      state = state.copyWith(duration: durationMs / 1000.0);
      // 保存章节音频总时长（对应原项目 saveDurChapter）
      if (durationMs > 0) {
        unawaited(saveDurChapter(durationMs));
      }
    });

    // 监听播放/暂停状态
    _playingSub = _player.stream.playing.listen((playing) {
      if (!ref.mounted) return;
      if (playing) {
        state = state.copyWith(status: Status.play, isLoading: false);
        // 发送音频状态事件（对应原项目 AudioPlay.audioState）
        postEvent(EventBus.audioState, Status.play);
      } else {
        if (state.isLoading) return;
        state = state.copyWith(status: Status.pause);
        // 发送音频状态事件
        postEvent(EventBus.audioState, Status.pause);
      }
    });

    // 监听缓冲进度
    _bufferSub = _player.stream.buffer.listen((buffer) {
      if (!ref.mounted) return;
      final duration = state.duration;
      if (duration > 0) {
        final progress = (buffer.inMilliseconds / 1000.0 / duration * 100)
            .toInt();
        state = state.copyWith(bufferProgress: progress.clamp(0, 100));
        // 发送音频缓冲进度事件（对应原项目 AudioPlay.audioBufferProgress）
        postEvent(EventBus.audioBufferProgress, progress.clamp(0, 100));
      }
    });

    // 监听播放完成（对应原项目 onPlaybackStateChanged STATE_ENDED）
    _completedSub = _player.stream.completed.listen((completed) {
      if (!ref.mounted || !completed) return;
      // 先通知 AudioPlayService 保存最终位置并取消进度上报
      // （对应原项目 Line 352-353: upPlayProgressJob?.cancel() + playPositionChanged）
      _onPlaybackEnded?.call();
      // 播放完成，自动下一曲（对应原项目 Line 354: AudioPlay.next()）
      unawaited(next());
    });

    // 监听播放错误（对应原项目 onPlayerError(error: PlaybackException)）
    _errorSub = _player.stream.error.listen((error) {
      if (!ref.mounted) return;
      _onPlayerError?.call(error);
    });
  }

  /// 定时器（对应原项目的 dsJob）
  Timer? _timer;

  /// 定时分钟数（对应原项目的 timeMinute）
  int _timeMinute = 0;

  /// 设置播放书籍
  void setBook(Book book, List<BookChapter> chapters, {int index = 0}) {
    state = state.copyWith(
      book: book,
      chapterList: chapters,
      currentIndex: index,
      currentChapter: chapters.isNotEmpty ? chapters[index] : null,
      status: Status.stop,
      currentPosition: 0.0,
      duration: 0.0,
      durChapterPos: 0,
      durAudioSize: 0,
    );
  }

  /// 获取当前书籍（对应原项目 AudioPlay.book）
  Book? get book => state.book;

  /// 获取当前书源（对应原项目 AudioPlay.bookSource）
  BookSource? get bookSource => state.bookSource;

  /// 获取当前播放状态（供 AudioPlayService 等外部模块访问）
  ///
  /// StateNotifier.state 是 protected 成员，外部模块无法直接访问。
  /// 此 getter 提供只读访问，对应原项目 AudioPlay 的公开字段。
  AudioPlayState get currentState => state;

  /// 设置书源（对应原项目 AudioPlay.bookSource setter）
  void setBookSource(BookSource? source) {
    state = state.copyWith(bookSource: source);
  }

  // ==================== loadingChapters 防重复加载 ====================

  /// 添加正在加载的章节索引（对应原项目 addLoading）
  /// 返回 true 表示添加成功（可以加载），false 表示已存在（跳过加载）
  bool _addLoading(int index) {
    if (_loadingChapters.contains(index)) return false;
    _loadingChapters.add(index);
    return true;
  }

  /// 移除正在加载的章节索引（对应原项目 removeLoading）
  void _removeLoading(int index) {
    _loadingChapters.remove(index);
  }

  /// 更新加载状态（对应原项目 upLoading）
  void upLoading(bool loading) {
    state = state.copyWith(isLoading: loading);
  }

  // ==================== 播放位置自动保存 ====================

  /// 播放位置变更时自动保存进度（对应原项目 playPositionChanged）
  /// 节流：每3秒保存一次，避免频繁写库
  void playPositionChanged(int position) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSavePositionTime < 3000) return;
    _lastSavePositionTime = now;
    state = state.copyWith(durChapterPos: position);
    unawaited(saveRead());
  }

  /// 保存阅读进度到数据库（对应原项目 saveRead）
  Future<void> saveRead() async {
    final book = state.book;
    if (book == null) return;

    book.lastCheckCount = 0;
    book.durChapterTime = DateTime.now().millisecondsSinceEpoch;
    final chapterChanged = book.durChapterIndex != state.currentIndex;
    book.durChapterIndex = state.currentIndex;
    book.durChapterPos = state.durChapterPos;
    if (chapterChanged) {
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        book.durChapterIndex,
      );
      if (chapter != null) {
        final contentProcessor = await ContentProcessor.getAsync(book);
        book.durChapterTitle = chapter.getDisplayTitle(
          replaceRules: contentProcessor.getTitleReplaceRules(),
          useReplace: book.getUseReplaceRule(),
        );
      }
    }
    // 书源事件监听（对应上游 AudioPlay.saveRead 里的 SAVE_READ）
    // 上游 result 传本次听书时长 durTime，本端用上次保存时间代替。
    SourceCallBack.callBackBook(
      event: SourceCallBack.saveRead,
      source: state.bookSource,
      book: book,
      chapter: state.currentChapter,
      result: book.durChapterTime.toString(),
    );
    await book.save();
  }

  // ==================== 章节时长保存 ====================

  /// 保存章节音频总时长（对应原项目 saveDurChapter）
  Future<void> saveDurChapter(int audioSize) async {
    final chapter = state.currentChapter;
    if (chapter == null) return;
    state = state.copyWith(durAudioSize: audioSize);
    chapter.end = audioSize;
    await appDb.bookChapterDao.updateChapter(chapter);
  }

  // ==================== 末尾检测 ====================

  /// 检测是否播放到当前章节末尾（对应原项目 isPlayToEnd）
  bool isPlayToEnd() {
    return state.currentIndex + 1 == state.simulatedChapterSize &&
        state.durChapterPos >= state.durAudioSize &&
        state.durAudioSize > 0;
  }

  // ==================== 内容加载完成回调 ====================

  /// 内容加载完成后更新播放状态（对应原项目 contentLoadFinish）
  void _contentLoadFinish(BookChapter chapter, String content) {
    // 换章或回源成功后重置自愈次数
    _cachedRetryAttempted = false;
    if (chapter.index == state.book?.durChapterIndex) {
      state = state.copyWith(currentPlayUrl: content);
      unawaited(_upPlayUrl());
    }
  }

  /// 更新播放URL，根据是否到末尾决定播放方式（对应原项目 upPlayUrl）
  Future<void> _upPlayUrl() async {
    if (isPlayToEnd()) {
      await _playNew();
    } else {
      await _doPlay();
    }
  }

  /// 从头播放新章节（对应原项目 playNew）
  Future<void> _playNew() async {
    state = state.copyWith(currentPosition: 0.0, durChapterPos: 0);
    await _doPlay();
  }

  // ==================== 更新当前章节 ====================

  /// 更新当前章节信息（对应原项目 upDurChapter）
  Future<void> upDurChapter() async {
    final book = state.book;
    if (book == null) return;

    final chapter = await appDb.bookChapterDao.getChapterByIndex(
      book.bookUrl,
      state.currentIndex,
    );

    final durAudioSize = chapter?.end?.toInt() ?? 0;
    final title = chapter?.title ?? AppI18n.t('loading_data');

    state = state.copyWith(
      currentChapter: chapter ?? state.currentChapter,
      durAudioSize: durAudioSize,
    );

    // 发送事件（对应原项目 postEvent）
    postEvent(EventBus.audioSubTitle, title);
    postEvent(EventBus.audioSize, durAudioSize);
    postEvent(EventBus.audioProgress, state.durChapterPos);
  }

  // ==================== adjustProgress 拖动进度 ====================

  /// 拖动进度条时同步保存进度（对应原项目 adjustProgress）
  /// [position] 毫秒
  Future<void> adjustProgress(int position) async {
    state = state.copyWith(
      durChapterPos: position,
      currentPosition: position / 1000.0,
    );
    unawaited(saveRead());
    await _player.seek(Duration(milliseconds: position));
  }

  /// 从书源获取音频播放地址并加载（对应原项目 loadOrUpPlayUrl）
  Future<void> loadOrUpPlayUrl() async {
    if (state.currentPlayUrl != null && state.currentPlayUrl!.isNotEmpty) {
      await _upPlayUrl();
    } else {
      await _loadPlayUrl();
    }
  }

  /// 加载播放URL（对应原项目 loadPlayUrl）
  Future<void> _loadPlayUrl() async {
    final index = state.currentIndex;
    if (!_addLoading(index)) return;

    final book = state.book;
    final bookSource = state.bookSource;

    if (book == null || bookSource == null) {
      _removeLoading(index);
      return;
    }

    await upDurChapter();

    final chapter = state.currentChapter;
    if (chapter == null) {
      _removeLoading(index);
      return;
    }

    // 卷名章节跳过，自动切换到下一章（对应原项目 chapter.isVolume 判断）
    if (chapter.isVolume) {
      await jumpToChapter(index + 1);
      _removeLoading(index);
      return;
    }

    upLoading(true);

    try {
      // 命中本地缓存时直接播文件（对应上游 AudioPlay.getCachedAudio）：
      // 不再走书源解析与网络，弱网/离线也能播，且不依赖源当前可用。
      final cached = await AudioCacheManager.getCachedAudio(
        book.bookUrl,
        chapter,
      );
      if (cached != null) {
        _contentLoadFinish(chapter, cached.filePath);
        return;
      }

      final content = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
        needSave: false,
      );

      if (content.isEmpty) {
        AppLog().put('未获取到资源链接', toast: true);
        upLoading(false);
      } else {
        _contentLoadFinish(chapter, content);
      }
    } catch (e) {
      AppLog().put('获取资源链接出错', error: e, toast: true);
      upLoading(false);
    } finally {
      _removeLoading(index);
    }
  }

  /// 播放（对应原项目 play）
  ///
  /// [headers] 由 AudioPlayService 通过 AnalyzeUrl 解析得到的 HTTP 请求头
  /// （对应原项目 `exoPlayer.setMediaItem(analyzeUrl.getMediaItem())` 中的 Header）。
  /// 直接调用此方法的 UI 层可不传 headers，此时使用原始 URL 无 Header 播放。
  Future<void> play({Map<String, String>? headers}) async {
    if (state.book == null) {
      state = state.copyWith(error: AppI18n.t('no_play_book_set'));
      return;
    }

    // 如果没有播放URL，先加载
    if (state.currentPlayUrl == null || state.currentPlayUrl!.isEmpty) {
      await loadOrUpPlayUrl();
      return;
    }

    await _doPlay(headers: headers);
  }

  /// 实际执行播放（内部方法，打开媒体并播放）
  ///
  /// [headers] HTTP 请求头，由 [play] 传入，对应原项目 AnalyzeUrl.getMediaItem() 的 Header
  Future<void> _doPlay({Map<String, String>? headers}) async {
    final playUrl = state.currentPlayUrl;
    if (playUrl == null || playUrl.isEmpty) return;

    state = state.copyWith(isLoading: true);
    postEvent(EventBus.audioState, Status.stop);

    try {
      // 对应原项目 exoPlayer.setMediaItem(analyzeUrl.getMediaItem())
      // media_kit 的 Media 构造函数支持 httpHeaders 参数传递自定义请求头
      await _player.open(Media(playUrl, httpHeaders: headers));
      await _player.setRate(state.speed);
      // 跳过片头（对应上游 AudioPlay 打开新章节后 seek 到 openCredits）
      _closeCreditsHandled = false;
      final openCredits = state.book?.readConfig?.effectiveOpenCredits ?? 0;
      if (openCredits > 0) {
        await _player.seek(Duration(seconds: openCredits));
      }
      _updateAudioPlayNotification(isPlaying: true);
      _updateWakeLock(true);
    } catch (e) {
      // 本地缓存文件播放失败：删除坏缓存并回源一次
      // （对应上游 AudioPlay.retryAfterCachedPlaybackError）
      final isLocalFile =
          !playUrl.startsWith('http://') && !playUrl.startsWith('https://');
      if (isLocalFile && !_cachedRetryAttempted) {
        _cachedRetryAttempted = true;
        final book = state.book;
        final chapter = state.currentChapter;
        if (book != null && chapter != null) {
          await AudioCacheManager.removeCachedChapter(book.bookUrl, chapter);
        }
        state = state.copyWith(currentPlayUrl: null);
        unawaited(_loadPlayUrl());
        return;
      }
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.playFailed(e),
      );
      postEvent(EventBus.audioState, Status.stop);
    }
  }

  /// 暂停
  Future<void> pause() async {
    if (!state.isPlaying) return;

    try {
      await _player.pause();

      state = state.copyWith(status: Status.pause);
      // 发送音频状态事件
      postEvent(EventBus.audioState, Status.pause);

      // 更新通知栏
      _updateAudioPlayNotification(isPlaying: false);

      // WakeLock：暂停时释放屏幕常亮（对应原项目 wakeLock.release()）
      _updateWakeLock(false);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.pauseFailed(e));
    }
  }

  /// 停止
  Future<void> stop() async {
    try {
      await _player.stop();

      state = state.copyWith(status: Status.stop, currentPosition: 0.0);
      // 发送音频状态事件
      postEvent(EventBus.audioState, Status.stop);

      // WakeLock：停止时释放屏幕常亮
      _updateWakeLock(false);
    } catch (e) {
      state = state.copyWith(error: I18nFmt.stopFailed(e));
    }
  }

  /// 停止播放但不重置位置（对应原项目 stopPlay）
  /// 用于章节切换时先停止当前播放
  Future<void> stopPlay() async {
    try {
      await _player.stop();
      state = state.copyWith(status: Status.stop);
      postEvent(EventBus.audioState, Status.stop);
    } catch (e) {
      Debug.log(msg: '停止播放失败: $e');
    }
  }

  /// 播放/暂停切换
  Future<void> togglePlayPause() async {
    if (state.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  /// 下一章节（对应原项目 next）
  Future<void> next() async {
    await stopPlay();

    switch (state.playMode) {
      case PlayMode.listEndStop:
        if (state.currentIndex + 1 < state.simulatedChapterSize) {
          state = state.copyWith(
            currentIndex: state.currentIndex + 1,
            currentChapter:
                state.chapterList.isNotEmpty &&
                    state.currentIndex + 1 < state.chapterList.length
                ? state.chapterList[state.currentIndex + 1]
                : state.currentChapter,
            currentPosition: 0.0,
            duration: 0.0,
            durChapterPos: 0,
            durAudioSize: 0,
            bufferProgress: 0,
          );
          await saveRead();
          await _loadPlayUrl();
        }
        break;
      case PlayMode.singleLoop:
        state = state.copyWith(currentPosition: 0.0, durChapterPos: 0);
        await saveRead();
        await _loadPlayUrl();
        break;
      case PlayMode.random:
        final randomIndex = Random().nextInt(state.simulatedChapterSize);
        state = state.copyWith(
          currentIndex: randomIndex,
          currentChapter:
              state.chapterList.isNotEmpty &&
                  randomIndex < state.chapterList.length
              ? state.chapterList[randomIndex]
              : state.currentChapter,
          currentPosition: 0.0,
          duration: 0.0,
          durChapterPos: 0,
          durAudioSize: 0,
          bufferProgress: 0,
        );
        await saveRead();
        await _loadPlayUrl();
        break;
      case PlayMode.listLoop:
        final nextIndex = (state.currentIndex + 1) % state.simulatedChapterSize;
        state = state.copyWith(
          currentIndex: nextIndex,
          currentChapter:
              state.chapterList.isNotEmpty &&
                  nextIndex < state.chapterList.length
              ? state.chapterList[nextIndex]
              : state.currentChapter,
          currentPosition: 0.0,
          duration: 0.0,
          durChapterPos: 0,
          durAudioSize: 0,
          bufferProgress: 0,
        );
        await saveRead();
        await _loadPlayUrl();
        break;
    }
  }

  /// 上一章节（对应原项目 prev）
  Future<void> prev() async {
    await stopPlay();
    if (state.currentIndex > 0) {
      final prevIndex = state.currentIndex - 1;
      state = state.copyWith(
        currentIndex: prevIndex,
        currentChapter:
            state.chapterList.isNotEmpty && prevIndex < state.chapterList.length
            ? state.chapterList[prevIndex]
            : state.currentChapter,
        currentPosition: 0.0,
        duration: 0.0,
        durChapterPos: 0,
        durAudioSize: 0,
        bufferProgress: 0,
      );
      await saveRead();
      await _loadPlayUrl();
    }
  }

  /// 跳转到指定章节（对应原项目 skipTo）
  Future<void> jumpToChapter(int index) async {
    await stopPlay();
    if (index < 0 || index >= state.simulatedChapterSize) return;

    state = state.copyWith(
      currentIndex: index,
      currentChapter:
          state.chapterList.isNotEmpty && index < state.chapterList.length
          ? state.chapterList[index]
          : state.currentChapter,
      currentPosition: 0.0,
      duration: 0.0,
      durChapterPos: 0,
      durAudioSize: 0,
      bufferProgress: 0,
    );

    await saveRead();
    await _loadPlayUrl();
  }

  /// 切换播放模式
  void changePlayMode() {
    state = state.copyWith(playMode: state.playMode.next());
  }

  /// 更新音频播放通知（内部方法，对应原项目 AudioPlayService.upAudioPlayNotification）
  void _updateAudioPlayNotification({
    required bool isPlaying,
    Duration? position,
    Duration? duration,
  }) {
    if (_audioHandler == null || state.book == null) {
      return;
    }

    final audioTitle =
        state.currentChapter?.title ?? AppI18n.t('unknown_audio');

    _audioHandler!.updateAudioPlayNotification(
      bookName: state.book!.name,
      audioTitle: audioTitle,
      isPlaying: isPlaying,
      position: position ?? Duration(seconds: state.currentPosition.toInt()),
      duration:
          duration ?? Duration(milliseconds: (state.duration * 1000).toInt()),
    );
  }

  /// 调整播放速度
  void adjustSpeed(double speed) {
    if (speed < 0.5 || speed > 3.0) {
      state = state.copyWith(error: AppI18n.t('speed_range'));
      return;
    }

    state = state.copyWith(speed: speed);
    unawaited(_player.setRate(speed));
  }

  /// 更新播放进度
  void updateProgress(double position, double duration) {
    state = state.copyWith(currentPosition: position, duration: duration);
  }

  /// 跳转到指定位置
  Future<void> seekTo(double position) async {
    if (position < 0 || (state.duration > 0 && position > state.duration)) {
      return;
    }

    state = state.copyWith(currentPosition: position);
    await _player.seek(Duration(milliseconds: (position * 1000).toInt()));
  }

  /// 清除播放状态
  void clear() {
    _timer?.cancel();
    _timer = null;
    _timeMinute = 0;
    unawaited(_player.stop());
    state = const AudioPlayState();
  }

  /// 初始化书籍（对应原项目 AudioPlay.initBook）
  Future<void> initBook(Book book) async {
    final isSameBook = state.book?.bookUrl == book.bookUrl;
    if (isSameBook) {
      unawaited(upData(book));
    } else {
      await resetData(book);
      // 开始听书（对应上游 AudioPlay START_READ）
      SourceCallBack.callBackBook(
        event: SourceCallBack.startRead,
        source: state.bookSource,
        book: book,
        chapter: state.currentChapter,
      );
    }
  }

  /// 更新数据（对应原项目 AudioPlay.upData）
  Future<void> upData(Book book) async {
    state = state.copyWith(book: book);

    // 从数据库获取章节数量（对应原项目 Line 78）
    final chapterCount = await appDb.bookChapterDao.getChapterCount(
      book.bookUrl,
    );

    // 计算模拟章节数（对应原项目 Line 79-83）
    final simulatedCount = book.readSimulating()
        ? book.simulatedTotalChapterNum()
        : chapterCount;

    state = state.copyWith(
      chapterSize: chapterCount,
      simulatedChapterSize: simulatedCount,
    );

    // 如果当前章节索引变化，需要重置播放状态（对应原项目 Line 84-90）
    if (state.currentIndex != book.durChapterIndex) {
      await stop();
      state = state.copyWith(
        currentIndex: book.durChapterIndex,
        currentPosition: 0.0,
        duration: 0.0,
        durChapterPos: book.durChapterPos,
        durAudioSize: 0,
      );
    }

    // 更新当前章节信息（对应原项目 upDurChapter）
    await upDurChapter();
  }

  /// 重置数据（对应原项目 AudioPlay.resetData）
  Future<void> resetData(Book book) async {
    await stop();

    // 从数据库获取章节数量（对应原项目 Line 97）
    final chapterCount = await appDb.bookChapterDao.getChapterCount(
      book.bookUrl,
    );

    // 计算模拟章节数（对应原项目 Line 98-102）
    final simulatedCount = book.readSimulating()
        ? book.simulatedTotalChapterNum()
        : chapterCount;

    // 获取书源（对应原项目 bookSource = book.getBookSource()）
    BookSource? bookSource;
    if (book.origin.isNotEmpty) {
      bookSource = await appDb.bookSourceDao.getBookSource(book.origin);
    }

    state = state.copyWith(
      book: book,
      bookSource: bookSource,
      chapterSize: chapterCount,
      simulatedChapterSize: simulatedCount,
      currentIndex: book.durChapterIndex,
      currentPosition: 0.0,
      duration: 0.0,
      durChapterPos: book.durChapterPos,
      durAudioSize: 0,
      bufferProgress: 0, // 重置缓冲进度（对应原项目 Line 109）
    );

    // 更新当前章节信息（对应原项目 upDurChapter）
    await upDurChapter();

    // 发送缓冲进度事件（对应原项目 postEvent(AUDIO_BUFFER_PROGRESS, 0)）
    postEvent(EventBus.audioBufferProgress, 0);
  }

  /// 设置定时器（对应原项目 AudioPlay.setTimer）
  void setTimer(int minute) {
    _timeMinute = minute;
    _doDs();
  }

  /// 增加定时器（对应原项目 AudioPlay.addTimer）
  void addTimer() {
    if (_timeMinute == 180) {
      _timeMinute = 0;
    } else {
      _timeMinute += 10;
      if (_timeMinute > 180) {
        _timeMinute = 180;
      }
    }
    _doDs();
  }

  /// 获取当前定时分钟数
  int get timeMinute => _timeMinute;

  /// 执行定时任务（对应原项目 AudioPlayService.doDs）
  void _doDs() {
    _timer?.cancel();

    if (_timeMinute <= 0) {
      return;
    }

    state = state.copyWith(timeMinute: _timeMinute);

    _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (state.isPlaying) {
        if (_timeMinute > 0) {
          _timeMinute--;
        }

        state = state.copyWith(timeMinute: _timeMinute);

        if (_timeMinute == 0) {
          unawaited(pause());
          timer.cancel();
        }
      }
    });
  }

  /// 更新 WakeLock 状态（对应原项目 wakeLock.acquire/release）
  ///
  /// 当 audioPlayUseWakeLock 配置为 true 且正在播放时保持屏幕常亮
  void _updateWakeLock(bool isPlaying) {
    if (!AppConfig.instance.audioPlayUseWakeLock) return;
    if (isPlaying) {
      unawaited(WakelockPlus.enable());
    } else {
      unawaited(WakelockPlus.disable());
    }
  }
}

/// 播放模式扩展方法
extension PlayModeExtension on PlayMode {
  /// 获取下一个播放模式
  PlayMode next() {
    switch (this) {
      case PlayMode.listEndStop:
        return PlayMode.singleLoop;
      case PlayMode.singleLoop:
        return PlayMode.random;
      case PlayMode.random:
        return PlayMode.listLoop;
      case PlayMode.listLoop:
        return PlayMode.listEndStop;
    }
  }

  /// 获取模式名称
  String get name {
    switch (this) {
      case PlayMode.listEndStop:
        return AppI18n.t('play_mode_list_end_stop');
      case PlayMode.singleLoop:
        return AppI18n.t('play_mode_single_loop');
      case PlayMode.random:
        return AppI18n.t('play_mode_random');
      case PlayMode.listLoop:
        return AppI18n.t('play_mode_list_loop');
    }
  }
}
