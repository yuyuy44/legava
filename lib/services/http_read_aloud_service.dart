/// HTTP朗读服务 - 对应原 Android 项目的 service/HttpReadAloudService.kt
///
/// 使用在线TTS API进行文本转语音，支持音频缓存和流式播放
///
/// 核心功能：
/// 1. 从 HTTP TTS API 下载音频
/// 2. 使用 just_audio 播放音频
/// 3. 音频文件缓存（MD5 命名）
/// 4. 预下载下一章音频
/// 5. 进度跟踪和错误处理
/// 6. 段落导航（prevP/nextP 继承自基类）
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as path;
import 'package:legava/utils/app_paths.dart'; // AppPaths

import 'package:legava/data/entities/http_tts.dart';
import 'package:legava/models/analyze_rule/analyze_url.dart';
import 'package:legava/helpers/http/str_response.dart';
import 'package:legava/utils/md5_utils.dart';
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/services/paragraph_prefetch_state.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';
import 'base_read_aloud_service.dart' show BaseReadAloudController;

/// HTTP朗读服务
///
/// 继承 BaseReadAloudController，实现 HTTP TTS 引擎播放音频
/// 对应原项目 HttpReadAloudService : BaseReadAloudService, Player.Listener
class HttpReadAloudService extends BaseReadAloudController {
  static final HttpReadAloudService _instance =
      HttpReadAloudService._internal();
  factory HttpReadAloudService() => _instance;
  HttpReadAloudService._internal();

  /// 有效段落间隔：引擎级 pauseDuration 优先于全局配置
  /// （对应上游 HttpTTS.pauseDuration，0 表示沿用全局值）
  int _effectiveParagraphInterval() {
    final engine = _httpTTS?.pauseDuration ?? 0;
    return engine > 0
        ? engine
        : AppConfig.instance.readAloudParagraphInterval;
  }

  /// 二进制 TTS 响应是否其实是文本错误页（HTML/JSON/XML）
  ///
  /// 音频格式通常以固定 magic 开头（ID3 / RIFF / OggS / fLaC / 0xFFFB），
  /// 文本错误页则以空白 + `<` 或 `{` 开头。仅在明确是文本时判为错误，
  /// 不误伤以这些字符开头的罕见二进制。
  static bool _looksLikeTextError(List<int> bytes) {
    if (bytes.isEmpty) return false;
    var i = 0;
    while (i < bytes.length && i < 16 && _isJsonWhitespace(bytes[i])) {
      i++;
    }
    if (i >= bytes.length) return false;
    final first = bytes[i];
    return first == 0x3C || first == 0x7B; // '<' 或 '{'
  }

  static bool _isJsonWhitespace(int byte) =>
      byte == 0x20 || byte == 0x09 || byte == 0x0A || byte == 0x0D;

  // ==================== 播放器 ====================

  /// just_audio 播放器实例
  /// 段落预取状态（对应上游 paragraphPrefetchState）
  ///
  /// key 由「当前章节 + TTS 配置」组成：同一请求只预取一次，
  /// 换章/换音色/换流式开关才重新 arm。
  final ParagraphPrefetchState<
    ({String bookUrl, int index, String ttsUrl, int rate, bool stream})
  >
  _paragraphPrefetchState = ParagraphPrefetchState();

  AudioPlayer? _audioPlayer;
  // 保存音频流订阅引用，便于 dispose 时取消（避免事件回调在 player 销毁后仍触发）
  StreamSubscription? _playerStateSub;
  StreamSubscription? _processingStateSub;
  StreamSubscription? _sequenceStateSub;
  StreamSubscription? _errorSub;

  /// HTTP TTS 配置
  HttpTTS? _httpTTS;

  /// 语速（对应原项目 speechRate = AppConfig.speechRatePlay + 5）
  int _speechRate = 0;

  // ==================== 下载管理 ====================

  /// TTS 音频缓存目录
  String? _cacheDir;

  /// 下载任务锁（防止重复下载）
  final Map<String, Completer<void>> _downloadLocks = {};

  /// 下载错误计数（对应原项目 downloadErrorNo）
  int _downloadErrorNo = 0;

  /// 上次发送登录过期事件的时间（A#33 去重冷却）
  int _lastLoginExpiredNotifyAt = 0;

  /// 登录过期提示冷却时长（60s，避免连环弹登录页）
  static const int _loginExpiredCooldownMs = 60 * 1000;

  /// 播放错误计数（对应原项目 playErrorNo）
  int _playErrorNo = 0;

  /// 进度更新任务（对应原项目 playIndexJob）
  Timer? _progressUpdateTimer;

  // ==================== 事件通知 ====================

