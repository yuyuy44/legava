/// 朗读服务Model - 对应原 Android 项目的 ReadAloud.kt
///
/// 负责管理TTS朗读状态、朗读控制等功能
///
/// 核心功能：
/// 1. 根据 ttsEngine 自动选择 TTS/HTTP 朗读引擎
/// 2. play/pause/resume/stop 方法根据引擎类型分发到对应的 service
/// 3. httpTTS 引用管理
library;

import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/http_tts.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/constants/app_log.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/services/tts_read_aloud_service.dart';
import 'package:legava/services/http_read_aloud_service.dart';
import 'package:legava/services/base_read_aloud_service.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/view_models/read_book.dart';

part 'read_aloud.g.dart';

/// 朗读引擎类型（对应原项目 ReadAloud.aloudClass 的选择结果）
enum ReadAloudEngineType {
  /// 系统 TTS
  systemTts,

  /// HTTP TTS
  httpTts,
}

/// 朗读状态
class ReadAloudState {
  /// 是否正在朗读（播放中）
  final bool isSpeaking;

  /// 朗读服务是否在运行（**含暂停**，对应原项目 BaseReadAloudService.isRun）
  ///
  /// 原项目用 `isRun` + `pause` 两个量区分三态：未运行 / 已暂停 / 播放中。
  /// 只有 isSpeaking 无法区分「未运行」与「已暂停」—— 暂停后 isSpeaking
  /// 也为 false，会被当作未运行而重新初始化（ReadBook.readAloud），
  /// 于是暂停后再播放总是从首段开始；原项目此处走的是 ReadAloud.resume()。
  final bool isRun;

  /// 当前朗读的章节索引
  final int chapterIndex;

  /// 当前朗读的段落索引
  final int paragraphIndex;

  /// TTS引擎类型（null=系统TTS, 数字字符串=HTTP TTS ID）
  /// 对应原项目 ReadAloud.ttsEngine
  final String? ttsEngine;

  /// 当前使用的朗读引擎类型
  final ReadAloudEngineType engineType;

  /// 当前 HTTP TTS 配置（对应原项目 ReadAloud.httpTTS）
  final HttpTTS? httpTTS;

  /// 语速
  final double speechRate;

  /// 音调
  final double pitch;

  /// 音量
  final double volume;

  /// 错误信息
  final String? error;

  /// 朗读位置是否跟随显示页（对应原项目 SpeechFollowState.followReadAloudPosition）
  ///
  /// true：朗读进度会驱动显示页滚动（正常同步态）；
  /// false：用户手动翻页后脱离，朗读原位继续，显示页不再被朗读进度拖动，
  /// 直到开始新一轮朗读（restore）或用户主动回位。
  final bool followReadAloudPosition;

  /// 朗读游标所在章节索引（对应原项目 ReadAloud.readAloudChapterIndex）
  ///
  /// -1 表示尚无朗读进度事件。脱离跟随后与显示章节不同，
  /// 「回到朗读位置」用它定位。
  final int speechChapterIndex;

  /// 朗读游标在章内的字符偏移（对应原项目 ReadAloud.readAloudChapterStart）
  ///
  /// -1 表示未知。
  final int speechChapterStart;

  const ReadAloudState({
    this.isSpeaking = false,
    this.isRun = false,
    this.chapterIndex = 0,
    this.paragraphIndex = 0,
    this.ttsEngine,
    this.engineType = ReadAloudEngineType.systemTts,
    this.httpTTS,
    this.speechRate = 1.0,
    this.pitch = 1.0,
    this.volume = 1.0,
    this.error,
    this.followReadAloudPosition = true,
    this.speechChapterIndex = -1,
    this.speechChapterStart = -1,
  });

