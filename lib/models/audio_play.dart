/// 音频播放Model - 对应原 Android 项目的 AudioPlay.kt
///
/// 负责管理音频播放状态、播放控制、章节切换等功能
library;

import 'dart:async'; // Timer
import 'package:flutter_riverpod/legacy.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../constants/constants.dart';
import '../services/audio_service_handler.dart'; // 音频服务处理器
import '../data/app_database.dart'; // 添加 AppDatabase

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
class AudioPlayNotifier extends StateNotifier<AudioPlayState> {
  // 全局音频服务处理器引用
  static LegadoAudioHandler? _audioHandler;

  // 全局单例实例（用于非 Riverpod 上下文访问）
  static AudioPlayNotifier? _instance;

  /// 获取全局实例
  static AudioPlayNotifier get instance {
    if (_instance == null) {
      throw StateError('AudioPlayNotifier not initialized. Call init() first.');
    }
    return _instance!;
  }

  /// 设置音频服务处理器（在 main.dart 初始化后调用）
  static void setAudioHandler(LegadoAudioHandler handler) {
    _audioHandler = handler;
  }

  AudioPlayNotifier() : super(const AudioPlayState());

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
    );
  }

  /// 获取当前书籍（对应原项目 AudioPlay.book）
  Book? get book => state.book;

  /// 获取当前书源（对应原项目 AudioPlay.bookSource）
  BookSource? get bookSource => state.bookSource;

  /// 设置书源（对应原项目 AudioPlay.bookSource setter）
  void setBookSource(BookSource? source) {
    state = state.copyWith(bookSource: source);
  }

  /// 播放
  Future<void> play() async {
    if (state.book == null) {
      state = state.copyWith(error: '未设置播放书籍');
      return;
    }

    state = state.copyWith(status: Status.play, isLoading: true);

    try {
      // 调用音频服务处理器播放（对应原项目 AudioPlayService.play）
      await _audioHandler?.play();

      state = state.copyWith(isLoading: false);

      // 发送事件总线通知
      // EventBus.emit(EventBus.audioState, Status.play);

      // 更新音频播放通知（播放状态）
      _updateAudioPlayNotification(isPlaying: true);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '播放失败: $e');
    }
  }

  /// 暂停
  Future<void> pause() async {
    if (!state.isPlaying) return;

    try {
      // 调用音频服务处理器暂停（对应原项目 AudioPlayService.pause）
      await _audioHandler?.pause();

      state = state.copyWith(status: Status.pause);

      // 发送事件总线通知
      // EventBus.emit(EventBus.audioState, Status.pause);

      // 更新音频播放通知（暂停状态）
      _updateAudioPlayNotification(isPlaying: false);
    } catch (e) {
      state = state.copyWith(error: '暂停失败: $e');
    }
  }

  /// 停止
  Future<void> stop() async {
    try {
      // 调用音频服务处理器停止（对应原项目 AudioPlayService.stop）
      await _audioHandler?.stop();

      state = state.copyWith(status: Status.stop, currentPosition: 0.0);

      // 发送事件总线通知
      // EventBus.emit(EventBus.audioState, Status.stop);
    } catch (e) {
      state = state.copyWith(error: '停止失败: $e');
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

  /// 下一章节
  Future<void> next() async {
    if (!state.hasNextChapter) {
      // 根据播放模式处理
      switch (state.playMode) {
        case PlayMode.listEndStop:
          await stop();
          return;
        case PlayMode.listLoop:
          // 回到第一章节
          await jumpToChapter(0);
          return;
        case PlayMode.singleLoop:
        case PlayMode.random:
          // 重新播放当前章节
          await play();
          return;
      }
    }

    await jumpToChapter(state.currentIndex + 1);
  }

  /// 上一章节
  Future<void> prev() async {
    if (!state.hasPrevChapter) {
      // 从头开始播放
      state = state.copyWith(currentPosition: 0.0);
      await play();
      return;
    }

    await jumpToChapter(state.currentIndex - 1);
  }

  /// 跳转到指定章节
  Future<void> jumpToChapter(int index) async {
    if (index < 0 || index >= state.chapterList.length) {
      state = state.copyWith(error: '章节索引超出范围');
      return;
    }

    final wasPlaying = state.isPlaying;

    state = state.copyWith(
      currentIndex: index,
      currentChapter: state.chapterList[index],
      currentPosition: 0.0,
    );

    if (wasPlaying) {
      await play();
    }
  }

  /// 切换播放模式
  void changePlayMode() {
    state = state.copyWith(playMode: state.playMode.next());

    // 发送事件总线通知
    // EventBus.emit(EventBus.playModeChanged, state.playMode);
  }

  /// 更新音频播放通知（内部方法，对应原项目 AudioPlayService.upAudioPlayNotification）
  ///
  /// [isPlaying] 是否正在播放
  /// [position] 当前播放位置
  /// [duration] 总时长
  void _updateAudioPlayNotification({
    required bool isPlaying,
    Duration? position,
    Duration? duration,
  }) {
    if (_audioHandler == null || state.book == null) {
      print(
        'AudioPlayNotifier._updateAudioPlayNotification - audioHandler 或 book 为 null，跳过更新',
      );
      return;
    }

    final audioTitle = state.currentChapter?.title ?? '未知音频';

    _audioHandler!.updateAudioPlayNotification(
      bookName: state.book!.name,
      audioTitle: audioTitle,
      isPlaying: isPlaying,
      position: position ?? Duration(seconds: state.currentPosition.toInt()),
      duration:
          duration ?? Duration(milliseconds: (state.duration * 1000).toInt()),
    );

    print('AudioPlayNotifier - 已更新音频播放通知');
    print('  - 书籍: ${state.book!.name}');
    print('  - 音频: $audioTitle');
    print('  - 播放状态: ${isPlaying ? "播放中" : "暂停"}');
    print('  - 进度: ${position?.inSeconds ?? state.currentPosition.toInt()}秒');
  }

  /// 调整播放速度
  void adjustSpeed(double speed) {
    if (speed < 0.5 || speed > 3.0) {
      state = state.copyWith(error: '速度范围为 0.5 - 3.0');
      return;
    }

    state = state.copyWith(speed: speed);

    // 调用音频服务处理器设置速度（对应原项目 AudioPlayService.adjustSpeed）
    _audioHandler?.setSpeed(speed);
  }

  /// 更新播放进度
  void updateProgress(double position, double duration) {
    state = state.copyWith(currentPosition: position, duration: duration);
  }

  /// 跳转到指定位置
  Future<void> seekTo(double position) async {
    if (position < 0 || position > state.duration) {
      state = state.copyWith(error: '位置超出范围');
      return;
    }

    state = state.copyWith(currentPosition: position);

    // 调用音频服务处理器跳转（对应原项目 AudioPlayService.adjustProgress）
    await _audioHandler?.seek(Duration(seconds: position.toInt()));
  }

  /// 清除播放状态
  void clear() {
    _timer?.cancel();
    _timer = null;
    _timeMinute = 0;
    state = AudioPlayState();
  }

  /// 初始化书籍（对应原项目 AudioPlay.initBook）
  Future<void> initBook(Book book) async {
    final isSameBook = state.book?.bookUrl == book.bookUrl;
    if (isSameBook) {
      upData(book);
    } else {
      await resetData(book);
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
      );
    }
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

    state = state.copyWith(
      book: book,
      chapterSize: chapterCount,
      simulatedChapterSize: simulatedCount,
      currentIndex: book.durChapterIndex,
      currentPosition: 0.0,
      duration: 0.0,
      bufferProgress: 0, // 重置缓冲进度（对应原项目 Line 109）
    );
  }

  /// 设置定时器（对应原项目 AudioPlay.setTimer）
  ///
  /// [minute] 定时分钟数，0表示取消定时
  void setTimer(int minute) {
    _timeMinute = minute;
    _doDs();
  }

  /// 增加定时器（对应原项目 AudioPlay.addTimer）
  ///
  /// 每次增加10分钟，最大180分钟，超过180分钟则重置为0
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
  ///
  /// 每分钟检查一次，仅在播放状态下递减
  /// 当倒计时为0时自动停止播放
  void _doDs() {
    // 取消之前的定时器
    _timer?.cancel();

    if (_timeMinute <= 0) {
      return;
    }

    // 更新 State 中的定时倒计时（对应原项目 AudioPlayService.doDs Line 403）
    state = state.copyWith(timeMinute: _timeMinute);

    // 启动定时器，每分钟执行一次
    _timer = Timer.periodic(const Duration(minutes: 1), (timer) {
      // 仅在播放状态下递减
      if (state.isPlaying) {
        if (_timeMinute > 0) {
          _timeMinute--;
        }

        // 更新 State 中的定时倒计时
        state = state.copyWith(timeMinute: _timeMinute);

        // 倒计时结束，停止播放
        if (_timeMinute == 0) {
          pause();
          timer.cancel();
        }
      }
    });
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
        return '列表末尾停止';
      case PlayMode.singleLoop:
        return '单曲循环';
      case PlayMode.random:
        return '随机播放';
      case PlayMode.listLoop:
        return '列表循环';
    }
  }
}

/// AudioPlay Provider
final audioPlayProvider =
    StateNotifierProvider<AudioPlayNotifier, AudioPlayState>((ref) {
      final notifier = AudioPlayNotifier();
      AudioPlayNotifier._instance = notifier; // 设置全局实例
      return notifier;
    });