  /// 进度更新事件控制器
  final StreamController<int> _progressController =
      StreamController<int>.broadcast();

  /// 进度更新事件流（监听朗读进度变化）
  Stream<int> get progressStream => _progressController.stream;

  // ==================== 初始化 ====================

  /// 初始化服务
  Future<void> initService() async {
    // 若已存在旧 player，先取消旧订阅并释放，避免重复初始化时泄漏
    if (_audioPlayer != null) {
      await _playerStateSub?.cancel();
      await _processingStateSub?.cancel();
      await _sequenceStateSub?.cancel();
      await _errorSub?.cancel();
      await _audioPlayer?.dispose();
    }
    _audioPlayer = AudioPlayer();

    // 监听播放状态变化（对应原项目 Player.Listener）
    _playerStateSub = _audioPlayer!.playerStateStream.listen((state) {
      _onPlayerStateChanged(state);
    });

    // 监听处理状态变化
    _processingStateSub = _audioPlayer!.processingStateStream.listen((
      processingState,
    ) {
      // 对应原项目 onTimelineChanged
      if (processingState == ProcessingState.idle) {
        // 准备播放列表
      }
    });

    // 监听序列索引变化（对应原项目 onMediaItemTransition）
    _sequenceStateSub = _audioPlayer!.sequenceStateStream.listen((
      sequenceState,
    ) {
      final currentIndex = sequenceState.currentIndex;
      if (currentIndex != null && currentIndex > 0) {
        _onMediaItemTransition(currentIndex);
      }
    });

    // 监听播放错误（对应原项目 onPlayerError）
    _errorSub = _audioPlayer!.errorStream.listen((error) {
      unawaited(_onPlayerError(error));
    });

    // 获取缓存目录
    await _initCacheDir();

    // 初始化语速
    _speechRate = AppConfig.instance.speechRatePlay + 5;
  }

