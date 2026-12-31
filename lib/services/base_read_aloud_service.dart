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

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read_book.dart'; // ReadBookNotifier
import 'package:legava/services/paragraph_read_aloud.dart';
import 'package:legava/services/paragraph_speech_queue.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_aloud_highlight.dart';
import 'package:legava/ui/book/read/paragraph/paragraph_item.dart';

/// 朗读状态枚举（对应原项目 Status）
enum ReadAloudStatus {
  /// 停止
  stopped,

  /// 播放中
  playing,

  /// 暂停
  paused,
}

/// 按章节定时的最大章节数（对应原项目 MAX_CHAPTER_STOP_COUNT）
const int maxChapterStopCount = 99;

/// 分钟内定时上限（对应原项目 SleepTimerDialog.MAX_MINUTES）
const int maxSleepTimerMinutes = 180;

/// 句末标点（对应上游 BreakIterator 的句子边界口径）
///
/// 中文句末标点 + 英文问叹号 + 省略号。不含英文句点：原项目 ContentHelp
/// 注释说明「有些网站常把「，」写成「.」」，英文句点按句中标点处理，
/// 这里保持一致，避免把 "3.14" 之类的写法判成句边界。
const String _kSentenceEndMarks = '。！？!?…~';

/// 句末标点后的收尾字符：右引号 / 右括号 / 空白
const String _kSentenceEndTails = '”’"』》）)]} \t\r\n\u3000';

/// 是否应把朗读位置回退到所在句子的句首
///
/// 对应原项目 `shouldRewindReadAloudToSentenceStart`：
/// 仅当配置了句首起读、且不是「跳到上一章最后一段」时才回退。
bool shouldRewindReadAloudToSentenceStart(
  bool rewindToSentenceStart,
  bool toLast,
) => rewindToSentenceStart && !toLast;

/// 查找 [text] 中 [visibleOffset] 所在句子的起始偏移
///
/// 对应原项目 `findReadAloudSentenceStart`（上游用 `java.text.BreakIterator`
/// 的 `preceding(searchOffset)` 取前一个句子边界）。Dart 标准库没有
/// BreakIterator，这里用等价的口径实现：从 visibleOffset 向前找最后一个
/// 句末标点，返回其后（含收尾引号/括号/空白）的位置；找不到返回 0。
int findReadAloudSentenceStart(String text, int visibleOffset) {
  if (text.isEmpty) return 0;
  final limit = visibleOffset.clamp(0, text.length);
  var i = limit - 1;
  while (i >= 0) {
    if (_isSentenceEndAt(text, i)) {
      var j = i + 1;
      while (j < text.length && _kSentenceEndTails.contains(text[j])) {
        j++;
      }
      return j;
    }
    i--;
  }
  return 0;
}

/// 判断 [i] 处是否为句末标点（对齐 BreakIterator 的常见判定）
///
/// 除中文句末标点外，还需识别 ASCII/全角句点，但要排除：
/// - 小数与版本号：`3.14`、`1.2.3`（两侧均为数字）
/// - 句点后紧跟字母：`U.S.`、`3.14pm`
/// - 常见英文缩写：`Mr.`、`Dr.`、`etc.`（ICU 的缩写词典口径）
bool _isSentenceEndAt(String text, int i) {
  final ch = text[i];
  if (_kSentenceEndMarks.contains(ch)) return true;
  if (ch != '.' && ch != '．') return false;
  final prev = i > 0 ? text[i - 1] : '';
  final next = i + 1 < text.length ? text[i + 1] : '';
  if (_isDigit(prev) && _isDigit(next)) return false;
  if (next.isNotEmpty && _isLetter(next)) return false;
  if (_isCommonAbbreviation(text, i)) return false;
  return true;
}

