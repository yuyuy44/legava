/// 音频播放Model - 对应原 Android 项目的 AudioPlay.kt
///
/// 负责管理音频播放状态、播放控制、章节切换等功能
library;

import 'dart:async';
import 'package:flutter_riverpod/legacy.dart';
import 'package:media_kit/media_kit.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../data/entities/book.dart';
import '../data/entities/book_chapter.dart';
import '../data/entities/book_source.dart';
import '../constants/constants.dart';
import '../constants/event_bus.dart' as event_constants;
import '../utils/event_bus_extensions.dart';
import '../services/audio_service_handler.dart'; // 音频服务处理器（通知栏）
import '../data/app_database.dart'; // 添加 AppDatabase
import '../models/web_book/web_book.dart'; // WebBook.getContentAwait
import '../helpers/config/app_config.dart'; // AppConfig.audioPlayUseWakeLock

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
  // 全局音频服务处理器引用（仅用于通知栏更新）
  static LegadoAudioHandler? _audioHandler;

  // media_kit Player 实例，用于真正的音频播放
  final Player _player = Player();

  // 监听订阅
  StreamSubscription? _positionSub;
  StreamSubscription? _durationSub;
  StreamSubscription? _playingSub;
  StreamSubscription? _bufferSub;
  StreamSubscription? _completedSub;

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

  AudioPlayNotifier() : super(const AudioPlayState()) {
    _initPlayerListeners();
  }

  /// 初始化 Player 流监听
  void _initPlayerListeners() {
    // 监听播放位置
    _positionSub = _player.stream.position.listen((position) {
      if (!mounted) return;
      state = state.copyWith(currentPosition: position.inMilliseconds / 1000.0);
      // 发送音频进度事件（对应原项目 AudioPlay.audioProgress）
      eventBus.emit(
        event_constants.EventBus.audioProgress,
        state.progressPercent.toInt(),
      );
      _updateAudioPlayNotification(
        isPlaying: state.isPlaying,
        position: position,
      );
    });

    // 监听总时长
    _durationSub = _player.stream.duration.listen((duration) {
      if (!mounted) return;
      state = state.copyWith(duration: duration.inMilliseconds / 1000.0);
    });

    // 监听播放/暂停状态
    _playingSub = _player.stream.playing.listen((playing) {
      if (!mounted) return;
      if (playing) {
        state = state.copyWith(status: Status.play, isLoading: false);
        // 发送音频状态事件（对应原项目 AudioPlay.audioState）
        eventBus.emit(event_constants.EventBus.audioState, Status.play);
      } else {
        if (state.isLoading) return;
        state = state.copyWith(status: Status.pause);
        // 发送音频状态事件
        eventBus.emit(event_constants.EventBus.audioState, Status.pause);
      }
    });

    // 监听缓冲进度
    _bufferSub = _player.stream.buffer.listen((buffer) {
      if (!mounted) return;
      final duration = state.duration;
      if (duration > 0) {
        final progress = (buffer.inMilliseconds / 1000.0 / duration * 100).toInt();
        state = state.copyWith(bufferProgress: progress.clamp(0, 100));
        // 发送音频缓冲进度事件（对应原项目 AudioPlay.audioBufferProgress）
        eventBus.emit(
          event_constants.EventBus.audioBufferProgress,
          progress.clamp(0, 100),
        );
      }
    });

    // 监听播放完成
    _completedSub = _player.stream.completed.listen((completed) {
      if (!mounted || !completed) return;
      // 播放完成，自动下一曲
      next();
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

  /// 从书源获取音频播放地址并加载（对应原项目 loadOrUpPlayUrl）
  Future<String?> loadOrUpPlayUrl() async {
    final book = state.book;
    final bookSource = state.bookSource;
    final chapter = state.currentChapter;
    if (book == null || bookSource == null || chapter == null) {
      return null;
    }

    try {
      // 使用 WebBook.getContentAwait 获取音频URL（对应原项目 AudioPlay.loadOrUpPlayUrl）
      final playUrl = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
        needSave: false,
      );
      return playUrl;
    } catch (e) {
      AppLog().put('获取资源链接出错', error: e, toast: true);
      return null;
    }
  }

  /// 播放
  Future<void> play() async {
    if (state.book == null) {
      state = state.copyWith(error: '未设置播放书籍');
      return;
    }

    state = state.copyWith(isLoading: true, error: null);
    // 发送音频状态事件（加载中）
    eventBus.emit(event_constants.EventBus.audioState, Status.stop);

    try {
      // 获取音频播放地址
      final playUrl = await loadOrUpPlayUrl();
      if (playUrl == null || playUrl.isEmpty) {
        state = state.copyWith(isLoading: false, error: '无法获取播放地址');
        return;
      }

      // 保存当前解析后的播放URL（对应原项目 AudioPlayService.url）
      state = state.copyWith(currentPlayUrl: playUrl);

      // 使用 media_kit Player 打开并播放音频
      await _player.open(Media(playUrl));

      // 设置播放速度
      await _player.setRate(state.speed);

      // 更新通知栏
      _updateAudioPlayNotification(isPlaying: true);

      // WakeLock：播放时保持屏幕常亮（对应原项目 wakeLock.acquire()）
      _updateWakeLock(true);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: '播放失败: $e');
      eventBus.emit(event_constants.EventBus.audioState, Status.stop);
    }
  }

  /// 暂停
  Future<void> pause() async {
    if (!state.isPlaying) return;

    try {
      await _player.pause();

      state = state.copyWith(status: Status.pause);
      // 发送音频状态事件
      eventBus.emit(event_constants.EventBus.audioState, Status.pause);

      // 更新通知栏
      _updateAudioPlayNotification(isPlaying: false);

      // WakeLock：暂停时释放屏幕常亮（对应原项目 wakeLock.release()）
      _updateWakeLock(false);
    } catch (e) {
      state = state.copyWith(error: '暂停失败: $e');
    }
  }

  /// 停止
  Future<void> stop() async {
    try {
      await _player.stop();

      state = state.copyWith(status: Status.stop, currentPosition: 0.0);
      // 发送音频状态事件
      eventBus.emit(event_constants.EventBus.audioState, Status.stop);

      // WakeLock：停止时释放屏幕常亮
      _updateWakeLock(false);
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

    state = state.copyWith(
      currentIndex: index,
      currentChapter: state.chapterList[index],
      currentPosition: 0.0,
      duration: 0.0,
      bufferProgress: 0,
    );

    // 跳转章节后自动播放
    await play();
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

    final audioTitle = state.currentChapter?.title ?? '未知音频';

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
      state = state.copyWith(error: '速度范围为 0.5 - 3.0');
      return;
    }

    state = state.copyWith(speed: speed);
    _player.setRate(speed);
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
    _player.stop();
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
          pause();
          timer.cancel();
        }
      }
    });
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _durationSub?.cancel();
    _playingSub?.cancel();
    _bufferSub?.cancel();
    _completedSub?.cancel();
    _timer?.cancel();
    _updateWakeLock(false);
    _player.dispose();
    super.dispose();
  }

  /// 更新 WakeLock 状态（对应原项目 wakeLock.acquire/release）
  ///
  /// 当 audioPlayUseWakeLock 配置为 true 且正在播放时保持屏幕常亮
  void _updateWakeLock(bool isPlaying) {
    if (!AppConfig.instance.audioPlayUseWakeLock) return;
    if (isPlaying) {
      WakelockPlus.enable();
    } else {
      WakelockPlus.disable();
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