  ReadAloudState copyWith({
    bool? isSpeaking,
    bool? isRun,
    int? chapterIndex,
    int? paragraphIndex,
    String? ttsEngine,
    ReadAloudEngineType? engineType,
    HttpTTS? httpTTS,
    double? speechRate,
    double? pitch,
    double? volume,
    String? error,
    bool clearHttpTTS = false,
    bool? followReadAloudPosition,
    int? speechChapterIndex,
    int? speechChapterStart,
  }) {
    return ReadAloudState(
      isSpeaking: isSpeaking ?? this.isSpeaking,
      isRun: isRun ?? this.isRun,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      paragraphIndex: paragraphIndex ?? this.paragraphIndex,
      ttsEngine: ttsEngine ?? this.ttsEngine,
      engineType: engineType ?? this.engineType,
      httpTTS: clearHttpTTS ? null : (httpTTS ?? this.httpTTS),
      speechRate: speechRate ?? this.speechRate,
      pitch: pitch ?? this.pitch,
      volume: volume ?? this.volume,
      error: error,
      followReadAloudPosition:
          followReadAloudPosition ?? this.followReadAloudPosition,
      speechChapterIndex: speechChapterIndex ?? this.speechChapterIndex,
      speechChapterStart: speechChapterStart ?? this.speechChapterStart,
    );
  }
}

/// 朗读服务Notifier
///
/// 对应原项目 ReadAloud.kt
/// 根据当前 ttsEngine 配置自动选择 TTS/HTTP 朗读引擎
@Riverpod(keepAlive: true)
class ReadAloudNotifier extends _$ReadAloudNotifier {
  /// 事件订阅者（用于清理）
  /// 事件订阅取消句柄列表（对应原项目 BaseReadAloudService 的多个 observeEvent）
  final List<void Function()> _subscriptions = [];

  void Function()? _subscription;

  /// 全局单例实例（用于非 Riverpod 上下文访问，如 CrashHandler）
  ///
  /// 对齐 AudioPlayNotifier 的 instanceOrNull 模式
  ///
  /// **只读旁路**：由 [build] 写入，dispose 时清除，只做读取、不构造实例。
  /// **绝不要写成 `ReadAloudNotifier()`** —— Riverpod Notifier 手工 new 的实例
  /// 没有绑定 element，读写 `state` 会抛 StateError（详见评审文档阶段 4-D）。
  static ReadAloudNotifier? _instance;

  /// 获取全局实例（可空，对应原项目 ReadAloud 单例的安全访问）
  ///
  /// 供 CrashHandler 等外部模块在崩溃时安全停止朗读
  static ReadAloudNotifier? get instanceOrNull => _instance;

  @override
  ReadAloudState build() {
    _instance = this;
    // 原构造函数 body：事件回调内会写 state，延迟到下一个 microtask 再注册
    unawaited(Future.microtask(() {
      _registerEventListeners();
    }));
    // 原 dispose()：Notifier 无 dispose 可覆写，改为注册销毁回调
    ref.onDispose(() {
      _subscription?.call();
      _subscription = null;
      for (final cancel in _subscriptions) {
        cancel();
      }
      _subscriptions.clear();
      if (_instance == this) {
        _instance = null;
      }
    });
    return const ReadAloudState();
  }

  /// 注册事件监听器（对应原项目 BaseReadAloudService.observeLiveBus Line 171-177）
  void _registerEventListeners() {
    _subscriptions.add(observeEvent(EventBus.ttsProgress, (data) {
      // 记录朗读游标（章节 + 章内字符偏移），供「回到朗读位置」定位。
      // 脱离跟随后显示章与朗读章不同，必须按事件里带来的章节记录。
      if (data is Map) {
        final chapterIndex = data['chapterIndex'] as int?;
        final progress = data['progress'] as int?;
        if (chapterIndex != null || progress != null) {
          state = state.copyWith(
            speechChapterIndex: chapterIndex ?? state.speechChapterIndex,
            speechChapterStart: progress ?? state.speechChapterStart,
          );
        }
      }
    }));
    _subscription = observeEvent(EventBus.readAloudPlay, (data) {
      if (data is Map<String, dynamic>) {
        final play = data['play'] as bool? ?? true;
        final chapterIndex = data['chapterIndex'] as int? ?? 0;
        // 页码（原项目 ReadAloud.play 的 pageIndex），HTTP TTS 用它定位起始页；
        // 老版本事件可能不带该字段，回退到 0。
        final pageIndex = data['pageIndex'] as int? ?? 0;
        final paragraphIndex = data['paragraphIndex'] as int? ?? 0;
        // 段落内偏移：段落被分页切断时，避免朗读退回上一页的段落开头
        final startPos = data['startPos'] as int? ?? 0;
        // 是否回退到句首起读（对应原项目 ReadAloud.play 的 rewindToSentenceStart）。
        // 老版本事件可能不带该字段，回退到 false（页首起读），保持兼容。
        final rewindToSentenceStart =
            data['rewindToSentenceStart'] as bool? ?? false;
        final textContent = data['textContent'] as String?;
        // 段落朗读（上游 ReadAloud.playParagraph）：老版本事件不带这些字段，
        // 全部按 false/0/null 回退，保持页模式兼容。
        final paragraph = data['paragraph'] as bool? ?? false;
        final paragraphPosition = data['paragraphPosition'] as int? ?? 0;
        final paragraphItemId = data['paragraphItemId'] as String?;
        final preservePlaybackState =
            data['preservePlaybackState'] as bool? ?? false;

        if (play) {
          unawaited(start(
            chapterIndex: chapterIndex,
            pageIndex: pageIndex,
            paragraphIndex: paragraphIndex,
            startPos: startPos,
            rewindToSentenceStart: rewindToSentenceStart,
            textContent: textContent,
            paragraph: paragraph,
            paragraphPosition: paragraphPosition,
            paragraphItemId: paragraphItemId,
            preservePlaybackState: preservePlaybackState,
          ));
        } else {
          unawaited(pause());
        }
      }
    });
  }