  /// 初始化缓存目录
  Future<void> _initCacheDir() async {
    _cacheDir = path.join(await AppPaths.cacheDir, 'httpTTS');

    final cacheDir = Directory(_cacheDir!);
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
      return;
    }
    // 清理上次异常退出留下的 .part 残留（原子发布的临时文件）
    try {
      await for (final entity in cacheDir.list()) {
        if (entity is File && entity.path.endsWith('.part')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // 清理失败不影响朗读
    }
  }

  /// 设置 HTTP TTS 配置
  Future<void> setHttpTTS(HttpTTS httpTTS) async {
    _httpTTS = httpTTS;
  }

  // ==================== 播放控制（实现基类抽象方法） ====================

  /// 播放（对应原项目 HttpReadAloudService.play Line 113-128）
  @override
  Future<void> play() async {
    pageChanged = false;
    await _audioPlayer?.stop();

    if (contentList.isEmpty) {
      AppLog().putDebug('朗读列表为空');
      // 对应原项目 ReadBook.readAloud()
      return;
    }

    // 对应原项目 super.play()
    isRun = true;
    pause = false;
    postEvent(EventBus.aloudState, 1); // Status.PLAY

    // 对应原项目 if (AppConfig.streamReadAloudAudio)
    if (AppConfig.instance.streamReadAloudAudio) {
      await _downloadAndPlayAudiosStream();
    } else {
      await _downloadAndPlayAudios();
    }
  }

  /// 停止播放（对应原项目 HttpReadAloudService.playStop Line 130-133）
  @override
  Future<void> playStop() async {
    await _audioPlayer?.stop();
    _progressUpdateTimer?.cancel();
    // 对应上游 cancelParagraphPrefetch：停止朗读后不再保留预取令牌
    _paragraphPrefetchState.clear();
  }

  /// 暂停朗读（对应原项目 HttpReadAloudService.pauseReadAloud Line 447-453）
  @override
  Future<void> pauseReadAloud({bool abandonFocus = true}) async {
    // 对应原项目 super.pauseReadAloud(abandonFocus)
    pause = true;
    postEvent(EventBus.aloudState, 3); // Status.PAUSE
    uploadProgress();

    _progressUpdateTimer?.cancel();
    try {
      await _audioPlayer?.pause();
    } catch (_) {}
  }

  /// 恢复朗读（对应原项目 HttpReadAloudService.resumeReadAloud Line 455-465）
  @override
  Future<void> resumeReadAloud() async {
    // 对应原项目 super.resumeReadAloud()
    pause = false;
    postEvent(EventBus.aloudState, 1); // Status.PLAY

    try {
      if (pageChanged) {
        await play();
      } else {
        await _audioPlayer?.play();
        _upPlayPos();
      }
    } catch (_) {}
  }

  /// 更新语速（对应原项目 HttpReadAloudService.upSpeechRate Line 497-506）
  @override
  Future<void> upSpeechRate({bool reset = false}) async {
    _speechRate = AppConfig.instance.speechRatePlay + 5;
    await _audioPlayer?.stop();

    if (AppConfig.instance.streamReadAloudAudio) {
      await _downloadAndPlayAudiosStream();
    } else {
      await _downloadAndPlayAudios();
    }
  }

  // ==================== 核心播放逻辑 ====================

  /// 批量下载并播放（对应原项目 HttpReadAloudService.downloadAndPlayAudios Line 145-191）
  Future<void> _downloadAndPlayAudios() async {
    await _audioPlayer?.stop();

    if (_httpTTS == null) {
      AppLog().put('TTS 配置为空');
      return;
    }

    final audioSources = <UriAudioSource>[];
    final intervalMs = _effectiveParagraphInterval();

    for (int i = nowSpeak; i < contentList.length; i++) {
      var text = contentList[i];

      // 如果是当前段落且有起始位置，截取文本
      if (paragraphStartPos > 0 && i == nowSpeak) {
        text = text.substring(paragraphStartPos);
      }

      final fileName = _md5SpeakFileName(text);
      final speakText = text.replaceAll(AppPattern.notReadAloudRegex, '');

      if (speakText.isEmpty) {
        AppLog().put('阅读段落内容为空，使用无声音频代替。\n朗读文本：$text');
        await _createSilentAudio(fileName);
      } else if (!await _hasSpeakFile(fileName)) {
        try {
          final bytes = await _getSpeakBytes(_httpTTS!, speakText);
          if (bytes != null) {
            await _createSpeakFile(fileName, bytes);
          } else {
            await _createSilentAudio(fileName);
          }
        } catch (e) {
          await pauseReadAloud();
          return;
        }
      }

      final file = await _getSpeakFile(fileName);
      if (await file.exists()) {
        audioSources.add(AudioSource.uri(Uri.file(file.path)));
      }

      // 段落间隔静音（A#33）：段落之间插入静音间隔
      final pauseDuration = normalizeHttpTtsPauseDuration(intervalMs);
      if (shouldInsertHttpTtsPause(i, contentList.length - 1, pauseDuration)) {
        final silentName = '_interval_${pauseDuration}ms';
        if (!await _hasSpeakFile(silentName)) {
          await _createSilentAudio(silentName, pauseDuration);
        }
        final silentFile = await _getSpeakFile(silentName);
        if (await silentFile.exists()) {
          audioSources.add(AudioSource.uri(Uri.file(silentFile.path)));
        }
      }
    }

    // 预下载下一章音频
    unawaited(_preDownloadAudios());

    // 设置播放列表并开始播放
    if (audioSources.isNotEmpty) {
      try {
        await _audioPlayer?.setAudioSources(audioSources, initialIndex: 0);
        await _audioPlayer?.play();
      } catch (e) {
        AppLog().put('播放音频出错: $e');
      }
    }
  }

  /// 流式下载并播放（对应原项目 HttpReadAloudService.downloadAndPlayAudiosStream Line 219-257）
  Future<void> _downloadAndPlayAudiosStream() async {
    await _audioPlayer?.stop();

    if (_httpTTS == null) {
      AppLog().put('TTS 配置为空');
      return;
    }

    final audioSources = <UriAudioSource>[];
    final intervalMs = _effectiveParagraphInterval();

    for (int i = nowSpeak; i < contentList.length; i++) {
      var text = contentList[i];

      if (paragraphStartPos > 0 && i == nowSpeak) {
        text = text.substring(paragraphStartPos);
      }

      final speakText = text.replaceAll(AppPattern.notReadAloudRegex, '');
      final fileName = _md5SpeakFileName(text);

      if (speakText.isEmpty) {
        AppLog().put('阅读段落内容为空，使用无声音频代替。\n朗读文本：$speakText');
        await _createSilentAudio(fileName);
        final file = await _getSpeakFile(fileName);
        if (await file.exists()) {
          audioSources.add(AudioSource.uri(Uri.file(file.path)));
        }
      } else {
        final audioFile = await _getSpeakFile(fileName);

        if (await audioFile.exists()) {
          audioSources.add(AudioSource.uri(Uri.file(audioFile.path)));
        } else {
          // 流式模式：先下载再播放
          try {
            await _downloadAudio(fileName, speakText);
            final downloadedFile = await _getSpeakFile(fileName);
            if (await downloadedFile.exists()) {
              audioSources.add(AudioSource.uri(Uri.file(downloadedFile.path)));
            }
          } catch (e) {
            AppLog().put('流式下载失败: $e');
            await _createSilentAudio(fileName);
            final file = await _getSpeakFile(fileName);
            if (await file.exists()) {
              audioSources.add(AudioSource.uri(Uri.file(file.path)));
            }
          }
        }
      }

      // 段落间隔静音（A#33）：段落之间插入静音间隔
      final pauseDuration = normalizeHttpTtsPauseDuration(intervalMs);
      if (shouldInsertHttpTtsPause(i, contentList.length - 1, pauseDuration)) {
        final silentName = '_interval_${pauseDuration}ms';
        if (!await _hasSpeakFile(silentName)) {
          await _createSilentAudio(silentName, pauseDuration);
        }
        final silentFile = await _getSpeakFile(silentName);
        if (await silentFile.exists()) {
          audioSources.add(AudioSource.uri(Uri.file(silentFile.path)));
        }
      }
    }

    // 预下载下一章音频
    unawaited(_preDownloadAudios());

    if (audioSources.isNotEmpty) {
      try {
        await _audioPlayer?.setAudioSources(audioSources, initialIndex: 0);
        await _audioPlayer?.play();
      } catch (e) {
        AppLog().put('播放音频出错: $e');
      }
    }
  }

  // ==================== 进度更新 ====================

  /// 更新播放位置（对应原项目 HttpReadAloudService.upPlayPos Line 467-492）
  void _upPlayPos() {
    _progressUpdateTimer?.cancel();
    final textChapter = this.textChapter;
    if (textChapter == null) return;

    if (paragraphMode) {
      // 对应上游段落模式 mediaId → index → paragraphStarted / upTtsProgress
      paragraphStarted(nowSpeak);
      return;
    }

    upTtsProgress(readAloudNumber + 1);

    final duration = _audioPlayer?.duration;
    if (duration == null || duration.inMilliseconds <= 0) return;

    final speakTextLength = contentList[nowSpeak].length;
    if (speakTextLength <= 0) return;

    final sleepMs = duration.inMilliseconds ~/ speakTextLength;

    _progressUpdateTimer = Timer.periodic(Duration(milliseconds: sleepMs), (_) {
      final position = _audioPlayer?.position;
      final dur = _audioPlayer?.duration;
      if (position == null || dur == null || dur.inMilliseconds <= 0) return;

      final start =
          speakTextLength * position.inMilliseconds ~/ dur.inMilliseconds;

      for (int i = start; i <= contentList[nowSpeak].length; i++) {
        if (pageIndex + 1 < textChapter.pageSize &&
            readAloudNumber + i > textChapter.getReadLength(pageIndex + 1)) {
          pageIndex++;
          moveToNextPage();
          upTtsProgress(readAloudNumber + i);
        }
      }
    });
  }

  // ==================== 播放器事件处理 ====================

  /// 播放器状态变化回调（对应原项目 onPlaybackStateChanged Line 508-534）
  void _onPlayerStateChanged(PlayerState state) {
    switch (state.processingState) {
      case ProcessingState.idle:
        // 空闲
        break;

      case ProcessingState.loading:
        // 加载中
        break;

      case ProcessingState.buffering:
        // 缓冲中
        break;

      case ProcessingState.ready:
        // 准备好（对应原项目 Player.STATE_READY）
        if (pause) return;
        unawaited(_audioPlayer?.play());
        _upPlayPos();
        break;

      case ProcessingState.completed:
        // 结束（对应原项目 Player.STATE_ENDED）
        _playErrorNo = 0;
        _updateNextPos();
        unawaited(_audioPlayer?.stop());
        break;
    }
  }

  /// 媒体项转换回调（对应原项目 onMediaItemTransition Line 548-555）
  void _onMediaItemTransition(int newIndex) {
    _playErrorNo = 0;
    _updateNextPos();
    _upPlayPos();
  }

  /// 更新下一个位置（对应原项目 HttpReadAloudService.updateNextPos Line 135-143）
  void _updateNextPos() {
    if (paragraphMode) {
      // 上游段落模式：updateNextPos 直接 paragraphFinished(nowSpeak)，
      // 不做页模式的章内偏移累加；队列读完才跳章。
      if (paragraphFinished(nowSpeak)) {
        unawaited(nextChapter(auto: true));
      }
      return;
    }
    readAloudNumber += contentList[nowSpeak].length + 1 - paragraphStartPos;
    paragraphStartPos = 0;
    if (nowSpeak < contentList.length - 1) {
      nowSpeak++;
    } else {
      // 本章朗读完毕自动跳章，消耗章节定时
      unawaited(nextChapter(auto: true));
    }
  }

  // ==================== 音频下载 ====================

  /// 获取音频字节数据（对应原项目 HttpReadAloudService.getSpeakStream Line 324-398）
  ///
  /// 返回音频字节数据，失败返回 null
  Future<Uint8List?> _getSpeakBytes(HttpTTS httpTts, String speakText) async {
    while (true) {
      try {
        final analyzeUrl = AnalyzeUrl(
          mUrl: httpTts.url,
          speakText: speakText,
          speakSpeed: _speechRate,
          source: httpTts,
          readTimeout: 300 * 1000,
        );

        // 使用 getByteArrayAwait 获取原始二进制音频数据
        // 对应原项目使用 InputStream 直接写入二进制数据
        // 不能使用 getStrResponseAwait，因为字符串编码会损坏二进制音频数据
        List<int> audioBytes;

        // 执行 JS 规则（对应原项目 Line 340-343）
        final checkJs = httpTts.loginCheckJs;
        if (checkJs != null && checkJs.isNotEmpty) {
          // 有 JS 检查规则时，先通过 StrResponse 获取响应，执行 JS 后再获取字节数据
          var response = await analyzeUrl.getStrResponseAwait();
          try {
            final jsResult = await analyzeUrl.evalJSAsync(
              checkJs,
              result: response,
            );
            if (jsResult is StrResponse) {
              response = jsResult;
            }
          } catch (e) {
            AppLog().put('JS执行错误: $e');
          }

          // 检查 Content-Type（对应原项目 Line 344-356）
          final contentType = response.headers['content-type'];
          if (contentType != null) {
            final ct = contentType.split(';').first.trim();
            if (ct == 'application/json' || ct.startsWith('text/')) {
              throw Exception('TTS服务器返回错误: ${response.body}');
            }
            final expectedCt = httpTts.contentType;
            if (expectedCt != null && expectedCt.isNotEmpty) {
              if (!RegExp(expectedCt).hasMatch(ct)) {
                throw Exception('TTS服务器返回错误，Content-Type不匹配: $ct');
              }
            }
          }

          // 从 StrResponse 的 body 解析字节数据
          final body = response.body;
          if (body != null && body.isNotEmpty) {
            try {
              audioBytes = base64Decode(body);
            } catch (_) {
              // 如果不是 base64，使用 UTF-8 编码（适用于文本型 TTS 响应）
              audioBytes = utf8.encode(body);
            }
          } else {
            return null;
          }
        } else {
          // 无 JS 检查规则时，直接获取二进制数据
          audioBytes = await analyzeUrl.getByteArrayAwait();

          // 上游 HttpReadAloudService 对二进制路径也做 Content-Type 校验；
          // getByteArrayAwait 不返回 headers，这里改为校验响应体特征：
          // HTML 错误页 / JSON 错误响应即便 Content-Type 配错也不能当音频播放，
          // 否则鉴权失败会被静默写进缓存，排障时完全看不到线索。
          if (_looksLikeTextError(audioBytes)) {
            final preview = String.fromCharCodes(
              audioBytes.take(200),
            );
            throw Exception('TTS服务器返回错误: $preview');
          }
        }

        // 重置错误计数
        _downloadErrorNo = 0;

        return Uint8List.fromList(audioBytes);
      } catch (e) {
        _downloadErrorNo++;
        final errorMsg = e.toString();
        AppLog().put('TTS下载错误\n$errorMsg');

        // A#33: 检测登录过期（401/403 或包含登录相关关键字），自动重开登录页
        //
        // 去重冷却：连续下载失败会多次命中同一判定，若不冷却会连环弹出
        // 多个登录页。同一引擎实例只提示一次，60s 内不重复
        // （对应上游同一会话仅提示一次的行为）。
        final lower = errorMsg.toLowerCase();
        final isLoginExpired =
            lower.contains('401') ||
            lower.contains('403') ||
            lower.contains('login') ||
            lower.contains('expired') ||
            lower.contains('unauthorized') ||
            lower.contains('认证失败') ||
            lower.contains('登录过期');
        if (isLoginExpired && _httpTTS != null) {
          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - _lastLoginExpiredNotifyAt > _loginExpiredCooldownMs) {
            _lastLoginExpiredNotifyAt = now;
            postEvent(EventBus.readAloudLoginExpired, _httpTTS!.id);
          }
        }

        if (_downloadErrorNo > 5) {
          AppLog().put('TTS服务器连续5次错误，已暂停阅读。');
          rethrow;
        }

        // 对应原项目：其他错误使用无声音频代替
        AppLog().put('TTS下载音频出错，使用无声音频代替。\n朗读文本：$speakText');
        return null;
      }
    }
  }

