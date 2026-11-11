/// TTS朗读服务 - 对应原 Android 项目的 service/TTSReadAloudService.kt
///
/// 负责文本转语音朗读功能
///
/// 核心功能：
/// 1. TTS 引擎初始化和配置
/// 2. 文本朗读（支持分段朗读，队列模式）
/// 3. 播放控制（暂停/继续/停止）
/// 4. 语速、音调、音量调整
/// 5. 进度跟踪和事件通知
/// 6. onRangeStart 精确位置跟踪
/// 7. TTS 错误自动重初始化
library;

import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'base_read_aloud_service.dart';

/// TTS状态
enum TtsStatus {
  /// 空闲
  idle,

  /// 朗读中
  speaking,

  /// 已暂停
  paused,

  /// 错误
  error,
}

/// TTS配置
class TtsConfig {
  /// 语速 (0.5 - 2.0)
  final double speechRate;

  /// 音调 (0.5 - 2.0)
  final double pitch;

  /// 音量 (0.0 - 1.0)
  final double volume;

  /// 语言
  final String language;

  /// 引擎
  final String? engine;

  const TtsConfig({
    this.speechRate = 1.0,
    this.pitch = 1.0,
    this.volume = 1.0,
    this.language = 'zh-CN',
    this.engine,
  });

  TtsConfig copyWith({
    double? speechRate,
    double? pitch,
    double? volume,
    String? language,
    String? engine,
  }) {
    return TtsConfig(
      speechRate: speechRate ?? this.speechRate,
      pitch: pitch ?? this.pitch,
      volume: volume ?? this.volume,
      language: language ?? this.language,
      engine: engine ?? this.engine,
    );
  }
}

/// TTS朗读服务
///
/// 继承 BaseReadAloudController，实现系统 TTS 引擎朗读
/// 对应原项目 TTSReadAloudService : BaseReadAloudService, TextToSpeech.OnInitListener
class TtsReadAloudService extends BaseReadAloudController {
  static final TtsReadAloudService _instance = TtsReadAloudService._internal();
  factory TtsReadAloudService() => _instance;
  TtsReadAloudService._internal();

  final FlutterTts _flutterTts = FlutterTts();

  TtsStatus _status = TtsStatus.idle;
  TtsConfig _config = const TtsConfig();

  /// 是否正在初始化
  bool _isInitializing = false;

  /// 初始化完成标志（对应原项目 ttsInitFinish）
  bool _ttsInitFinish = false;

  /// 朗读任务（对应原项目 speakJob）
  Completer<void>? _speakCompleter;

  /// 定时关闭时间（分钟），0 表示未设置
  int _timeMinute = 0;

  /// 定时关闭定时器
  Timer? _dsTimer;

  // ==================== 事件通知 ====================

  /// 进度更新事件控制器
  final StreamController<int> _progressController =
      StreamController<int>.broadcast();

  /// 进度更新事件流（监听朗读进度变化）
  Stream<int> get progressStream => _progressController.stream;

  /// 状态变化事件控制器
  final StreamController<TtsStatus> _statusController =
      StreamController<TtsStatus>.broadcast();

  /// 状态变化事件流
  Stream<TtsStatus> get statusStream => _statusController.stream;

  // ==================== Getter ====================

  /// 当前状态
  TtsStatus get ttsStatus => _status;

  /// 当前配置
  TtsConfig get config => _config;

  /// 是否正在说话
  bool get isSpeaking => _status == TtsStatus.speaking;

  /// 是否已暂停
  bool get isPaused => _status == TtsStatus.paused;

  // ==================== 初始化 ====================

  /// 初始化 TTS 引擎（对应原项目 TTSReadAloudService.initTts Line 51-61）
  Future<void> initTts() async {
    if (_isInitializing) return;

    _isInitializing = true;
    _ttsInitFinish = false;

    try {
      // 对应原项目：val engine = GSON.fromJsonObject<SelectItem<String>>(ReadAloud.ttsEngine).getOrNull()?.value
      // Flutter: 使用 _config.engine 或默认引擎
      await _flutterTts.setLanguage(_config.language);
      await _flutterTts.setSpeechRate(_config.speechRate);
      await _flutterTts.setPitch(_config.pitch);
      await _flutterTts.setVolume(_config.volume);

      if (_config.engine != null) {
        await _flutterTts.setEngine(_config.engine!);
      }

      _setupCallbacks();

      _ttsInitFinish = true;
      _isInitializing = false;
    } catch (e) {
      _isInitializing = false;
      _ttsInitFinish = false;
      AppLog().put('TTS初始化失败', error: e, toast: true);
    }
  }