  // ==================== 引擎选择（对应原项目 ReadAloud.getReadAloudClass） ====================

  /// 获取当前 ttsEngine 配置（对应原项目 ReadAloud.ttsEngine getter）
  ///
  /// 原项目：val ttsEngine get() = ReadBook.book?.getTtsEngine() ?: AppConfig.ttsEngine
  String? get _currentTtsEngine {
    final readBookState = ref.read(readBookProvider);
    // 对应原项目 Book.getTtsEngine()，优先使用书籍配置，否则使用全局配置
    return readBookState.book?.config.ttsEngine ?? AppConfig.instance.ttsEngine;
  }

  /// 获取朗读引擎类型和 HTTP TTS 配置
  ///
  /// 对应原项目 ReadAloud.getReadAloudClass() Line 27-39
  ///
  /// 原项目逻辑：
  /// 1. ttsEngine 为空 → 系统 TTS
  /// 2. ttsEngine 是纯数字 → 查询 httpTTSDao，存在则 HTTP TTS，否则系统 TTS
  /// 3. 其他情况 → 系统 TTS
  Future<({ReadAloudEngineType type, HttpTTS? httpTTS})>
      _getReadAloudEngine() async {
    final ttsEngine = _currentTtsEngine;

    // ttsEngine 为空，使用系统 TTS
    if (ttsEngine == null || ttsEngine.isEmpty) {
      return (type: ReadAloudEngineType.systemTts, httpTTS: null);
    }

    // ttsEngine 是纯数字，尝试查询 HTTP TTS
    if (_isNumeric(ttsEngine)) {
      final id = int.tryParse(ttsEngine);
      if (id != null) {
        final httpTTS = await appDb.httpTTSDao.get(id);
        if (httpTTS != null) {
          return (type: ReadAloudEngineType.httpTts, httpTTS: httpTTS);
        }
      }
    }

    // 默认使用系统 TTS
    return (type: ReadAloudEngineType.systemTts, httpTTS: null);
  }

  /// 判断字符串是否为纯数字（对应原项目 StringUtils.isNumeric）
  static bool _isNumeric(String? s) {
    if (s == null || s.isEmpty) return false;
    return int.tryParse(s) != null;
  }

  /// 获取当前朗读控制器实例
  ///
  /// 根据当前引擎类型返回对应的 BaseReadAloudController 子类实例
  BaseReadAloudController _getReadAloudController() {
    switch (state.engineType) {
      case ReadAloudEngineType.httpTts:
        return HttpReadAloudService();
      case ReadAloudEngineType.systemTts:
        return TtsReadAloudService();
    }
  }

  // ==================== 朗读控制（对应原项目 ReadAloud 的 play/pause/resume/stop） ====================