/// 句点前的单词是否为常见缩写（ICU 处理 `Mr.` 之类的方式）
bool _isCommonAbbreviation(String text, int dotIndex) {
  var start = dotIndex - 1;
  while (start >= 0 && _isLetter(text[start])) {
    start--;
  }
  if (start == dotIndex - 1) return false;
  final word = text.substring(start + 1, dotIndex).toLowerCase();
  return _kAbbreviations.contains(word);
}

/// 常见英文缩写（小写）
const Set<String> _kAbbreviations = {
  'mr',
  'mrs',
  'ms',
  'dr',
  'prof',
  'sr',
  'jr',
  'st',
  'vs',
  'etc',
  'inc',
  'ltd',
  'co',
  'no',
  'fig',
  'al',
};

bool _isDigit(String ch) =>
    ch.isNotEmpty && ch.codeUnitAt(0) >= 0x30 && ch.codeUnitAt(0) <= 0x39;

bool _isLetter(String ch) {
  if (ch.isEmpty) return false;
  final code = ch.codeUnitAt(0);
  return (code >= 0x41 && code <= 0x5A) || (code >= 0x61 && code <= 0x7A);
}

/// 章节定时的一次 decrement 结果（对应原项目 ChapterStopResult）
class ChapterStopResult {
  final int remaining;
  final bool shouldStop;

  const ChapterStopResult(this.remaining, this.shouldStop);
}

/// 按章节定时器（对应原项目 ChapterStopTimer）
///
/// 未启用（remaining <= 0）时 decrement 返回 null；否则每完成一章减一，
/// 减到 0 时 shouldStop = true（朗读服务随即停止）。
class ChapterStopTimer {
  int remaining;
  ChapterStopTimer([int initialCount = 0])
    : remaining = normalize(initialCount);

  /// 归一化章节数（对应原项目 normalizeChapterStopCount）
  static int normalize(int count) => count.clamp(0, maxChapterStopCount);

  /// 重设剩余章节数，返回归一化后的值
  int set(int count) {
    remaining = normalize(count);
    return remaining;
  }

  /// 清零（设置分钟定时时调用，两者互斥）
  void clear() => remaining = 0;

  /// 章读完一次；未启用返回 null
  ChapterStopResult? onChapterCompleted() {
    if (remaining <= 0) return null;
    remaining--;
    return ChapterStopResult(remaining, remaining == 0);
  }
}

/// 睡眠定时步进结果（对应原项目 SleepTimerIncrement）
class SleepTimerIncrement {
  final int minute;
  final int chapter;
  const SleepTimerIncrement({this.minute = 0, this.chapter = 0});
}

