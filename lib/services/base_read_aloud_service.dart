/// 基础朗读控制器
///
/// 对应原项目: service/BaseReadAloudService.kt
///
/// 提供通用的朗读控制逻辑，包括：
/// - 核心朗读启动逻辑 newReadAloud
/// - 段落导航 prevP/nextP
/// - TTS 进度事件 upTtsProgress
/// - 朗读状态管理（播放/暂停/停止）
/// - 定时器管理
/// - 章节/段落导航
/// - 音频焦点管理（对应原项目 OnAudioFocusChangeListener）
/// - WakeLock 屏幕常亮（对应原项目 PowerManager.WakeLock）
/// - 来电暂停（对应原项目 ReadAloudPhoneStateListener）
/// - 耳机断开暂停（对应原项目 ACTION_AUDIO_BECOMING_NOISY）
///
/// 子类需要实现平台特定的功能（音频播放、TTS等）
library;

import 'dart:async';
import 'package:audio_session/audio_session.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/ui/book/read/page/entities/text_chapter.dart';

/// 朗读状态枚举（对应原项目 Status）
enum ReadAloudStatus {
  /// 停止
  stopped,

  /// 播放中
  playing,

  /// 暂停
  paused,
}

/// 基础朗读控制器抽象类
///
/// 对应原项目 BaseReadAloudService，提取了与 Android Service 无关的通用功能。
/// Android 特定的功能（前台通知、MediaSession等）需要通过 Platform Channel
/// 或具体服务实现。
abstract class BaseReadAloudController {
  // ==================== 核心状态属性（对应原项目 Line 118-133） ====================

  /// 服务是否运行
  bool isRun = false;

  /// 是否暂停
  bool pause = true;

  /// 定时剩余分钟数
  int timeMinute = 0;

  /// 待朗读的文本列表
  List<String> contentList = [];

  /// 当前朗读段落索引
  int nowSpeak = 0;

  /// 累计朗读字符数
  int readAloudNumber = 0;

  /// 当前 TextChapter
  TextChapter? textChapter;

  /// 当前页面索引
  int pageIndex = 0;

  /// 页面变化标志（对应原项目 pageChanged）
  bool pageChanged = false;

  /// 是否跳到上一章最后一段
  bool toLast = false;

  /// 当前段落起始位置
  int paragraphStartPos = 0;

  /// 是否按页朗读
  bool readAloudByPage = false;

  // ==================== 音频焦点相关（对应原项目 Line 123-125） ====================

  /// 音频焦点获得后是否需要恢复朗读（对应原项目 needResumeOnAudioFocusGain）
  bool needResumeOnAudioFocusGain = false;

  /// 来电结束后是否需要恢复朗读（对应原项目 needResumeOnCallStateIdle）
  bool needResumeOnCallStateIdle = false;

  // ==================== 音频会话管理 ====================

  /// 音频会话中断订阅
  StreamSubscription<AudioInterruptionEvent>? _audioInterruptionSubscription;

  /// 音频会话 becomingNoisy 订阅（对应原项目 ACTION_AUDIO_BECOMING_NOISY）
  StreamSubscription<void>? _becomingNoisySubscription;

  /// 音频会话是否已初始化
  bool _audioSessionInitialized = false;

  // ==================== 计算属性 ====================

  /// 当前朗读状态
  ReadAloudStatus get status {
    if (!isRun) return ReadAloudStatus.stopped;
    return pause ? ReadAloudStatus.paused : ReadAloudStatus.playing;
  }

  /// 是否正在播放
  bool get isPlaying => isRun && !pause;

  // ==================== 抽象方法（子类必须实现） ====================

  /// 停止播放（对应原项目 abstract fun playStop()）
  Future<void> playStop();

  /// 更新语速（对应原项目 abstract fun upSpeechRate()）
  ///
  /// [reset] 是否重置为默认值
  Future<void> upSpeechRate({bool reset = false});

  /// 播放（对应原项目 open fun play()）
  Future<void> play();