  /// 开始朗读（对应原项目 ReadAloud.play Line 46-65）
  ///
  /// 根据 ttsEngine 自动选择 TTS/HTTP 朗读引擎
  Future<void> start({
    int chapterIndex = 0,
    int pageIndex = 0,
    int paragraphIndex = 0,
    int startPos = 0,
    bool rewindToSentenceStart = false,
    String? textContent,
    // 段落朗读（对应上游 ReadAloud.playParagraph）：为 true 时改走段落队列
    bool paragraph = false,
    int paragraphPosition = 0,
    String? paragraphItemId,
    bool preservePlaybackState = false,
  }) async {
    try {
      // 新一轮朗读启动：恢复位置跟随（对应原项目 ReadAloud.play 里
      // `if (!BaseReadAloudService.isRun) restoreReadAloudFollow()`）。
      // 服务未运行时上次的 detach 状态不应带进新会话。
      if (!state.isRun) {
        restoreReadAloudFollow();
      }

      // 1. 根据配置选择朗读引擎（对应原项目 getReadAloudClass）
      final engine = await _getReadAloudEngine();

      // 2. 更新状态
      state = state.copyWith(
        isSpeaking: true,
        isRun: true, // 服务已启动（含后续的暂停态），对应原项目 isRun
        chapterIndex: chapterIndex,
        paragraphIndex: paragraphIndex,
        // 朗读游标初始章；章内位置等首个进度事件落地后补齐
        speechChapterIndex: chapterIndex,
        speechChapterStart: -1,
        engineType: engine.type,
        httpTTS: engine.httpTTS,
      );

      // 3. 获取对应的朗读控制器
      final controller = _getReadAloudController();

      // 4. 如果是 HTTP TTS，设置 HTTP TTS 配置
      if (engine.type == ReadAloudEngineType.httpTts && engine.httpTTS != null) {
        final httpService = controller as HttpReadAloudService;
        await httpService.setHttpTTS(engine.httpTTS!);
      }

      // 5. 如果是系统 TTS，更新配置
      if (engine.type == ReadAloudEngineType.systemTts) {
        final ttsService = controller as TtsReadAloudService;
        await ttsService.updateConfig(
          TtsConfig(
            speechRate: state.speechRate,
            pitch: state.pitch,
            volume: state.volume,
          ),
        );
      }

      // 6. 从 ReadBook 获取当前章节内容（如果未传入）
      final text =
          textContent ??
          await _getCurrentParagraphText(chapterIndex, paragraphIndex);

      if (text.isEmpty) {
        throw Exception('无法获取章节内容');
      }

      final paragraphs = text
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      if (paragraphs.isEmpty) {
        throw Exception('无法获取章节内容');
      }

      // controller 是每次 start 新建的实例（_getReadAloudController），
      // 必须在这里绑定 notifier；否则段落会话取不到书籍/章节信息，
      // 页模式的章节导航与进度事件也会静默失效。
      controller.readBookNotifier = ref.read(readBookProvider.notifier);
      controller.followReadAloudPosition = state.followReadAloudPosition;

      // 7. 开始朗读
      //
      // 对齐原项目 BaseReadAloudService.newReadAloud(play, pageIndex, startPos)：
      // 它是**两个引擎唯一的初始化入口**，负责设置 pageIndex / textChapter /
      // readAloudNumber / readAloudByPage / contentList，然后由各自 play() 发声
      // （TTSReadAloudService 只重写 play()，没有别的入口）。
      //
      // 此前系统 TTS 走 playWithContent 绕过了它，导致 textChapter 从未赋值、
      // 进度事件永不上报（朗读高亮与进度因此失效）。这里统一走 newReadAloud。
      // pageIndex 是**页码**（原项目 ReadBook.durPageIndex）。
      if (paragraph) {
        // 对应上游 PlayParagraph：坐标体系与分页模式不兼容，必须重建队列。
        await controller.newParagraphReadAloud(
          playFlag: true,
          position: paragraphPosition,
          itemId: paragraphItemId,
          preservePlaybackState: preservePlaybackState,
        );
      } else {
        controller.paragraphSession = null;
        await controller.newReadAloud(
          playFlag: true,
          pageIndex: pageIndex,
          startPos: startPos,
          rewindToSentenceStart: rewindToSentenceStart,
        );
      }

      postEvent(EventBus.aloudState, 1);
    } catch (e) {
      state = state.copyWith(
        isSpeaking: false,
        isRun: false, // 启动失败，服务未运行
        error: AppI18n.tFormat('start_aloud_failed', [e]),
      );
      AppLog().put('启动朗读服务出错\n$e', error: e);
    }
  }