/// 「+10 分钟」按钮的步进逻辑（对应原项目 nextSleepTimerIncrement）
///
/// 规则（与上游一致）：
/// - 已启用章节定时 → 只继续加章节（分钟与章节互斥，不能叠加）；
/// - 分钟为 0 且用户上次选的是按章节 → 从 1 章开始；
/// - 分钟到上限 180 → 归零（关闭定时）；
/// - 否则 +10 分钟（上限 180）。
SleepTimerIncrement nextSleepTimerIncrement(
  int timeMinute,
  int chapterToStop,
  bool preferChapter,
) {
  final minute = timeMinute.clamp(0, maxSleepTimerMinutes);
  final chapter = ChapterStopTimer.normalize(chapterToStop);
  if (chapter > 0) {
    return SleepTimerIncrement(
      chapter: (chapter + 1).clamp(0, maxChapterStopCount),
    );
  }
  if (minute == 0 && preferChapter) {
    return const SleepTimerIncrement(chapter: 1);
  }
  if (minute == maxSleepTimerMinutes) {
    return const SleepTimerIncrement();
  }
  return SleepTimerIncrement(
    minute: (minute + 10).clamp(0, maxSleepTimerMinutes),
  );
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

  /// 按章节定时的剩余章节数（对应原项目 BaseReadAloudService.chapterToStop）
  ///
  /// 0 表示未启用章节定时。与 [timeMinute] 互斥：设置章节定时会清空分钟定时，
  /// 反之亦然（对应原项目 setTimer / setChapterStop 的相互清除）。
  int chapterToStop = 0;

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

  /// 朗读游标所在章节索引（对应原项目 BaseReadAloudService.readAloudChapterIndex）
  ///
  /// 与显示章节分离：用户手动翻章后显示章改变，朗读仍在自己那章继续，
  /// 「回到朗读位置」靠它定位。由 [newReadAloud] 在每章起读时刷新。
  int speechChapterIndex = -1;

  // ==================== 段落朗读（对应上游 paragraphMode 一组状态） ====================

  /// 当前段落朗读会话；为 null 表示分页朗读
  ///
  /// 页模式链路完全不读这个字段，保证两套坐标体系互不干扰。
  ParagraphReadAloudSession? paragraphSession;

  bool get paragraphMode => paragraphSession != null;

  /// 系统 TTS 单次输入上限
  ///
  /// 上游取 `TextToSpeech.getMaxSpeechInputLength()`（Android 平台值，常见 4000）；
  /// 本端 flutter_tts 未暴露该查询，按平台默认上限切块，避免长段被截断。
  static const int paragraphSpeechLimit = 4000;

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
  /// 对应原项目中直接引用 ReadBook 静态对象。
  ///
  /// 此前是 `dynamic` 且各调用点用 `catch (_) {}` 兜底 —— 属性名写错会被
  /// 静默吞掉，表现为「朗读高亮与进度整条失效」却无任何报错。改为强类型后
  /// 由编译期保证正确，这些 try/catch 也可以去掉。
  ReadBookNotifier? readBookNotifier;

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
      unawaited(
        session.configure(
          const AudioSessionConfiguration(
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
          ),
        ),
      );

      // 监听音频中断事件（对应原项目 onAudioFocusChange Line 538-571）
      _audioInterruptionSubscription = session.interruptionEventStream.listen(
        _onAudioInterruption,
      );

      // 监听 becomingNoisy 事件（对应原项目 ACTION_AUDIO_BECOMING_NOISY Line 136-142）
      _becomingNoisySubscription = session.becomingNoisyEventStream.listen(
        _onBecomingNoisy,
      );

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
    final needRegister =
        AppConfig.instance.ignoreAudioFocus &&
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
  /// [rewindToSentenceStart] 是否把起始位置回退到所在句的句首
  ///   （对应原项目 rewindToSentenceStart，由 AppConfig.readAloudStartAtSentence
  ///   决定；开启后从当前阅读进度所在句的句首开始朗读，而不是段首/页首）
  Future<void> newReadAloud({
    required bool playFlag,
    int pageIndex = 0,
    int startPos = 0,
    bool rewindToSentenceStart = false,
  }) async {
    try {
      this.pageIndex = pageIndex;
      textChapter = _getCurTextChapter();
      if (textChapter == null) return;
      if (!textChapter!.isCompleted) return;

      readAloudNumber = textChapter!.getReadLength(pageIndex) + startPos;
      readAloudByPage = _getReadAloudByPage();
      // 记录朗读游标所在章节（对应原项目 updateReadAloudChapterIndex）
      speechChapterIndex = textChapter!.position;
      contentList = textChapter!
          .getNeedReadAloud(pageSplit: readAloudByPage)
          .split('\n')
          .where((it) => it.isNotEmpty)
          .toList();

      // 句首起读：把 readAloudNumber 回退到所在句子的句首。
      // 对应原项目 Line 374-381：定位当前字符所在段落，再在段内向前找句边界。
      // 必须在 nowSpeak / paragraphStartPos 计算**之前**做，否则它们仍按
      // 回退前的位置计算，朗读内容与高亮位置会错位。
      if (shouldRewindReadAloudToSentenceStart(rewindToSentenceStart, toLast)) {
        final paragraphs = textChapter!.paragraphs;
        final pi = textChapter!.getParagraphNum(readAloudNumber + 1, false) - 1;
        if (pi >= 0 && pi < paragraphs.length) {
          final paragraph = paragraphs[pi];
          final sentenceStart = findReadAloudSentenceStart(
            paragraph.text,
            readAloudNumber - paragraph.chapterPosition,
          );
          readAloudNumber = paragraph.chapterPosition + sentenceStart;
        }
      }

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
        pos =
            page.chapterPosition -
            textChapter!.paragraphs[nowSpeak].chapterPosition;
      }

      if (toLast) {
        toLast = false;
        readAloudNumber = textChapter!.getLastParagraphPosition();
        nowSpeak = contentList.length - 1;
        if (page.paragraphs.length == 1) {
          pos =
              page.chapterPosition -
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
  /// [chapterIndex] 该位置所属章节（朗读游标所在章；脱离跟随后与显示章不同）
  void upTtsProgress(int progress, {int chapterIndex = -1}) {
    // 段落模式的细粒度游标用于高亮：上游 upTtsProgress 同步刷新
    // readAloudChapterStart，UI 据此把「剩余未读部分」着色。
    if (paragraphMode) paragraphSession!.readAloudChapterStart = progress;
    postEvent(EventBus.ttsProgress, {
      'progress': progress,
      'chapterIndex': chapterIndex >= 0 ? chapterIndex : speechChapterIndex,
    });
  }

  // ==================== 段落朗读（对应上游 newParagraphReadAloud / prepareParagraphChapter） ====================

  /// 按段落队列开始/重建朗读
  ///
  /// [position] 章内 canonical 坐标；[itemId] 非空时优先于坐标定位；
  /// [preservePlaybackState] 为 true 时自动刷新不得把暂停态变成播放。
  Future<void> newParagraphReadAloud({
    required bool playFlag,
    required int position,
    String? itemId,
    bool preservePlaybackState = false,
  }) async {
    final chapter = _getCurTextChapter();
    if (chapter == null || !chapter.isCompleted) return;
    final notifier = readBookNotifier;
    final book = notifier?.book;
    final currentChapter = notifier?.currentChapter;
    if (book == null || currentChapter == null) return;

    final displayItems = buildParagraphItems(chapter);
    final queue = ParagraphSpeechQueue.build(
      displayItems,
      paragraphSpeechLimit,
      mode: readAloudByPage
          ? SystemSpeechPunctuation.auto
          : SystemSpeechPunctuation.fromString(
              AppConfig.instance.systemSpeechPunctuation,
            ),
    );
    final session = ParagraphReadAloudSession(
      bookUrl: book.bookUrl,
      chapterUrl: currentChapter.url,
      chapterIndex: chapter.position,
      displayItems: displayItems,
      queue: queue,
    );
    paragraphSession = session;
    contentList = session.contentList;
    nowSpeak = session.startIndexFor(position, itemId);
    paragraphStartPos = 0;
    readAloudByPage = false;
    pageChanged = false;
    speechChapterIndex = chapter.position;
    readAloudNumber = nowSpeak < queue.length
        ? queue[nowSpeak].chapterPosition
        : position;
    session.readAloudChapterStart = readAloudNumber;

    final shouldPlay = shouldPlayParagraphCommand(
      playFlag,
      preservePlaybackState,
      pause,
    );
    if (shouldPlay) {
      pause = false;
      if (nowSpeak >= contentList.length) {
        await nextChapter(auto: true);
      } else {
        await play();
      }
    } else {
      pageChanged = true;
      await pauseReadAloud();
    }
  }

  /// 某个 chunk 开始朗读（由 TTS/HTTP 服务的 onStart 回调调用）
  void paragraphStarted(int index) {
    final session = paragraphSession;
    if (session == null) return;
    nowSpeak = index;
    final speech = index < session.queue.length ? session.queue[index] : null;
    if (speech != null) {
      readAloudNumber = speech.chapterPosition;
    }
    final event = session.started(index);
    upTtsProgress(readAloudNumber, chapterIndex: session.chapterIndex);
    if (event == null) return;

    // 对应上游 paragraphStarted：跟随时把阅读进度/锚点推进到当前显示项，
    // 并广播一次（同一显示项的后续 chunk 已被去重）。
    final notifier = readBookNotifier;
    final anchor = ParagraphAnchor(
      chapterUrl: session.chapterUrl,
      itemId: event.itemId,
      chapterPosition: event.chapterPosition,
    );
    if (notifier != null && followReadAloudPosition) {
      notifier.updateDurChapterPos(event.chapterPosition);
      final book = notifier.book;
      if (book != null) {
        book.config.paragraphAnchor = anchor;
        unawaited(notifier.saveProgress());
      }
    }
    postEvent(EventBus.paragraphTtsStart, event.toMap());
  }

  /// 某个 chunk 朗读完成，返回是否已读完本章
  bool paragraphFinished(int index) {
    final session = paragraphSession;
    if (session == null) return true;
    nowSpeak = index + 1;
    return session.finished(index);
  }

  /// 段落模式的上一段/下一段
  Future<void> seekParagraphItem(bool next) async {
    final session = paragraphSession;
    if (session == null) {
      await (next ? nextP() : prevP());
      return;
    }
    final index = session.adjacentItemStart(nowSpeak, next);
    if (index == null) {
      await (next ? nextChapter(auto: true) : moveToPrevChapter());
      return;
    }
    await playStop();
    nowSpeak = index;
    paragraphStartPos = 0;
    readAloudNumber = session.queue[index].chapterPosition;
    session.readAloudChapterStart = readAloudNumber;
    await play();
  }

  /// 当前应显示的高亮（UI 通过事件/状态读取）
  ParagraphAloudHighlight? currentParagraphHighlight() =>
      paragraphSession?.highlight(nowSpeak, isPlaying);

  /// 朗读位置是否跟随显示（对应上游 ReadAloud.followReadAloudPosition）
  ///
  /// 由 [ReadAloudNotifier] 的 detach/restore 同步写入，避免 service 层反向
  /// 依赖 view_models 造成循环 import。
  bool followReadAloudPosition = true;

  // ==================== 段落导航 ====================

  /// 上一段（对应原项目 BaseReadAloudService.prevP Line 331-355）
  Future<void> prevP() async {
    if (nowSpeak > 0) {
      await playStop();
      do {
        nowSpeak--;
        readAloudNumber -= contentList[nowSpeak].length + 1 + paragraphStartPos;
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
      unawaited(moveToPrevChapter());
    }
  }

  /// 下一段（对应原项目 BaseReadAloudService.nextP Line 357-380）
  Future<void> nextP() async {
    if (nowSpeak < contentList.length - 1) {
      await playStop();
      readAloudNumber += contentList[nowSpeak].length + 1 - paragraphStartPos;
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
      // 段落朗读完毕自动跳章：消耗章节定时
      await nextChapter(auto: true);
    }
  }

  // ==================== 上一段/下一段（公开接口） ====================

  /// 上一段落（公开接口，对应原项目 IntentAction.prevParagraph）
  ///
  /// 段落模式按**完整显示项**导航（上游 seekParagraphItem），
  /// 跳过同段的其它 chunk；分页模式沿用 prevP。
  Future<void> prevParagraph() async {
    if (paragraphMode) {
      await seekParagraphItem(false);
    } else {
      await prevP();
    }
  }

  /// 下一段落（公开接口，对应原项目 IntentAction.nextParagraph）
  Future<void> nextParagraph() async {
    if (paragraphMode) {
      await seekParagraphItem(true);
    } else {
      await nextP();
    }
  }

  // ==================== 章节导航 ====================

  /// 上一章（对应原项目 BaseReadAloudService.prevChapter Line 682-686）
  Future<void> prevChapter() async {
    toLast = false;
    _resumeReadAloudInternal();
    unawaited(moveToPrevChapter(toLast: false));
  }

  /// 下一章（对应原项目 BaseReadAloudService.nextChapter Line 855-882）
  ///
  /// [auto] 是否为朗读自然结束产生的自动跳章。
  /// 仅自动跳章会消耗章节定时（与上游一致：用户手动点「下一章」不扣次数）。
  Future<void> nextChapter({bool auto = false}) async {
    upReadTime();
    if (auto) {
      final stopResult = _chapterStopTimer.onChapterCompleted();
      if (stopResult != null) {
        chapterToStop = stopResult.remaining;
        postEvent(EventBus.readAloudChapterStop, chapterToStop);
        if (stopResult.shouldStop) {
          // 章节数用完：直接停止朗读服务（对应原项目 stopSelf()）
          AppLog().putDebug('按章节定时结束，停止朗读');
          await dispose();
          return;
        }
      }
    }
    AppLog().putDebug('${textChapter?.title} 朗读结束跳转下一章并朗读');
    _resumeReadAloudInternal();
    final success = await moveToNextChapter();
    if (!success) {
      await dispose();
    }
  }

  // ==================== 定时器管理 ====================

  Timer? _timer;

  /// 按章节定时器（对应原项目 chapterStopTimer）
  final ChapterStopTimer _chapterStopTimer = ChapterStopTimer();

  /// 设置定时器（分钟）（对应原项目 BaseReadAloudService.setTimer Line 525-531）
  ///
  /// 分钟与章节定时互斥：设分钟会清空章节定时（对应原项目 setTimer 里
  /// chapterStopTimer.clear() + postEvent(READ_ALOUD_CHAPTER_STOP, 0)）。
  void setTimer(int minute) {
    timeMinute = minute.clamp(0, maxSleepTimerMinutes);
    if (chapterToStop != 0 || _chapterStopTimer.remaining != 0) {
      chapterToStop = 0;
      _chapterStopTimer.clear();
      postEvent(EventBus.readAloudChapterStop, 0);
    }
    _doDs();
  }

  /// 设置按章节定时（对应原项目 BaseReadAloudService.setChapterStop Line 540-547）
  ///
  /// 与分钟定时互斥：设置章节定时会清空分钟定时并取消分钟计时器。
  /// [count] 剩余章节数，0 表示关闭章节定时。
  void setChapterStop(int count) {
    chapterToStop = _chapterStopTimer.set(count);
    timeMinute = 0;
    _timer?.cancel();
    postEvent(EventBus.readAloudDs, 0);
    postEvent(EventBus.readAloudChapterStop, chapterToStop);
  }

  /// 增加定时器（对应原项目 BaseReadAloudService.addTimer Line 533-538）
  ///
  /// 步进逻辑（分钟/章节互斥、按上次偏好）见 [nextSleepTimerIncrement]。
  void addTimer() {
    final next = nextSleepTimerIncrement(
      timeMinute,
      chapterToStop,
      AppConfig.instance.sleepTimerPreferChapter,
    );
    if (next.chapter > 0) {
      setChapterStop(next.chapter);
    } else {
      setTimer(next.minute);
    }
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

    // 对应上游 onDestroy Line 534-536：广播段落朗读停止，
    // UI 只在会话令牌匹配时才固化顶部段落进度。
    final session = paragraphSession;
    if (session != null) {
      postEvent(
        EventBus.paragraphTtsStop,
        ParagraphTtsStopped(
          bookUrl: session.bookUrl,
          chapterIndex: session.chapterIndex,
          readerSession: session.generation,
        ).toMap(),
      );
    }
    paragraphSession = null;
    postEvent(EventBus.aloudState, 0); // Status.STOP（原项目 Status.STOP = 0）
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
    final notifier = readBookNotifier;
    if (notifier == null) return null;
    return notifier.curTextChapter;
  }

  /// 获取当前页码（对应原项目 ReadBook.durPageIndex）
  int _getCurPageIndex() {
    final notifier = readBookNotifier;
    if (notifier == null) return 0;
    return notifier.durPageIndex;
  }

  /// 初始化本章朗读所需的章节上下文
  ///
  /// 仅供不走 [newReadAloud] 的入口使用（如 RSS 朗读调 playWithContent）。
  /// 契约：`textChapter` 必须赋值，否则 _onTtsStart 的
  /// `if (textChapter != null ...)` 恒为假，upTtsProgress 永不调用。
  /// 这些字段是私有，子类跨 library 访问不到，故由基类提供本方法。
  void initChapterContext({int? pageIndex, int startPos = 0}) {
    this.pageIndex = pageIndex ?? _getCurPageIndex();
    textChapter = _getCurTextChapter();
    readAloudByPage = _getReadAloudByPage();
    readAloudNumber =
        (textChapter?.getReadLength(this.pageIndex) ?? 0) + startPos;
  }

  /// 获取是否按页朗读
  bool _getReadAloudByPage() {
    return AppConfig.instance.readAloudByPage;
  }

  /// 翻到上一页（对应原项目 ReadBook.moveToPrevPage）
  void moveToPrevPage() {
    final notifier = readBookNotifier;
    if (notifier == null) return;
    notifier.moveToPrevPage();
  }

  /// 翻到下一页（对应原项目 ReadBook.moveToNextPage）
  void moveToNextPage() {
    final notifier = readBookNotifier;
    if (notifier == null) return;
    // 标注由朗读触发：避免走「翻页后重新朗读」分支造成死循环
    notifier.moveToNextPage(byReadAloud: true);
  }

  /// 切换到上一章（对应原项目 ReadBook.moveToPrevChapter）
  Future<void> moveToPrevChapter({bool toLast = true}) async {
    final notifier = readBookNotifier;
    if (notifier == null) return;
    await notifier.moveToPrevChapter(true, toLast: toLast, byReadAloud: true);
  }

  /// 切换到下一章（对应原项目 ReadBook.moveToNextChapter）
  Future<bool> moveToNextChapter() async {
    final notifier = readBookNotifier;
    if (notifier == null) return false;
    return await notifier.moveToNextChapter(true, byReadAloud: true);
  }

  /// 更新阅读时间（对应原项目 ReadBook.upReadTime）
  void upReadTime() {
    final notifier = readBookNotifier;
    if (notifier == null) return;
    notifier.upReadTime();
  }

  /// 上传阅读进度（对应原项目 ReadBook.uploadProgress）
  void uploadProgress() {
    final notifier = readBookNotifier;
    if (notifier == null) return;
    unawaited(notifier.uploadProgress());
  }

  // ==================== 工具方法 ====================

  /// 获取定时器显示文本
  ///
  /// 章节定时优先展示（与原项目 upStopText 的排序一致：chapterToStop > 0
  /// 时显示「还剩 N 章」，否则显示分钟）。
  String get timerDisplayText {
    if (chapterToStop > 0) {
      return I18nFmt.readAloudTimerChapter(chapterToStop);
    }
    if (timeMinute <= 0) {
      return '';
    }
    return I18nFmt.timerM(timeMinute);
  }

  /// 获取状态显示文本
  String getStatusText() {
    switch (status) {
      case ReadAloudStatus.stopped:
        return AppI18n.t('read_aloud_stopped');
      case ReadAloudStatus.paused:
        return AppI18n.t('read_aloud_paused');
      case ReadAloudStatus.playing:
        return (chapterToStop > 0 || timeMinute > 0)
            ? I18nFmt.readAloudPlayingTimerArg(timerDisplayText)
            : AppI18n.t('read_aloud_playing');
    }
  }
}