  /// 下载音频文件（带锁，防止重复下载）
  Future<void> _downloadAudio(String fileName, String speakText) async {
    if (_downloadLocks.containsKey(fileName)) {
      await _downloadLocks[fileName]!.future;
      return;
    }

    final completer = Completer<void>();
    _downloadLocks[fileName] = completer;

    try {
      if (_httpTTS == null) {
        throw Exception('HTTP TTS 配置为空');
      }

      final bytes = await _getSpeakBytes(_httpTTS!, speakText);
      if (bytes != null) {
        await _createSpeakFile(fileName, bytes);
      } else {
        await _createSilentAudio(fileName);
      }
      completer.complete();
    } catch (e) {
      completer.completeError(e);
      rethrow;
    } finally {
      _downloadLocks.remove(fileName);
    }
  }

  // ==================== 预下载下一章 ====================

  /// 预下载下一章音频（上游 preDownloadAudios；段落模式走
  /// tryStartParagraphPrefetch 的分块语义）。
  Future<void> _preDownloadAudios() async {
    final notifier = readBookNotifier;
    if (notifier == null) return;

    try {
      final nextTextChapter = notifier.nextTextChapter;
      if (nextTextChapter == null || _httpTTS == null) return;
      final current = textChapter;
      if (current == null) return;

      // 对应上游 armParagraphPrefetch：同一朗读请求只预取一次，
      // 换章/换音色/换流式开关才重新 arm。
      final requestKey = (
        bookUrl: current.chapter.bookUrl as String,
        index: current.chapter.index as int,
        ttsUrl: _httpTTS!.url,
        rate: _speechRate,
        stream: AppConfig.instance.streamReadAloudAudio,
      );
      _paragraphPrefetchState.arm(requestKey);

      final List<String> contentList;
      if (paragraphMode) {
        // 按显示项分块，缓存名才与实际播放的 chunk 文本一致；未排版完的
        // 下一章没有段落坐标则跳过。本端沿用阅读器的相邻章节预取，
        // 不另起 TTS 专用的 lookahead 加载（上游 claimLoad 那条路）。
        if (!nextTextChapter.isCompleted) return;
        // 对应上游 tryStartParagraphPrefetch 的 claimAttempt：
        // 同一目标只真正发起一次预取，避免每次重建播放列表都重跑。
        if (!_paragraphPrefetchState.claimAttempt(requestKey)) return;
        contentList = ParagraphSpeechQueue.buildPrefetch(
          buildParagraphItems(nextTextChapter),
          BaseReadAloudController.paragraphSpeechLimit,
        ).map((speech) => speech.text).toList();
      } else {
        contentList = nextTextChapter
            .getNeedReadAloud(pageSplit: readAloudByPage, pageEndIndex: 1)
            .split('\n')
            .where((it) => it.isNotEmpty)
            .take(10)
            .toList();
      }

      for (final content in contentList) {
        final fileName = _md5SpeakFileName(content, nextTextChapter.title);
        final speakText = content.replaceAll(AppPattern.notReadAloudRegex, '');

        if (speakText.isEmpty) {
          await _createSilentAudio(fileName);
        } else if (!await _hasSpeakFile(fileName)) {
          try {
            // 带锁：重复预取并发写同一 .part 会互相顶掉。
            await _downloadAudio(fileName, speakText);
          } catch (_) {
            // 单个段落下载失败不影响其他段落
          }
        }
      }
    } catch (e) {
      AppLog().put('预下载下一章音频失败: $e');
    }
  }