  /// 获取当前章节文本（内部方法）
  ///
  /// 对应原项目 BaseReadAloudService.newReadAloud 中获取 textChapter 内容
  Future<String> _getCurrentParagraphText(
    int chapterIndex,
    int paragraphIndex,
  ) async {
    try {
      final readBookState = ref.read(readBookProvider);

      if (readBookState.chapterContent == null ||
          readBookState.chapterContent!.isEmpty) {
        return '';
      }

      return readBookState.chapterContent!;
    } catch (e) {
      return '';
    }
  }

  /// 停止朗读（对应原项目 ReadAloud.stop Line 96-102）
  Future<void> stop() async {
    if (!state.isRun) return;

    try {
      final controller = _getReadAloudController();
      await controller.dispose();

      // 停止：服务结束，对应原项目 isRun = false
      state = state.copyWith(isSpeaking: false, isRun: false);

      postEvent(EventBus.aloudState, 0); // Status.STOP（原项目 Status.STOP = 0）
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('stop_aloud_failed', [e]));
    }
  }

  /// 更新朗读引擎类（对应原项目 ReadAloud.upReadAloudClass Line 41-44）
  ///
  /// 功能：
  /// 1. 停止当前朗读服务
  /// 2. 根据配置重新选择朗读引擎（系统TTS 或 HTTP TTS）
  Future<void> upReadAloudClass() async {
    try {
      // 1. 停止当前朗读服务（对应原项目 stop(appCtx)）
      if (state.isSpeaking) {
        await stop();
      }

      // 2. 根据配置重新选择朗读引擎（对应原项目 aloudClass = getReadAloudClass()）
      final engine = await _getReadAloudEngine();

      // 3. 更新状态中的引擎类型
      state = state.copyWith(
        engineType: engine.type,
        httpTTS: engine.httpTTS,
        isSpeaking: false,
      );
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('update_read_aloud_engine_failed', [e]));
    }
  }

  /// 暂停朗读（对应原项目 ReadAloud.pause Line 80-86）
  Future<void> pause() async {
    if (!state.isSpeaking) return;

    try {
      final controller = _getReadAloudController();
      await controller.pauseReadAloud();

      // 暂停：服务**仍在运行**，isRun 保持 true（原项目 isRun 不随暂停变），
      // 只把发声停掉。这样恢复时才能走 resume 而非重新初始化。
      state = state.copyWith(isSpeaking: false);

      postEvent(EventBus.aloudState, 3); // Status.PAUSE
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('pause_aloud_failed', [e]));
    }
  }

  /// 恢复朗读（对应原项目 ReadAloud.resume Line 88-94）
  Future<void> resume() async {
    if (state.isSpeaking || !state.isRun) return;

    try {
      final controller = _getReadAloudController();

      // 必须先置 isSpeaking，再 resumeReadAloud()。
      //
      // resumeReadAloud() 内部会 play() -> _onTtsStart -> upTtsProgress，
      // 而阅读页的 _handleTtsProgress 开头就是 `if (!aloud.isSpeaking) return`。
      // 若等 resumeReadAloud 完成后才置位，本段落的进度事件会被丢弃，
      // 表现为「恢复后当前段落不高亮，到下一段落才高亮」。
      //
      // 对齐原项目：TTSReadAloudService.resumeReadAloud() 先 super（置 pause=false）
      // 再 play()，进度处理器判断的 isPlay() = isRun && !pause 此时已为真。
      state = state.copyWith(isSpeaking: true);

      await controller.resumeReadAloud();

      postEvent(EventBus.aloudState, 1); // Status.PLAY
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('resume_read_aloud_failed', [e]),
      );
    }
  }

  /// 切换朗读状态
  Future<void> toggle() async {
    if (state.isSpeaking) {
      await pause();
    } else {
      await resume();
    }
  }

  /// 下一段落（对应原项目 ReadAloud.nextParagraph Line 112-118）
  Future<void> nextParagraph() async {
    if (!state.isSpeaking) return;

    try {
      final controller = _getReadAloudController();
      await controller.nextParagraph();

      state = state.copyWith(paragraphIndex: state.paragraphIndex + 1);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('next_paragraph_failed', [e]));
    }
  }

  /// 上一段落（对应原项目 ReadAloud.prevParagraph Line 104-110）
  Future<void> prevParagraph() async {
    if (!state.isSpeaking) return;

    if (state.paragraphIndex <= 0) return;

    try {
      final controller = _getReadAloudController();
      await controller.prevParagraph();

      state = state.copyWith(paragraphIndex: state.paragraphIndex - 1);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('prev_paragraph_failed', [e]));
    }
  }

  /// 更新语速并刷新播放（对应原项目 ReadAloud.upTtsSpeechRate）
  Future<void> upTtsSpeechRate() async {
    final rate = (AppConfig.instance.speechRatePlay + 5) / 10.0;
    await adjustSpeechRate(rate);
    if (state.isSpeaking) {
      await pause();
      await resume();
    }
  }

  /// 调整语速（对应原项目 ReadAloud.upTtsSpeechRate Line 120-126）
  Future<void> adjustSpeechRate(double rate) async {
    if (rate < 0.5 || rate > 3.0) {
      state = state.copyWith(error: AppI18n.t('speech_rate_range'));
      return;
    }

    state = state.copyWith(speechRate: rate);

    try {
      final controller = _getReadAloudController();
      await controller.upSpeechRate();
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('adjust_speech_rate_failed', [e]));
    }
  }

  /// 调整音调
  void adjustPitch(double pitch) {
    if (pitch < 0.5 || pitch > 2.0) {
      state = state.copyWith(error: AppI18n.t('pitch_range'));
      return;
    }

    state = state.copyWith(pitch: pitch);

    try {
      if (state.engineType == ReadAloudEngineType.systemTts) {
        final ttsService = TtsReadAloudService();
        unawaited(ttsService.setPitch(pitch));
      }
      // HTTP TTS 不支持音调调整
    } catch (e) {
      state = state.copyWith(
        error: AppI18n.tFormat('adjust_pitch_failed', [e]),
      );
    }
  }

  /// 设置TTS引擎
  void setTtsEngine(String? engine) {
    state = state.copyWith(ttsEngine: engine);
    unawaited(upReadAloudClass());
  }

  /// 设置定时关闭（对应原项目 ReadAloud.setTimer Line 128-135）
  void setTimer(int minute) {
    if (!state.isSpeaking) return;

    try {
      final controller = _getReadAloudController();
      controller.setTimer(minute);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('set_auto_stop_failed', [e]));
    }
  }

  /// 设置按章节定时（对应原项目 ReadAloud.setChapterStop Line 193-199）
  ///
  /// [count] 为剩余章节数，0 表示关闭章节定时。与分钟定时互斥。
  void setChapterStop(int count) {
    if (!state.isSpeaking) return;

    try {
      final controller = _getReadAloudController();
      controller.setChapterStop(count);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('set_auto_stop_failed', [e]));
    }
  }

  /// 脱离朗读位置跟随（对应原项目 ReadAloud.detachReadAloudFollow）
  ///
  /// 手动翻页且未开启「手动翻页跟随朗读」时调用：朗读原位继续，
  /// 之后 ttsProgress 不再驱动显示页。
  void detachReadAloudFollow() {
    if (!state.followReadAloudPosition) return;
    state = state.copyWith(followReadAloudPosition: false);
    // 段落会话据此决定是否把朗读进度写回阅读位置（上游 followReadAloudPosition）
    _getReadAloudController().followReadAloudPosition = false;
    postEvent(EventBus.readAloudFollow, false);
  }

  /// 恢复朗读位置跟随（对应原项目 ReadAloud.restoreReadAloudFollow）
  ///
  /// 新一轮朗读启动时调用（原项目在 ReadAloud.play 里
  /// `if (!BaseReadAloudService.isRun) restoreReadAloudFollow()`）。
  void restoreReadAloudFollow() {
    if (state.followReadAloudPosition) return;
    state = state.copyWith(followReadAloudPosition: true);
    _getReadAloudController().followReadAloudPosition = true;
    postEvent(EventBus.readAloudFollow, true);
  }

  /// 清除朗读状态
  void clear() {
    state = const ReadAloudState();
  }}