  /// 暂停朗读（对应原项目 open fun pauseReadAloud()）
  ///
  /// [abandonFocus] 是否放弃音频焦点
  Future<void> pauseReadAloud({bool abandonFocus = true});

  /// 恢复朗读（对应原项目 open fun resumeReadAloud()）
  Future<void> resumeReadAloud();

  // ==================== ReadBookNotifier 引用 ====================

  /// ReadBookNotifier 引用（由外部设置，用于章节导航和进度更新）
  ///
  /// 对应原项目中直接引用 ReadBook 静态对象
  dynamic readBookNotifier;

  // ==================== 音频焦点管理（对应原项目 OnAudioFocusChangeListener） ====================

  /// 初始化音频会话（对应原项目 BaseReadAloudService.onCreate 中的焦点请求）
  ///
  /// 使用 audio_session 包管理音频焦点，对应原项目：
  /// - AudioManager.OnAudioFocusChangeListener
  /// - AudioFocusRequestCompat
  /// - MediaHelp.requestFocus / abandonAudioFocusRequest
  Future<void> initAudioSession() async {
    if (_audioSessionInitialized) return;

    try {
      final session = await AudioSession.instance;

      // 配置音频会话（对应原项目 MediaHelp.buildAudioFocusRequestCompat）
      unawaited(session.configure(const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.duckOthers,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        avAudioSessionRouteSharingPolicy:
            AVAudioSessionRouteSharingPolicy.defaultPolicy,
        avAudioSessionSetActiveOptions:
            AVAudioSessionSetActiveOptions.notifyOthersOnDeactivation,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.speech,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
      )));

      // 监听音频中断事件（对应原项目 onAudioFocusChange Line 538-571）
      _audioInterruptionSubscription =
          session.interruptionEventStream.listen(_onAudioInterruption);

      // 监听 becomingNoisy 事件（对应原项目 ACTION_AUDIO_BECOMING_NOISY Line 136-142）
      _becomingNoisySubscription =
          session.becomingNoisyEventStream.listen(_onBecomingNoisy);

      _audioSessionInitialized = true;
    } catch (e) {
      AppLog().put('初始化音频会话失败\n$e', error: e);
    }
  }

  /// 请求音频焦点（对应原项目 BaseReadAloudService.requestFocus Line 428-438）
  ///
  /// 返回是否成功获取焦点
  Future<bool> requestFocus() async {
    // 对应原项目 if (AppConfig.ignoreAudioFocus) return true
    if (AppConfig.instance.ignoreAudioFocus) {
      return true;
    }

    try {
      final session = await AudioSession.instance;
      final activated = await session.setActive(true);

      if (!activated) {
        // 对应原项目：未获取到音频焦点，暂停朗读
        await pauseReadAloud(abandonFocus: false);
        AppLog().put('未获取到音频焦点');
      }
      return activated;
    } catch (e) {
      AppLog().put('请求音频焦点失败\n$e', error: e);
      return false;
    }
  }

  /// 放弃音频焦点（对应原项目 BaseReadAloudService.abandonFocus Line 443-445）
  Future<void> abandonFocus() async {
    try {
      final session = await AudioSession.instance;
      await session.setActive(false);
    } catch (e) {
      AppLog().put('放弃音频焦点失败\n$e', error: e);
    }
  }

  /// 音频中断事件处理（对应原项目 onAudioFocusChange Line 538-571）
  ///
  /// audio_session 包的中断事件映射：
  /// - event.begin=true, type=pause   → 对应 AUDIOFOCUS_LOSS_TRANSIENT（短暂丢失，可恢复）
  /// - event.begin=true, type=duck    → 对应 AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK（可压低）
  /// - event.begin=true, type=unknown → 对应 AUDIOFOCUS_LOSS（长期丢失）
  /// - event.begin=false              → 对应 AUDIOFOCUS_GAIN（获得焦点）
  void _onAudioInterruption(AudioInterruptionEvent event) {
    // 对应原项目 if (AppConfig.ignoreAudioFocus) return
    if (AppConfig.instance.ignoreAudioFocus) {
      AppLog().put('忽略音频焦点处理(TTS)');
      return;
    }

    if (event.begin) {
      // 中断开始
      switch (event.type) {
        case AudioInterruptionType.pause:
          // 对应原项目 AUDIOFOCUS_LOSS_TRANSIENT
          // 短暂丢失焦点，标记恢复标志后暂停
          AppLog().put('音频焦点暂时丢失并会很快再次获得,暂停朗读');
          if (!pause) {
            needResumeOnAudioFocusGain = true;
            unawaited(pauseReadAloud(abandonFocus: false));
          }
          break;
        case AudioInterruptionType.duck:
          // 对应原项目 AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK
          // 可压低，不做处理
          AppLog().putDebug('音频焦点被压低(duck)');
          break;
        case AudioInterruptionType.unknown:
          // 对应原项目 AUDIOFOCUS_LOSS
          // 长期丢失焦点，直接暂停
          AppLog().put('音频焦点丢失,暂停朗读');
          unawaited(pauseReadAloud());
          break;
      }
    } else {
      // 中断结束，对应原项目 AUDIOFOCUS_GAIN
      if (needResumeOnAudioFocusGain) {
        // 仅在 type 为 pause 时自动恢复（对应原项目可恢复的焦点获取）
        if (event.type == AudioInterruptionType.pause) {
          AppLog().put('音频焦点获得,继续朗读');
          unawaited(resumeReadAloud());
        } else {
          AppLog().put('音频焦点获得(不可自动恢复)');
        }
      } else {
        AppLog().put('音频焦点获得');
      }
    }
  }

  /// 释放音频会话资源
  Future<void> _disposeAudioSession() async {
    await _audioInterruptionSubscription?.cancel();
    _audioInterruptionSubscription = null;
    await _becomingNoisySubscription?.cancel();
    _becomingNoisySubscription = null;
    _audioSessionInitialized = false;

    // 放弃音频焦点（对应原项目 onDestroy 中的 abandonFocus）
    await abandonFocus();
  }

  // ==================== WakeLock 屏幕常亮（对应原项目 PowerManager.WakeLock） ====================

  /// 是否使用 WakeLock（对应原项目 useWakeLock Line 95）
  bool get _useWakeLock => AppConfig.instance.readAloudWakeLock;

  /// 获取 WakeLock（对应原项目 BaseReadAloudService.onCreate Line 96-101）
  ///
  /// 使用 wakelock_plus 包实现屏幕常亮
  /// 对应原项目 PowerManager.PARTIAL_WAKE_LOCK
  Future<void> _acquireWakeLock() async {
    if (!_useWakeLock) return;
    try {
      await WakelockPlus.enable();
      AppLog().putDebug('WakeLock: 屏幕常亮已启用');
    } catch (e) {
      AppLog().put('WakeLock启用失败\n$e', error: e);
    }
  }

  /// 释放 WakeLock（对应原项目 BaseReadAloudService.onDestroy Line 190-193）
  Future<void> _releaseWakeLock() async {
    if (!_useWakeLock) return;
    try {
      await WakelockPlus.disable();
      AppLog().putDebug('WakeLock: 屏幕常亮已关闭');
    } catch (e) {
      AppLog().put('WakeLock关闭失败\n$e', error: e);
    }
  }

  // ==================== 来电暂停（对应原项目 ReadAloudPhoneStateListener） ====================

  /// 初始化电话状态监听（对应原项目 initPhoneStateListener Line 697-707）
  ///
  /// Flutter 平台限制：
  /// - Android: 可通过 phone_state 等插件实现来电监听
  /// - iOS: 不允许应用监听电话状态
  /// - Windows: 不支持电话状态监听
  ///
  /// 对应原项目逻辑：
  /// - 来电响铃时暂停朗读，标记 needResumeOnCallStateIdle
  /// - 来电结束后根据 needResumeOnCallStateIdle 恢复朗读
  /// - 仅在 ignoreAudioFocus && pauseReadAloudWhilePhoneCalls 时启用
  void initPhoneStateListener() {
    // 平台差异：来电暂停功能受平台限制
    // - Android: 可通过 phone_state 插件实现精确来电监听（需 READ_PHONE_STATE 权限）
    // - iOS: 不允许应用监听电话状态（CallKit 仅限 VoIP 应用）
    // - Windows: 无来电概念，不需要监听
    //
    // 当前实现：通过音频焦点间接处理来电中断
    // Android 上来电会导致音频焦点丢失，_onAudioInterruption 会处理暂停
    // 来电结束后音频焦点恢复，会自动恢复朗读
    // onPhoneRinging()/onPhoneIdle() 供外部 Platform Channel 调用实现精确控制
    final needRegister = AppConfig.instance.ignoreAudioFocus &&
        AppConfig.instance.pauseReadAloudWhilePhoneCalls;
    if (needRegister) {
      AppLog().putDebug('来电暂停: 通过音频焦点间接处理（需集成 phone_state 插件实现精确监听）');
    }
  }

  /// 模拟来电响铃处理（供外部调用，如通过 Platform Channel 接收来电事件）
  ///
  /// 对应原项目 ReadAloudPhoneStateListener.onCallStateChanged CALL_STATE_RINGING
  void onPhoneRinging() {
    if (!pause) {
      AppLog().put('来电响铃,暂停朗读');
      needResumeOnCallStateIdle = true;
      unawaited(pauseReadAloud());
    } else {
      AppLog().put('来电响铃');
    }
  }

  /// 模拟来电结束处理（供外部调用，如通过 Platform Channel 接收来电事件）
  ///
  /// 对应原项目 ReadAloudPhoneStateListener.onCallStateChanged CALL_STATE_IDLE
  void onPhoneIdle() {
    if (needResumeOnCallStateIdle) {
      AppLog().put('来电结束,继续朗读');
      unawaited(resumeReadAloud());
    } else {
      AppLog().put('来电结束');
    }
  }

  // ==================== 耳机断开暂停（对应原项目 ACTION_AUDIO_BECOMING_NOISY） ====================

  /// 耳机断开事件处理（对应原项目 BroadcastReceiver Line 136-142）
  ///
  /// 原项目：
  /// ```kotlin
  /// if (AudioManager.ACTION_AUDIO_BECOMING_NOISY == intent.action) {
  ///     pauseReadAloud()
  /// }
  /// ```
  void _onBecomingNoisy(void _) {
    AppLog().put('耳机断开,暂停朗读');
    unawaited(pauseReadAloud());
  }

  // ==================== 核心朗读启动逻辑 ====================

  /// 启动朗读（对应原项目 BaseReadAloudService.newReadAloud Line 231-274）
  ///
  /// [playFlag] 是否立即播放
  /// [pageIndex] 起始页面索引
  /// [startPos] 段落内起始位置
  Future<void> newReadAloud({
    required bool playFlag,
    int pageIndex = 0,
    int startPos = 0,
  }) async {
    try {
      this.pageIndex = pageIndex;
      textChapter = _getCurTextChapter();
      // TODO(诊断-朗读高亮): 定位后移除
      if (textChapter == null) {
        AppLog().putDebug('[TTS诊断] newReadAloud: textChapter 为 null，提前返回');
        return;
      }
      if (!textChapter!.isCompleted) {
        AppLog().putDebug('[TTS诊断] newReadAloud: 章节未加载完成');
        return;
      }

      readAloudNumber = textChapter!.getReadLength(pageIndex) + startPos;
      readAloudByPage = _getReadAloudByPage();
      contentList = textChapter!
          .getNeedReadAloud(pageIndex: 0, pageSplit: readAloudByPage, startPos: 0)
          .split('\n')
          .where((it) => it.isNotEmpty)
          .toList();

      var pos = startPos;
      final page = textChapter!.getPage(pageIndex);
      if (page == null) return;

      if (pos > 0) {
        for (final paragraph in page.paragraphs) {
          final tmp = pos - paragraph.length - 1;
          if (tmp < 0) break;
          pos = tmp;
        }
      }

      nowSpeak =
          textChapter!.getParagraphNum(readAloudNumber + 1, readAloudByPage) -
              1;

      if (!readAloudByPage && startPos == 0 && !toLast) {
        pos = page.chapterPosition -
            textChapter!.paragraphs[nowSpeak].chapterPosition;
      }

      if (toLast) {
        toLast = false;
        readAloudNumber = textChapter!.getLastParagraphPosition();
        nowSpeak = contentList.length - 1;
        if (page.paragraphs.length == 1) {
          pos = page.chapterPosition -
              textChapter!.paragraphs[nowSpeak].chapterPosition;
        }
      }

      paragraphStartPos = pos;

      if (playFlag) {
        await play();
      } else {
        pageChanged = true;
      }
    } catch (e) {
      AppLog().put('启动朗读出错\n${e.toString()}', error: e, toast: true);
    }
  }

  // ==================== TTS 进度事件 ====================

  /// 发送 TTS 进度事件（对应原项目 BaseReadAloudService.upTtsProgress Line 327-329）
  ///
  /// [progress] 当前朗读字符位置
  void upTtsProgress(int progress) {
    // TODO(诊断-朗读高亮): 定位后移除
    AppLog().putDebug('[TTS诊断] 服务上报进度=$progress');
    postEvent(EventBus.ttsProgress, progress);
  }

  // ==================== 段落导航 ====================

  /// 上一段（对应原项目 BaseReadAloudService.prevP Line 331-355）
  Future<void> prevP() async {
    if (nowSpeak > 0) {
      await playStop();
      do {
        nowSpeak--;
        readAloudNumber -=
            contentList[nowSpeak].length + 1 + paragraphStartPos;
        paragraphStartPos = 0;
      } while (contentList[nowSpeak].contains(AppPattern.notReadAloudRegex));

      if (textChapter != null) {
        if (readAloudByPage) {
          final paragraphs = textChapter!.getParagraphs(true);
          if (!paragraphs[nowSpeak].isParagraphEnd) readAloudNumber++;
        }
        if (readAloudNumber < textChapter!.getReadLength(pageIndex)) {
          pageIndex--;
          moveToPrevPage();
        }
      }

      upTtsProgress(readAloudNumber + 1);
      await play();
    } else {
      toLast = true;
      unawaited(moveToPrevChapter(toLast: true));
    }
  }

  /// 下一段（对应原项目 BaseReadAloudService.nextP Line 357-380）
  Future<void> nextP() async {
    if (nowSpeak < contentList.length - 1) {
      await playStop();
      readAloudNumber +=
          contentList[nowSpeak].length + 1 - paragraphStartPos;
      paragraphStartPos = 0;
      nowSpeak++;

      if (textChapter != null) {
        if (readAloudByPage) {
          final paragraphs = textChapter!.getParagraphs(true);
          if (!paragraphs[nowSpeak].isParagraphEnd) readAloudNumber--;
        }
        if (pageIndex + 1 < textChapter!.pageSize &&
            readAloudNumber >= textChapter!.getReadLength(pageIndex + 1)) {
          pageIndex++;
          moveToNextPage();
        }
      }

      upTtsProgress(readAloudNumber + 1);
      await play();
    } else {
      await nextChapter();
    }
  }

  // ==================== 上一段/下一段（公开接口） ====================

  /// 上一段落（公开接口，对应原项目 IntentAction.prevParagraph）
  Future<void> prevParagraph() async {
    await prevP();
  }

  /// 下一段落（公开接口，对应原项目 IntentAction.nextParagraph）
  Future<void> nextParagraph() async {
    await nextP();
  }

  // ==================== 章节导航 ====================

  /// 上一章（对应原项目 BaseReadAloudService.prevChapter Line 682-686）
  Future<void> prevChapter() async {
    toLast = false;
    _resumeReadAloudInternal();
    unawaited(moveToPrevChapter(toLast: false));
  }

  /// 下一章（对应原项目 BaseReadAloudService.nextChapter Line 688-695）
  Future<void> nextChapter() async {
    upReadTime();
    AppLog().putDebug('${textChapter?.title} 朗读结束跳转下一章并朗读');
    _resumeReadAloudInternal();
    final success = await moveToNextChapter();
    if (!success) {
      await dispose();
    }
  }

  // ==================== 定时器管理 ====================

  Timer? _timer;

  /// 设置定时器（分钟）（对应原项目 BaseReadAloudService.setTimer Line 382-385）
  void setTimer(int minute) {
    timeMinute = minute;
    _doDs();
  }

  /// 增加定时器（对应原项目 BaseReadAloudService.addTimer Line 387-395）
  void addTimer() {
    if (timeMinute >= 180) {
      timeMinute = 0;
    } else {
      timeMinute += 10;
      if (timeMinute > 180) timeMinute = 180;
    }
    _doDs();
  }

  /// 定时器逻辑（对应原项目 BaseReadAloudService.doDs Line 400-422）
  void _doDs() {
    postEvent(EventBus.readAloudDs, timeMinute);
    _timer?.cancel();

    if (timeMinute > 0) {
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!pause) {
          if (timeMinute >= 0) {
            timeMinute--;
          }
          if (timeMinute == 0) {
            unawaited(pauseReadAloud());
            postEvent(EventBus.readAloudDs, timeMinute);
            _timer?.cancel();
            return;
          }
        }
        postEvent(EventBus.readAloudDs, timeMinute);
      });
    }
  }

  // ==================== 朗读状态管理 ====================

  /// 内部恢复朗读（对应原项目 resumeReadAloudInternal Line 316-323）
  void _resumeReadAloudInternal() {
    pause = false;
    needResumeOnAudioFocusGain = false;
    needResumeOnCallStateIdle = false;
    postEvent(EventBus.aloudState, 1); // Status.PLAY
  }

  // ==================== 生命周期管理 ====================

  /// 初始化（对应原项目 BaseReadAloudService.onCreate Line 145-169）
  Future<void> initialize() async {
    isRun = true;
    pause = false;
    needResumeOnAudioFocusGain = false;
    needResumeOnCallStateIdle = false;

    // 初始化音频会话（对应原项目 initBroadcastReceiver + requestFocus）
    await initAudioSession();

    // 获取 WakeLock（对应原项目 wakeLock.acquire() Line 279-281）
    await _acquireWakeLock();

    // 初始化来电监听（对应原项目 initPhoneStateListener）
    initPhoneStateListener();

    // 设置定时器（对应原项目 setTimer(AppConfig.ttsTimer) Line 154）
    setTimer(AppConfig.instance.ttsTimer);
    if (AppConfig.instance.ttsTimer > 0) {
      AppLog().putDebug('朗读定时 ${AppConfig.instance.ttsTimer} 分钟');
    }

    postEvent(EventBus.aloudState, 1); // Status.PLAY
    await _onInitialize();
  }

  /// 销毁（对应原项目 BaseReadAloudService.onDestroy Line 188-207）
  Future<void> dispose() async {
    _timer?.cancel();

    // 释放 WakeLock（对应原项目 wakeLock.release() Line 190-193）
    await _releaseWakeLock();

    isRun = false;
    pause = true;
    await playStop();

    // 释放音频会话资源（对应原项目 abandonFocus + unregisterReceiver）
    await _disposeAudioSession();

    postEvent(EventBus.aloudState, 2); // Status.STOP
    uploadProgress();
    await _onDispose();
  }

  /// 初始化回调（子类可重写）
  Future<void> _onInitialize() async {}

  /// 销毁回调（子类可重写）
  Future<void> _onDispose() async {}

  // ==================== ReadBook 代理方法 ====================

  /// 获取当前 TextChapter
  TextChapter? _getCurTextChapter() {
    // TODO(诊断-朗读高亮): 定位后移除
    if (readBookNotifier == null) {
      AppLog().putDebug('[TTS诊断] _getCurTextChapter: readBookNotifier 为 null');
      return null;
    }
    try {
      final chapter = readBookNotifier.state.curTextChapter as TextChapter?;
      AppLog().putDebug('[TTS诊断] _getCurTextChapter: curTextChapter=${chapter != null}');
      return chapter;
    } catch (e) {
      // readBookNotifier 是 dynamic，取错属性只会在运行时抛异常，
      // 原先被静默吞掉，表现为「取不到章节」而无任何提示。
      AppLog().putDebug('[TTS诊断] _getCurTextChapter 异常: $e');
      return null;
    }
  }

  /// 获取当前页码（对应原项目 ReadBook.durPageIndex）
  int _getCurPageIndex() {
    if (readBookNotifier == null) return 0;
    try {
      return readBookNotifier.state.durPageIndex as int? ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// 初始化本章朗读所需的章节上下文
  ///
  /// 两条启动路径都要调用：
  /// - HTTP TTS -> [newReadAloud]
  /// - 系统 TTS -> TtsReadAloudService.playWithContent
  ///
  /// 契约：`textChapter` 只在这里赋值，而 `_onTtsStart` 依赖它计算并上报
  /// 朗读进度；缺失时 upTtsProgress 永不调用，阅读页就收不到进度事件。
  /// 因这些字段是私有，子类跨 library 访问不到，故由基类统一提供本方法。
  void initChapterContext({int? pageIndex, int startPos = 0}) {
    this.pageIndex = pageIndex ?? _getCurPageIndex();
    textChapter = _getCurTextChapter();
    readAloudByPage = _getReadAloudByPage();
    readAloudNumber = (textChapter?.getReadLength(this.pageIndex) ?? 0) + startPos;
  }

  /// 获取是否按页朗读
  bool _getReadAloudByPage() {
    return AppConfig.instance.readAloudByPage;
  }

  /// 翻到上一页（对应原项目 ReadBook.moveToPrevPage）
  void moveToPrevPage() {
    if (readBookNotifier == null) return;
    try {
      readBookNotifier.moveToPrevPage();
    } catch (_) {}
  }

  /// 翻到下一页（对应原项目 ReadBook.moveToNextPage）
  void moveToNextPage() {
    if (readBookNotifier == null) return;
    try {
      // 标注由朗读触发：避免走「翻页后重新朗读」分支造成死循环
      readBookNotifier.moveToNextPage(byReadAloud: true);
    } catch (_) {}
  }

  /// 切换到上一章（对应原项目 ReadBook.moveToPrevChapter）
  Future<void> moveToPrevChapter({bool toLast = true}) async {
    if (readBookNotifier == null) return;
    try {
      await readBookNotifier.moveToPrevChapter(true, toLast: toLast);
    } catch (_) {}
  }

  /// 切换到下一章（对应原项目 ReadBook.moveToNextChapter）
  Future<bool> moveToNextChapter() async {
    if (readBookNotifier == null) return false;
    try {
      return await readBookNotifier.moveToNextChapter(true) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 更新阅读时间（对应原项目 ReadBook.upReadTime）
  void upReadTime() {
    if (readBookNotifier == null) return;
    try {
      readBookNotifier.upReadTime();
    } catch (_) {}
  }

  /// 上传阅读进度（对应原项目 ReadBook.uploadProgress）
  void uploadProgress() {
    if (readBookNotifier == null) return;
    try {
      readBookNotifier.uploadProgress();
    } catch (_) {}
  }

  // ==================== 工具方法 ====================

  /// 获取定时器显示文本
  String get timerDisplayText {
    if (timeMinute <= 0) {
      return '';
    }
    return AppI18n.tFormat('timer_m', [timeMinute]);
  }

  /// 获取状态显示文本
  String getStatusText() {
    switch (status) {
      case ReadAloudStatus.stopped:
        return AppI18n.t('read_aloud_stopped');
      case ReadAloudStatus.paused:
        return AppI18n.t('read_aloud_paused');
      case ReadAloudStatus.playing:
        return timeMinute > 0
            ? AppI18n.tFormat('read_aloud_playing_timer_arg', [timerDisplayText])
            : AppI18n.t('read_aloud_playing');
    }
  }
}