  /// 设置回调（对应原项目 ttsUtteranceListener）
  void _setupCallbacks() {
    // 开始朗读（对应原项目 TTSUtteranceListener.onStart）
    _flutterTts.setStartHandler(() {
      _status = TtsStatus.speaking;
      _statusController.add(_status);

      // 对应原项目 onStart 中的页面翻页逻辑
      _onTtsStart();
    });

    // 完成朗读（对应原项目 TTSUtteranceListener.onDone）
    _flutterTts.setCompletionHandler(() {
      _onTtsDone();
    });

    // 错误处理（对应原项目 TTSUtteranceListener.onError）
    _flutterTts.setErrorHandler((msg) {
      AppLog().put('tts出错', error: msg, toast: true);
      _onTtsError();
    });

    // 取消朗读
    _flutterTts.setCancelHandler(() {
      _status = TtsStatus.idle;
      _statusController.add(_status);
    });

    // 暂停朗读
    _flutterTts.setPauseHandler(() {
      _status = TtsStatus.paused;
      _statusController.add(_status);
    });

    // 继续朗读
    _flutterTts.setContinueHandler(() {
      _status = TtsStatus.speaking;
      _statusController.add(_status);
    });

    // 进度回调（对应原项目 TTSUtteranceListener.onRangeStart Line 217-231）
    // flutter_tts 4.2.5 的 ProgressHandler 提供 start/end 参数，对齐原项目 onRangeStart
    _flutterTts.setProgressHandler((String utteranceId, int start, int end, String word) {
      _onTtsProgress(start, end);
    });
  }

  /// 更新配置
  Future<void> updateConfig(TtsConfig config) async {
    _config = config;

    await _flutterTts.setLanguage(config.language);
    await _flutterTts.setSpeechRate(config.speechRate);
    await _flutterTts.setPitch(config.pitch);
    await _flutterTts.setVolume(config.volume);

    if (config.engine != null) {
      await _flutterTts.setEngine(config.engine!);
    }
  }

  // ==================== TTS Utterance 回调（对应原项目 TTSUtteranceListener） ====================

  /// TTS 开始朗读回调（对应原项目 TTSUtteranceListener.onStart Line 196-209）
  void _onTtsStart() {
    AppLog().putDebug('TTS onStart nowSpeak:$nowSpeak pageIndex:$pageIndex');

    // 段落模式：一次 speak() 对应一个队列 chunk，用 chunk 下标驱动会话，
    // 不走分页模式的「页内偏移累加 + 自动翻页」。
    if (paragraphMode) {
      paragraphStarted(nowSpeak);
      return;
    }

    if (textChapter != null && nowSpeak < contentList.length) {
      // 对应原项目：如果当前段落匹配 notReadAloudRegex，跳到下一段
      if (contentList[nowSpeak].contains(AppPattern.notReadAloudRegex)) {
        _ttsNextParagraph();
      }

      // 对应原项目：检查是否需要翻页
      if (pageIndex + 1 < textChapter!.pageSize &&
          readAloudNumber + 1 > textChapter!.getReadLength(pageIndex + 1)) {
        pageIndex++;
        moveToNextPage();
      }

      upTtsProgress(readAloudNumber + 1);
    }
  }

  /// TTS 完成朗读回调（对应原项目 TTSUtteranceListener.onDone Line 212-214）
  void _onTtsDone() {
    AppLog().putDebug('TTS onDone nowSpeak:$nowSpeak');
    if (paragraphMode) {
      if (paragraphFinished(nowSpeak)) {
        unawaited(nextChapter(auto: true));
        return;
      }
    } else {
      _ttsNextParagraph();
    }

    // 完成当前段落后继续朗读下一段
    unawaited(_speakNextParagraph());
  }

  /// TTS 错误回调（对应原项目 TTSUtteranceListener.onError Line 233-238）
  void _onTtsError() {
    AppLog().put('TTS朗读出错 nowSpeak:$nowSpeak pageIndex:$pageIndex');

    if (paragraphMode) {
      // 上游段落模式 onError 直接暂停，不跳到下一段
      unawaited(pauseReadAloud());
      return;
    }
    // 对应原项目：出错后跳到下一段
    _ttsNextParagraph();
    unawaited(_speakNextParagraph());
  }

