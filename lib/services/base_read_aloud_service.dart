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
///
/// 子类需要实现平台特定的功能（音频播放、TTS等）
library;

import 'dart:async';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/constants/app_pattern.dart';
import 'package:legado_flutter/constants/event_bus.dart' as event_bus;
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/utils/event_bus_extensions.dart';
import 'package:legado_flutter/ui/book/read/page/entities/text_chapter.dart';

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
/// Android 特定的功能（音频焦点、通知栏、媒体会话等）需要通过 Platform Channel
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
      if (textChapter == null) return;
      if (!textChapter!.isCompleted) return;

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
      // 对应原项目 AppLog.put("启动朗读出错\n${it.localizedMessage}", it, true)
      AppLog().put('启动朗读出错\n${e.toString()}', error: e, toast: true);
    }
  }

  // ==================== TTS 进度事件 ====================

  /// 发送 TTS 进度事件（对应原项目 BaseReadAloudService.upTtsProgress Line 327-329）
  ///
  /// [progress] 当前朗读字符位置
  void upTtsProgress(int progress) {
    eventBus.emit(event_bus.EventBus.ttsProgress, progress);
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
      moveToPrevChapter(toLast: true);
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
    moveToPrevChapter(toLast: false);
  }

  /// 下一章（对应原项目 BaseReadAloudService.nextChapter Line 688-695）
  Future<void> nextChapter() async {
    upReadTime();
    // 对应原项目 AppLog.putDebug("${ReadBook.curTextChapter?.chapter?.title} 朗读结束跳转下一章并朗读")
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
    eventBus.emit(event_bus.EventBus.readAloudDs, timeMinute);
    _timer?.cancel();

    if (timeMinute > 0) {
      _timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (!pause) {
          if (timeMinute >= 0) {
            timeMinute--;
          }
          if (timeMinute == 0) {
            pauseReadAloud();
            eventBus.emit(event_bus.EventBus.readAloudDs, timeMinute);
            _timer?.cancel();
            return;
          }
        }
        eventBus.emit(event_bus.EventBus.readAloudDs, timeMinute);
      });
    }
  }

  // ==================== 朗读状态管理 ====================

  /// 内部恢复朗读（对应原项目 resumeReadAloudInternal Line 316-323）
  void _resumeReadAloudInternal() {
    pause = false;
    eventBus.emit(event_bus.EventBus.aloudState, 1); // Status.PLAY
  }

  // ==================== 生命周期管理 ====================

  /// 初始化（对应原项目 BaseReadAloudService.onCreate Line 145-169）
  Future<void> initialize() async {
    isRun = true;
    pause = false;
    eventBus.emit(event_bus.EventBus.aloudState, 1); // Status.PLAY
    await _onInitialize();
  }

  /// 销毁（对应原项目 BaseReadAloudService.onDestroy Line 188-207）
  Future<void> dispose() async {
    _timer?.cancel();
    isRun = false;
    pause = true;
    await playStop();
    eventBus.emit(event_bus.EventBus.aloudState, 2); // Status.STOP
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
    if (readBookNotifier == null) return null;
    try {
      return readBookNotifier.state.curTextChapter as TextChapter?;
    } catch (_) {
      return null;
    }
  }

  /// 获取是否按页朗读
  bool _getReadAloudByPage() {
    // 对应原项目 getPrefBoolean(PreferKey.readAloudByPage)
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
      readBookNotifier.moveToNextPage();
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
    return '$timeMinute分钟';
  }

  /// 获取状态显示文本
  String getStatusText() {
    switch (status) {
      case ReadAloudStatus.stopped:
        return '已停止';
      case ReadAloudStatus.paused:
        return '已暂停';
      case ReadAloudStatus.playing:
        return timeMinute > 0 ? '朗读中 ($timerDisplayText)' : '朗读中';
    }
  }
}
