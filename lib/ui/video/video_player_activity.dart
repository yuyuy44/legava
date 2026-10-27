/// 视频播放页 - 对应原项目 ui/video/VideoPlayerActivity.kt（核心播放能力）
///
/// 已对齐上游的**播放配置**（[VideoPlayConfig]，见 model/VideoPlay.kt）：
/// - `autoPlay`：进入后自动播放
/// - `startFull`：自动播放时直接进全屏（仅 autoPlay 时生效）
/// - `fullBottomProgressBar`：全屏时底部常驻细进度条
/// - `longPressSpeed`：长按倍速（0.1x 单位，默认 3.0x）
///
/// 暂未实现（上游额外能力，后续按需补）：
/// - 悬浮窗播放（`defaultFloatWindow`，需 Android 悬浮窗权限与 Service）
/// - 分卷 / 选集列表（`ChapterAdapter`）、弹幕（`danmaku`）、亮度/音量手势
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../helpers/config/video_play_config.dart';
import '../../helpers/videoplayer/video_player_helper.dart';
import '../../utils/app_i18n.dart';
import '../../view_models/web_book.dart';
import 'video_settings_dialog.dart';

/// 视频播放页（对应上游 VideoPlayerActivity）
class VideoPlayerActivity extends StatefulWidget {
  const VideoPlayerActivity({
    super.key,
    required this.bookUrl,
    this.inBookshelf = true,
  });

  final String bookUrl;

  /// 是否在书架中打开（对应上游 VideoPlay.inBookshelf）
  final bool inBookshelf;

  @override
  State<VideoPlayerActivity> createState() => _VideoPlayerActivityState();
}

class _VideoPlayerActivityState extends State<VideoPlayerActivity> {
  final VideoPlayConfig _config = VideoPlayConfig.instance;

  VideoPlayerController? _controller;
  Book? _book;
  BookChapter? _chapter;

  bool _loading = true;
  String? _error;

  /// 控制层是否可见（点击画面切换）
  bool _showControls = true;

  /// 是否全屏（隐藏系统 UI + 横屏）
  bool _isFullscreen = false;

  /// 是否正在拖动进度条
  bool _dragging = false;
  Duration _dragPosition = Duration.zero;

  /// 长按倍速前的速率（长按结束要恢复）
  double _speedBeforeLongPress = 1.0;