  /// TTS 进度回调（对应原项目 TTSUtteranceListener.onRangeStart Line 217-231）
  ///
  /// 精确位置跟踪，与页面翻页联动
  void _onTtsProgress(int start, int end) {
    if (paragraphMode) {
      // 对应上游 onRangeStart 的段落分支：把 chunk 内偏移换算成章内
      // canonical 坐标，只更新细粒度游标（高亮前移），不做翻页。
      final session = paragraphSession;
      final speech = session != null && nowSpeak < session.queue.length
          ? session.queue[nowSpeak]
          : null;
      if (speech != null) {
        upTtsProgress(
          speech.item.canonicalPositionAt(speech.textStart + start),
          chapterIndex: session!.chapterIndex,
        );
      }
      return;
    }
    if (textChapter == null) return;

    AppLog().putDebug(
        'TTS onRangeStart nowSpeak:$nowSpeak pageIndex:$pageIndex start:$start end:$end');

    // 对应原项目 onRangeStart 中的翻页逻辑
    if (pageIndex + 1 < textChapter!.pageSize &&
        readAloudNumber + start > textChapter!.getReadLength(pageIndex + 1)) {
      pageIndex++;
      moveToNextPage();
      upTtsProgress(readAloudNumber + start);
    }
  }

  /// TTS 段落导航（对应原项目 TTSUtteranceListener.nextParagraph Line 241-252）
  void _ttsNextParagraph() {
    // 跳过全标点段落（对应原项目 Line 243-251）
    do {
      readAloudNumber += contentList[nowSpeak].length + 1 - paragraphStartPos;
      paragraphStartPos = 0;
      nowSpeak++;
      if (nowSpeak >= contentList.length) {
        // 所有段落朗读完毕，跳转下一章（自动跳章，消耗章节定时）
        unawaited(nextChapter(auto: true));
        return;
      }
    } while (contentList[nowSpeak].contains(AppPattern.notReadAloudRegex));
  }

  // ==================== 核心播放逻辑（实现 BaseReadAloudController 抽象方法） ====================

  /// 播放（对应原项目 TTSReadAloudService.play Line 86-147）
  @override
  Future<void> play() async {
    if (!_ttsInitFinish) {
      // TTS 未初始化，先初始化
      await initTts();
      if (!_ttsInitFinish) return;
    }

    // 对应原项目 if (!requestFocus()) return
    if (!await requestFocus()) return;

    if (contentList.isEmpty) {
      AppLog().putDebug('朗读列表为空');
      return;
    }

    // 对应原项目 super.play()
    isRun = true;
    pause = false;
    needResumeOnAudioFocusGain = false;
    needResumeOnCallStateIdle = false;
    postEvent(EventBus.aloudState, 1); // Status.PLAY

    // 取消之前的朗读任务
    _speakCompleter?.complete();

    // 开始朗读
    await _speakAllParagraphs();
  }

  /// 朗读所有段落（对应原项目 TTSReadAloudService.play 的核心循环 Line 97-146）
  ///
  /// 队列模式：
  /// - 首段使用 QUEUE_FLUSH（对应原项目 TextToSpeech.QUEUE_FLUSH）
  /// - 后续段落使用 QUEUE_ADD（对应原项目 TextToSpeech.QUEUE_ADD）
  ///
  /// flutter_tts 不支持 Android TextToSpeech 的 QUEUE_ADD 模式，
  /// 因此采用逐段朗读方式：在 onDone 回调中朗读下一段。
  Future<void> _speakAllParagraphs() async {
    AppLog().putDebug('朗读列表大小 ${contentList.length}');
    AppLog().putDebug('朗读页数 ${textChapter?.pageSize}');

    // 检查是否有可朗读的内容
    bool hasContent = false;
    for (int i = nowSpeak; i < contentList.length; i++) {
      var text = contentList[i];
      if (paragraphStartPos > 0 && i == nowSpeak) {
        text = text.substring(paragraphStartPos);
      }
      if (!text.contains(AppPattern.notReadAloudRegex)) {
        hasContent = true;
        break;
      }
    }

    if (!hasContent) {
      // 对应原项目 Line 139-143：如果没有可朗读的内容，跳到下一章
      await playStop();
      await Future.delayed(const Duration(seconds: 1));
      await nextChapter(auto: true);
      return;
    }

    // flutter_tts 不支持 QUEUE_ADD，逐段朗读
    await _speakNextParagraph();
  }