  // ==================== 文件管理 ====================

  /// 生成 MD5 文件名（对应原项目 HttpReadAloudService.md5SpeakFileName Line 400-403）
  String _md5SpeakFileName(String content, [String? chapterTitle]) {
    final titleMd5 = MD5Utils.md5Encode16(
      chapterTitle ?? textChapter?.title ?? '',
    );
    final contentMd5 = MD5Utils.md5Encode16(
      '${_httpTTS?.url}-|-$_speechRate-|-$content',
    );
    return '${titleMd5}_$contentMd5';
  }

  /// 获取音频文件
  Future<File> _getSpeakFile(String fileName) async {
    if (_cacheDir == null) {
      throw Exception('缓存目录未初始化');
    }
    return File(path.join(_cacheDir!, '$fileName.mp3'));
  }

  /// 检查音频文件是否存在
  Future<bool> _hasSpeakFile(String fileName) async {
    final file = await _getSpeakFile(fileName);
    return file.exists();
  }

  /// 创建音频文件（对应原项目 HttpReadAloudService.createSpeakFile Line 422-428）
  ///
  /// 对齐上游 `HttpTtsFileCache` 的**原子发布**语义：
  /// 1. 空响应不落盘——否则会缓存一个 0 字节文件，`_hasSpeakFile` 之后
  ///    一直命中，这段永远只能播静音；
  /// 2. 先写 `.part` 再 rename——播放器/预下载并发读时，要么看不到文件，
  ///    要么看到完整文件，不会读到写了一半的 mp3。
  Future<void> _createSpeakFile(String fileName, Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw StateError('empty http tts response');
    }
    final file = await _getSpeakFile(fileName);
    final partFile = File('${file.path}.part');
    await partFile.writeAsBytes(bytes, flush: true);
    if (await file.exists()) {
      // Windows 上 rename 到已存在文件会失败，先删再顶替
      await file.delete();
    }
    await partFile.rename(file.path);
  }

  /// 创建静音音频（对应原项目 HttpReadAloudService.createSilentSound Line 405-408）
  ///
  /// [durationMs] 为 0 时写固定短静音 MP3（对应上游 R.raw.silent_sound，
  /// 空朗读文本的替代音频）；大于 0 时按时长生成 WAV（段落间隔静音，
  /// 对应上游 generateSilentWavBytes）——时长设置只有生成真实时长的
  /// 音频才会生效。
  Future<void> _createSilentAudio(String fileName, [int durationMs = 0]) async {
    final audioFile = await _getSpeakFile(fileName);
    final bytes = durationMs > 0
        ? generateSilentWavBytes(durationMs)
        : base64Decode(_silentMp3Base64);
    // 同样走 .part → rename，避免并发读到半截音频
    final partFile = File('${audioFile.path}.part');
    await partFile.writeAsBytes(bytes, flush: true);
    if (await audioFile.exists()) {
      await audioFile.delete();
    }
    await partFile.rename(audioFile.path);
  }

  /// 固定短静音 MP3（对应原项目 R.raw.silent_sound，空朗读文本替代用）
  static const String _silentMp3Base64 =
        'SUQzBAAAAAAAI1RTU0UAAAAPAAADTGF2ZjU4Ljc2LjEwMAAAAAAAAAAAAAAA//tQxAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABMYXZjNTguMTM0LjEwMAAAAAAAAAAAAAAA//sQxAADwAABpAAAAAAAAASW5mbwAAAA8AAAAEAAABIADAwMDAwMDAwMDAwMDAwMDAwMDAwMDAwMDV1dXV1dXV1dXV1dXV1dXV1dXV1dXV6urq6urq6urq6urq6urq6urq6urq6v//////////////////////////////////8AAAAATGF2YzU4LjEzNA==';

  /// 间隔静音时长上限（对应上游 MAX_HTTP_TTS_PAUSE_MS）
  static const int maxHttpTtsPauseMs = 10000;

  /// 生成指定时长的静音 WAV（对应上游 generateSilentWavBytes Line 103-128）
  ///
  /// 24kHz / 单声道 / 16bit PCM，44 字节 WAV 头 + 零样本数据区。
  static Uint8List generateSilentWavBytes(int durationMs) {
    const sampleRate = 24000;
    const channelCount = 1;
    const bitsPerSample = 16;
    const bytesPerSample = bitsPerSample ~/ 2;
    final normalizedDuration = normalizeHttpTtsPauseDuration(durationMs);
    final dataSize =
        sampleRate * channelCount * bytesPerSample * normalizedDuration ~/ 1000;
    final bytes = Uint8List(44 + dataSize);
    final data = ByteData.view(bytes.buffer);
    var offset = 0;
    void putAscii(String text) {
      for (var i = 0; i < text.length; i++) {
        data.setUint8(offset++, text.codeUnitAt(i));
      }
    }

    void putUint32(int value) {
      data.setUint32(offset, value, Endian.little);
      offset += 4;
    }

    void putUint16(int value) {
      data.setUint16(offset, value, Endian.little);
      offset += 2;
    }

    putAscii('RIFF');
    putUint32(36 + dataSize);
    putAscii('WAVE');
    putAscii('fmt ');
    putUint32(16); // fmt chunk size
    putUint16(1); // PCM
    putUint16(channelCount);
    putUint32(sampleRate);
    putUint32(sampleRate * channelCount * bytesPerSample); // byte rate
    putUint16(channelCount * bytesPerSample); // block align
    putUint16(bitsPerSample);
    putAscii('data');
    putUint32(dataSize);
    // 数据区全零（静音），Uint8List 默认零初始化
    return bytes;
  }

  /// 归一化间隔时长（对应上游 normalizeHttpTtsPauseDuration，0..10000ms）
  static int normalizeHttpTtsPauseDuration(int durationMs) =>
      durationMs.clamp(0, maxHttpTtsPauseMs);

  /// 是否应在当前位置插入间隔静音（对应上游 shouldInsertHttpTtsPause）
  static bool shouldInsertHttpTtsPause(
    int index,
    int lastIndex,
    int durationMs,
  ) => index < lastIndex && normalizeHttpTtsPauseDuration(durationMs) > 0;

  /// 删除当前播放的音频文件（对应原项目 HttpReadAloudService.deleteCurrentSpeakFile Line 577-584）
  Future<void> _deleteCurrentSpeakFile() async {
    if (AppConfig.instance.streamReadAloudAudio) return;

    try {
      final sequenceState = _audioPlayer?.sequenceState;
      if (sequenceState == null) return;

      final currentIndex = sequenceState.currentIndex;
      if (currentIndex == null) return;

      final sequence = _audioPlayer?.sequence;
      if (sequence == null || currentIndex >= sequence.length) return;

      final currentSource = sequence[currentIndex];
      if (currentSource is UriAudioSource) {
        final uri = currentSource.uri;
        if (uri.isScheme('file')) {
          final filePath = uri.toFilePath();
          final file = File(filePath);
          if (await file.exists()) {
            await file.delete();
          }
        }
      }
    } catch (_) {}
  }

  /// 清理缓存文件（对应原项目 HttpReadAloudService.removeCacheFile Line 433-444）
  Future<void> cleanCache([String? chapterTitle]) async {
    if (_cacheDir == null) return;

    final cacheDir = Directory(_cacheDir!);
    if (!await cacheDir.exists()) return;

    final titleMd5 = chapterTitle != null
        ? MD5Utils.md5Encode16(chapterTitle)
        : '';

    final now = DateTime.now().millisecondsSinceEpoch;

    await for (final entity in cacheDir.list()) {
      if (entity is File) {
        final fileName = path.basename(entity.path);
        final lastModified = await entity.lastModified();
        final age = now - lastModified.millisecondsSinceEpoch;

        final isCurrentChapter =
            titleMd5.isNotEmpty && fileName.startsWith(titleMd5);
        final isOld = age > 600000; // 10分钟
        final isSilent = await entity.length() == 2160;

        if ((!isCurrentChapter && isOld) || isSilent) {
          await entity.delete();
        }
      }
    }
  }

  /// 清理全部 TTS 缓存（对应上游 SourceLoginJsExtensions.clearTtsCache）
  ///
  /// 与 [cleanCache] 的“只清理过期文件”不同，这里删除 httpTTS 目录下所有文件，
  /// 用于 TTS 源登录脚本主动要求清空缓存。
  Future<void> clearAllCache() async {
    if (_cacheDir == null) {
      await _initCacheDir();
    }
    final cachePath = _cacheDir;
    if (cachePath == null) return;

    final cacheDir = Directory(cachePath);
    if (!await cacheDir.exists()) return;

    await for (final entity in cacheDir.list()) {
      try {
        await entity.delete(recursive: true);
      } catch (_) {
        // 单个文件删除失败不影响其余缓存清理
      }
    }
  }

  // ==================== 播放器错误处理 ====================

  /// 处理播放错误（对应原项目 HttpReadAloudService.onPlayerError Line 557-575）
  Future<void> _onPlayerError(dynamic error) async {
    AppLog().put('朗读错误\n${contentList[nowSpeak]}');
    await _deleteCurrentSpeakFile();
    _playErrorNo++;

    if (_playErrorNo >= 5) {
      AppLog().put('朗读连续5次错误, 最后一次错误代码($error)');
      await pauseReadAloud();
    } else {
      // 对应原项目：尝试跳到下一个
      try {
        if (_audioPlayer?.hasNext == true) {
          await _audioPlayer?.seekToNext();
          await _audioPlayer?.play();
        } else {
          _updateNextPos();
        }
      } catch (_) {
        _updateNextPos();
      }
    }
  }

  // ==================== 资源释放 ====================

  /// 释放资源
  Future<void> disposeService() async {
    await dispose();
    _paragraphPrefetchState.clear();
    // 先取消流订阅，避免 player dispose 后回调仍触发
    await _playerStateSub?.cancel();
    await _processingStateSub?.cancel();
    await _sequenceStateSub?.cancel();
    await _errorSub?.cancel();
    _playerStateSub = null;
    _processingStateSub = null;
    _sequenceStateSub = null;
    _errorSub = null;
    await _audioPlayer?.dispose();
    _audioPlayer = null;
    _httpTTS = null;
    contentList.clear();
    _downloadLocks.clear();
    _progressUpdateTimer?.cancel();
    await _progressController.close();
    await cleanCache(textChapter?.title);
  }
}

/// 全局 HTTP 朗读服务实例
final httpReadAloudService = HttpReadAloudService();