  Timer? _hideControlsTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_loadVideo());
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    // 保存播放进度（对应上游 VideoPlay.saveRead）
    unawaited(_saveProgress());
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
    // 退出页面时恢复系统 UI 与竖屏
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    super.dispose();
  }

  /// 加载书籍 → 当前章节 → 解析媒体地址 → 初始化播放器
  Future<void> _loadVideo() async {
    try {
      final book = await appDb.bookDao.getBook(widget.bookUrl);
      if (book == null) {
        setState(() {
          _loading = false;
          _error = AppI18n.t('book_not_found');
        });
        return;
      }
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        book.durChapterIndex,
      );

      String? url;
      if (book.isLocal) {
        // 本地视频：章节 url 就是文件路径
        url = chapter?.url;
      } else if (chapter != null) {
        final source = await appDb.bookSourceDao.getBookSource(book.origin);
        if (source != null) {
          // 视频书的「正文」解析结果就是播放地址（对应上游 BookContent）
          url = (await WebBook.getContentAwait(source, book, chapter)).trim();
        }
      }

      if (url == null || url.isEmpty) {
        setState(() {
          _loading = false;
          _error = AppI18n.t('video_url_empty');
        });
        return;
      }

      final controller = await VideoPlayerHelper.createController(url);
      controller.addListener(_onControllerChanged);

      // 恢复上次播放位置（对应上游 saveRead 的 durChapterPos）
      if (book.durChapterPos > 0) {
        await controller.seekTo(Duration(seconds: book.durChapterPos));
      }

      if (!mounted) {
        unawaited(controller.dispose());
        return;
      }
      setState(() {
        _book = book;
        _chapter = chapter;
        _controller = controller;
        _loading = false;
      });

      // autoPlay / startFull（对应上游 VideoPlay.autoPlay / startFull）
      if (_config.autoPlay) {
        unawaited(controller.play());
        if (_config.startFull) {
          await _toggleFullscreen();
        }
      }
      _scheduleHideControls();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  void _onControllerChanged() {
    if (!mounted) return;
    // 只重建进度相关 UI，避免每帧重建整棵树
    setState(() {});
  }

  /// 保存播放进度（对应上游 VideoPlay.saveRead）
  Future<void> _saveProgress() async {
    final book = _book;
    final controller = _controller;
    if (book == null || controller == null || !controller.value.isInitialized) {
      return;
    }
    try {
      book.durChapterPos = controller.value.position.inSeconds;
      await appDb.bookDao.updateBook(book: book);
    } catch (_) {
      // 进度保存失败不影响使用
    }
  }

  // ==================== 交互 ====================

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHideControls();
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      // 全屏且关闭了底部进度条时才完全隐藏控制层
      if (!_controller!.value.isPlaying) return;
      setState(() => _showControls = false);
    });
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      unawaited(controller.pause());
      _hideControlsTimer?.cancel();
    } else {
      unawaited(controller.play());
      _scheduleHideControls();
    }
    setState(() {});
  }

  /// 长按倍速（对应上游 longPressSpeed）
  void _onLongPressStart(LongPressStartDetails details) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _speedBeforeLongPress = controller.value.playbackSpeed;
    unawaited(controller.setPlaybackSpeed(_config.longPressSpeedValue));
    setState(() {});
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    unawaited(controller.setPlaybackSpeed(_speedBeforeLongPress));
    setState(() {});
  }

  /// 全屏切换：隐藏系统 UI + 横屏（对应上游 fullscreen 逻辑）
  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  // ==================== 构建 ====================

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return PopScope(
      canPop: !_isFullscreen,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        unawaited(_toggleFullscreen());
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          top: !_isFullscreen,
          bottom: !_isFullscreen,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (controller != null && controller.value.isInitialized)
                Center(
                  child: AspectRatio(
                    aspectRatio: controller.value.aspectRatio,
                    child: GestureDetector(
                      onTap: _toggleControls,
                      onLongPressStart: _onLongPressStart,
                      onLongPressEnd: _onLongPressEnd,
                      onDoubleTap: _togglePlay,
                      child: VideoPlayer(controller),
                    ),
                  ),
                ),
              if (_loading)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              if (_error != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              // 全屏时底部常驻细进度条（对应上游 fullBottomProgressBar）
              if (_isFullscreen &&
                  _config.fullBottomProgressBar &&
                  controller != null &&
                  controller.value.isInitialized)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: VideoProgressIndicator(
                    controller,
                    allowScrubbing: false,
                    colors: const VideoProgressColors(
                      playedColor: Colors.white,
                      bufferedColor: Colors.white24,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
              if (_showControls && controller != null)
                _buildControls(context, controller),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControls(BuildContext context, VideoPlayerController controller) {
    final value = controller.value;
    final duration = value.duration;
    final position = _dragging ? _dragPosition : value.position;

    return Stack(
      children: [
        // 顶部：返回 + 标题 + 设置
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.maybePop(context),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _book?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                      if (_chapter != null)
                        Text(
                          _chapter!.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.settings, color: Colors.white),
                  onPressed: () => unawaited(showVideoSettingsDialog(context)),
                ),
              ],
            ),
          ),
        ),
        // 中间：播放/暂停 + 倍速提示
        Center(
          child: IconButton(
            iconSize: 56,
            icon: Icon(
              value.isPlaying ? Icons.pause_circle : Icons.play_circle,
              color: Colors.white,
            ),
            onPressed: _togglePlay,
          ),
        ),
        if (value.playbackSpeed > 1.0)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 96),
              child: Text(
                '${value.playbackSpeed.toStringAsFixed(1)}x',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        // 底部：进度 + 时间 + 全屏
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
            child: Row(
              children: [
                Text(
                  _formatDuration(position),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Expanded(
                  child: Slider(
                    value: duration.inMilliseconds == 0
                        ? 0
                        : position.inMilliseconds
                                  .clamp(0, duration.inMilliseconds)
                                  .toDouble() /
                              duration.inMilliseconds,
                    onChangeStart: (v) {
                      setState(() {
                        _dragging = true;
                        _dragPosition = Duration(
                          milliseconds:
                              (duration.inMilliseconds * v).round(),
                        );
                      });
                    },
                    onChanged: (v) {
                      setState(() {
                        _dragPosition = Duration(
                          milliseconds:
                              (duration.inMilliseconds * v).round(),
                        );
                      });
                    },
                    onChangeEnd: (v) {
                      final target = Duration(
                        milliseconds: (duration.inMilliseconds * v).round(),
                      );
                      unawaited(controller.seekTo(target));
                      setState(() {
                        _dragging = false;
                        _hideControlsTimer?.cancel();
                        _scheduleHideControls();
                      });
                    },
                  ),
                ),
                Text(
                  _formatDuration(duration),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                IconButton(
                  icon: Icon(
                    _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                    color: Colors.white,
                  ),
                  onPressed: () => unawaited(_toggleFullscreen()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}