  /// 朗读当前段落（对应原项目 TTSReadAloudService.play 中逐段入队的逻辑）
  ///
  /// flutter_tts 不支持 Android TextToSpeech 的 QUEUE_ADD 模式，
  /// 因此采用逐段朗读方式：在 onDone 回调中调用此方法朗读下一段。
  /// 对应原项目首段使用 QUEUE_FLUSH，后续段使用 QUEUE_ADD 的语义。
  Future<void> _speakNextParagraph() async {
    if (nowSpeak >= contentList.length) {
      // 所有段落朗读完毕，跳转下一章（自动跳章，消耗章节定时）
      await nextChapter(auto: true);
      return;
    }

    var text = contentList[nowSpeak];

    // 如果是当前段落且有起始位置，截取文本（对应原项目 Line 106-108）
    if (paragraphStartPos > 0) {
      text = text.substring(paragraphStartPos);
    }

    // 跳过不朗读的内容（对应原项目 Line 109-111）。
    // 段落队列在构建时已过滤图片/空白/静音 chunk，这里无需再走分页模式的
    // readAloudNumber 累加与翻页逻辑。
    if (!paragraphMode && text.contains(AppPattern.notReadAloudRegex)) {
      _ttsNextParagraph();
      await _speakNextParagraph();
      return;
    }

    // 对应原项目：speak(text, TextToSpeech.QUEUE_FLUSH/QUEUE_ADD, ...)
    final result = await _flutterTts.speak(text);
    if (result != 1) {
      // 对应原项目：tts出错 尝试重新初始化（Line 119-123）
      AppLog().put('tts出错 尝试重新初始化');
      await _reinitializeTts();
    }
  }

  /// 以指定内容直接开始朗读（RSS 朗读等外部入口使用）
  ///
  /// 原项目没有这个方法：书籍朗读由 BaseReadAloudService.newReadAloud 统一
  /// 初始化后 play()。本方法绕过了 newReadAloud，因此必须自己完成
  /// initChapterContext，否则 textChapter 为 null，进度事件永不上报。
  Future<void> playWithContent({
    required List<String> contentList,
    int startIndex = 0,
    int startPos = 0,
  }) async {
    initChapterContext(startPos: startPos);

    this.contentList = contentList;
    nowSpeak = startIndex;
    paragraphStartPos = startPos;

    await play();
  }

  /// 停止播放（对应原项目 TTSReadAloudService.playStop Line 149-152）
  @override
  Future<void> playStop() async {
    try {
      await _flutterTts.stop();
    } catch (_) {}
  }

  /// 暂停朗读（对应原项目 TTSReadAloudService.pauseReadAloud Line 173-179）
  @override
  Future<void> pauseReadAloud({bool abandonFocus = true}) async {
    // 对应原项目 super.pauseReadAloud(abandonFocus)
    pause = true;
    if (abandonFocus) {
      await this.abandonFocus();
    }
    postEvent(EventBus.aloudState, 3); // Status.PAUSE
    uploadProgress();

    try {
      await _flutterTts.stop();
    } catch (_) {}

    _status = TtsStatus.paused;
    _statusController.add(_status);
  }

  /// 恢复朗读（对应原项目 TTSReadAloudService.resumeReadAloud Line 184-187）
  @override
  Future<void> resumeReadAloud() async {
    // 对应原项目 super.resumeReadAloud()
    pause = false;
    needResumeOnAudioFocusGain = false;
    needResumeOnCallStateIdle = false;
    postEvent(EventBus.aloudState, 1); // Status.PLAY

    await play();
  }

  /// 更新语速（对应原项目 TTSReadAloudService.upSpeechRate Line 158-168）
  @override
  Future<void> upSpeechRate({bool reset = false}) async {
    // 对应原项目 if (AppConfig.ttsFlowSys)
    if (AppConfig.instance.ttsFlowSys) {
      if (reset) {
        await clearTts();
        await initTts();
      }
    } else {
      // 对应原项目 val speechRate = (AppConfig.ttsSpeechRate + 5) / 10f
      final speechRate = (AppConfig.instance.ttsSpeechRate + 5) / 10.0;
      await _flutterTts.setSpeechRate(speechRate);
    }
  }

  // ==================== TTS 错误自动重初始化 ====================

  /// 清除 TTS 引擎（对应原项目 TTSReadAloudService.clearTTS Line 64-71）
  Future<void> clearTts() async {
    try {
      await _flutterTts.stop();
    } catch (_) {}
    // flutter_tts 没有 shutdown 方法，只需停止即可
    _ttsInitFinish = false;
  }

  /// TTS 错误后自动重初始化（对应原项目 TTSReadAloudService.play Line 119-123）
  ///
  /// 原项目逻辑：
  /// ```kotlin
  /// if (result == TextToSpeech.ERROR) {
  ///     AppLog.put("tts出错 尝试重新初始化")
  ///     clearTTS()
  ///     initTts()
  ///     return@execute
  /// }
  /// ```
  Future<void> _reinitializeTts() async {
    AppLog().put('TTS出错，尝试重新初始化');
    await clearTts();
    await initTts();
    // initTts 成功后，onInit 回调会自动调用 play()
  }

  // ==================== 播放控制（兼容旧接口） ====================

  /// 暂停（兼容旧接口，避免与基类 pause 字段名冲突）
  Future<void> pauseTts() async {
    await pauseReadAloud();
  }

  /// 继续（兼容旧接口）
  Future<void> resumeTts() async {
    await resumeReadAloud();
  }

  /// 停止（兼容旧接口）
  Future<void> stopTts() async {
    await playStop();
    _status = TtsStatus.idle;
    _statusController.add(_status);
    nowSpeak = 0;
    paragraphStartPos = 0;
    readAloudNumber = 0;
  }

  /// 跳转到指定位置
  Future<void> seek(int index, {int position = 0}) async {
    if (index >= 0 && index < contentList.length) {
      nowSpeak = index;
      paragraphStartPos = position;

      await _flutterTts.stop();
      await _speakAllParagraphs();
    }
  }

  // ==================== 参数调整 ====================

  /// 调整语速（对应原项目 upSpeechRate）
  Future<void> setSpeechRate(double rate) async {
    _config = _config.copyWith(speechRate: rate);
    await _flutterTts.setSpeechRate(rate);
  }

  /// 调整音调
  Future<void> setPitch(double pitch) async {
    _config = _config.copyWith(pitch: pitch);
    await _flutterTts.setPitch(pitch);
  }

  /// 调整音量
  Future<void> setVolume(double volume) async {
    _config = _config.copyWith(volume: volume);
    await _flutterTts.setVolume(volume);
  }

  /// 获取可用语言列表
  Future<List<String>> getLanguages() async {
    final languages = await _flutterTts.getLanguages;
    return languages.cast<String>();
  }

  /// 获取可用引擎列表
  Future<List<String>> getEngines() async {
    final engines = await _flutterTts.getEngines;
    return engines.cast<String>();
  }

  // ==================== 定时关闭 ====================

  /// 设置定时关闭（对应原项目 BaseReadAloudService.setTimer + doDs）
  void setTimerDirect(int minute) {
    _timeMinute = minute;
    _doDs();
  }

  /// 执行定时逻辑（对应原项目 BaseReadAloudService.doDs Line 401-422）
  void _doDs() {
    postEvent(EventBus.readAloudDs, _timeMinute);

    _dsTimer?.cancel();
    _dsTimer = null;

    if (_timeMinute <= 0) return;

    _dsTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      if (_status != TtsStatus.paused) {
        if (_timeMinute > 0) {
          _timeMinute--;
        }

        if (_timeMinute == 0) {
          unawaited(stopTts());
          postEvent(EventBus.readAloudDs, _timeMinute);
          timer.cancel();
          _dsTimer = null;
          return;
        }
      }

      postEvent(EventBus.readAloudDs, _timeMinute);
    });
  }

  // ==================== 生命周期 ====================

  /// 初始化服务（对应原项目 TTSReadAloudService.onCreate Line 36-43）
  Future<void> initService() async {
    try {
      await initTts();
    } catch (e) {
      AppLog().put('TTS初始化失败\n$e', error: e, toast: true);
    }
  }

  /// 释放资源（对应原项目 TTSReadAloudService.onDestroy Line 45-48）
  Future<void> disposeService() async {
    await dispose();
    await clearTts();
    _dsTimer?.cancel();
    _dsTimer = null;
    await _progressController.close();
    await _statusController.close();
  }
}

/// 全局 TTS 服务实例
final ttsService = TtsReadAloudService();
