/// 直接播放 URL 的播放页
///
/// 对应上游 `JsExtensions.openVideoPlayer(url, title, isFloat)`：
/// 书源解析出直链后可直接唤播放器，不需要先有书籍/章节实体
/// （本项目的 `VideoPlayerActivity` 是按「书 → 章节 → 正文」取的，
///  对 `@js:` 里直接拿到的 mp4/m3u8 地址不适用）。
///
/// `isFloat = true` 时：支持画中画（Android / iOS）就进系统浮窗，
/// 不支持的平台退回页内小窗（见 video_mini_window.dart）。
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:video_player/video_player.dart';

import 'package:legava/helpers/config/video_play_config.dart';
import 'package:legava/helpers/videoplayer/video_pip.dart';
import 'package:legava/helpers/videoplayer/video_player_helper.dart';
import 'package:legava/helpers/videoplayer/video_url_position_cache.dart';
import 'package:legava/utils/app_i18n.dart';

import 'video_interaction.dart';
import 'video_mini_window.dart';
import 'video_speed_menu.dart';

/// 直链播放页
class VideoUrlPlayerActivity extends StatefulWidget {
  const VideoUrlPlayerActivity({
    super.key,
    required this.url,
    this.title,
    this.isFloat = false,
    this.headers,
  });

  /// 视频直链（http(s) / file）
  final String url;

  /// 标题（来自书源传入的 title）
  final String? title;

  /// 是否以悬浮窗打开（对应上游 isFloat）
  final bool isFloat;

  /// 请求头（书源可能带 referer / ua）
  final Map<String, String>? headers;

  @override
  State<VideoUrlPlayerActivity> createState() => _VideoUrlPlayerActivityState();
}

class _VideoUrlPlayerActivityState extends State<VideoUrlPlayerActivity> {
  VideoPlayerController? _controller;
  String? _error;
  bool _loading = true;
  bool _showControls = true;
  bool _isFullscreen = false;
  bool _inPip = false;
  StreamSubscription<bool>? _pipSub;

  /// 页内小窗（画中画不可用时的降级，仅当 isFloat 为 true 才用）
  bool _miniMode = false;
  Offset? _miniOffset;

  Timer? _hideTimer;

  // ---- 手势状态（对齐主页面 video_player_activity.dart） ----
  /// 手势提示（亮度 / 音量 / 快进位置），显示在画面中央
  String? _gestureHint;

  /// 长按倍速前的速度，松手时恢复
  double _speedBeforeLongPress = 1.0;

  /// 纵向手势起点：左半屏亮度、右半屏音量
  bool _verticalIsBrightness = false;

  /// 当前应用内亮度（0~1），桌面端保持 1.0
  double _brightness = 1.0;

  final VideoPlayConfig _config = VideoPlayConfig.instance;
  double _volume = 1.0;
  bool _dragging = false;
  Duration _dragPosition = Duration.zero;
  bool get _brightnessSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  @override
  void initState() {
    super.initState();
    unawaited(_init());
  }

  Future<void> _init() async {
    try {
      final controller = await VideoPlayerHelper.createController(
        widget.url,
        headers: widget.headers,
      );
      if (!mounted) {
        await controller.dispose();
        return;
      }
      // 同一 URL 二次进入自动续播（对应上游 VideoPlay 的 VIDEO_POS 缓存）
      final saved = await VideoUrlPositionCache.get(widget.url);
      if (saved != null && saved > 0 && controller.value.isInitialized) {
        await controller.seekTo(Duration(seconds: saved));
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _loading = false;
      });
      await controller.play();
      if (widget.isFloat) {
        await _enterFloat();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  /// 进入悬浮：系统画中画优先，不支持时退回页内小窗
  Future<void> _enterFloat() async {
    if (!mounted) return;
    final supported = await VideoPip.isSupported();
    if (!supported) {
      setState(() => _miniMode = true);
      return;
    }
    _pipSub ??= VideoPip.stateStream.listen((inPip) {
      if (!mounted) return;
      setState(() {
        _inPip = inPip;
        if (inPip) _showControls = false;
      });
    });
    final ok = await VideoPip.enter(
      builder: (_) {
        final controller = _controller;
        if (controller == null) return const SizedBox.shrink();
        return AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: VideoPlayer(controller),
        );
      },
      contentSize: const Size(1600, 900),
      width: 1600,
      height: 900,
    );
    if (!ok && mounted) setState(() => _miniMode = true);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    unawaited(_pipSub?.cancel());
    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      final pos = controller.value.position.inSeconds;
      // 播完（或接近末尾）清进度，下次从头播；否则按 URL 存 20 天
      final duration = controller.value.duration.inSeconds;
      if (duration > 0 && pos >= duration - 2) {
        unawaited(VideoUrlPositionCache.remove(widget.url));
      } else {
        unawaited(VideoUrlPositionCache.put(widget.url, pos));
      }
    }
    if (controller != null) VideoPlayerHelper.disposeController(controller);
    super.dispose();
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      unawaited(controller.pause());
    } else {
      unawaited(controller.play());
    }
    setState(() {});
  }

  /// 按设置里的步长快进/快退（让 seekStepMs 在直链页也生效）
  void _seekByStep(int direction) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (!_config.gesturesEnabled) return;
    final target = videoSeekByStep(
      controller.value.position,
      controller.value.duration,
      _config.seekStepMs,
      direction,
    );
    unawaited(controller.seekTo(target));
    if (mounted) {
      setState(() {
        _gestureHint = '${_fmt(target)} / ${_fmt(controller.value.duration)}';
      });
    }
  }

  // ==================== 手势（对齐主页面 video_player_activity.dart）====================

  /// 左半屏上下滑 = 应用内亮度（桌面端不支持，保持默认）
  Future<void> _setBrightness(double value) async {
    _brightness = value.clamp(0.0, 1.0);
    if (!_brightnessSupported) return;
    try {
      await ScreenBrightness().setApplicationScreenBrightness(_brightness);
    } catch (_) {}
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (!_config.gesturesEnabled) return;
    _verticalIsBrightness =
        details.localPosition.dx < MediaQuery.sizeOf(context).width / 2;
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (!_config.gesturesEnabled) return;
    if (_verticalIsBrightness) {
      unawaited(_setBrightness(
        VideoGestureMath.adjust(_brightness, details.delta.dy),
      ));
      setState(() {
        _gestureHint = '亮度 ${VideoGestureMath.percent(_brightness)}%';
      });
      return;
    }
    final controller = _controller;
    if (controller == null) return;
    final volume = VideoGestureMath.adjust(_volume, details.delta.dy);
    unawaited(controller.setVolume(volume));
    setState(() {
      _volume = volume;
      _gestureHint = '${VideoGestureMath.percent(volume)}%';
    });
  }

  /// 左右滑 = 快进/快退预览，松手后 seek
  void _onSeekDrag(DragUpdateDetails details) {
    if (!_config.gesturesEnabled) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final duration = controller.value.duration;
    final base = _dragging ? _dragPosition : controller.value.position;
    final next =
        base + Duration(milliseconds: (details.delta.dx * 200).round());
    final clamped = Duration(
      milliseconds: next.inMilliseconds.clamp(0, duration.inMilliseconds),
    );
    setState(() {
      _dragging = true;
      _dragPosition = clamped;
      _gestureHint = _fmt(clamped);
    });
  }

  void _onSeekDragEnd(DragEndDetails details) {
    final controller = _controller;
    if (_dragging && controller != null) {
      unawaited(controller.seekTo(_dragPosition));
    }
    setState(() {
      _dragging = false;
      _gestureHint = null;
    });
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (!_config.gesturesEnabled) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _speedBeforeLongPress = controller.value.playbackSpeed;
    unawaited(controller.setPlaybackSpeed(_config.longPressSpeedValue));
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    unawaited(controller.setPlaybackSpeed(_speedBeforeLongPress));
  }

  /// 选择播放倍速（对应上游 VideoPlayer.kt 速度抽屉）
  Future<void> _pickSpeed(VideoPlayerController controller) async {
    final speed = await showVideoSpeedMenu(
      context,
      current: controller.value.playbackSpeed,
    );
    if (speed == null || !mounted) return;
    await controller.setPlaybackSpeed(speed);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${videoSpeedLabel(speed)}倍播放中'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _toggleFullscreen() {
    setState(() => _isFullscreen = !_isFullscreen);
  }

  String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: _isFullscreen || _inPip
          ? null
          : AppBar(
              title: Text(widget.title ?? AppI18n.t('video_type')),
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
            ),
      body: SafeArea(child: _buildBody()),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            I18nFmt.loadFailedFormat(_error!),
            style: const TextStyle(color: Colors.white70),
          ),
        ),
      );
    }
    final controller = _controller;
    if (controller == null) return const SizedBox.shrink();

    if (_miniMode) {
      final size = MediaQuery.sizeOf(context);
      final windowSize = MiniWindowGeometry.sizeFor(
        size,
        aspectRatio: controller.value.aspectRatio,
      );
      final offset = MiniWindowGeometry.clampOffset(
        _miniOffset ?? MiniWindowGeometry.defaultOffset(windowSize, size),
        windowSize,
        size,
      );
      return Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => setState(() => _miniMode = false),
              child: const ColoredBox(color: Colors.black),
            ),
          ),
          VideoMiniWindow(
            offset: offset,
            size: windowSize,
            bounds: size,
            onMove: (value) => setState(() => _miniOffset = value),
            onRestore: () => setState(() => _miniMode = false),
            onClose: () => Navigator.maybePop(context),
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio,
              child: VideoPlayer(controller),
            ),
          ),
        ],
      );
    }

    return Center(
      child: GestureDetector(
        onTap: () {
          setState(() => _showControls = !_showControls);
        },
        // 双击播放/暂停（对应上游 VideoPlayer 手势）
        onDoubleTap: () {
          if (_config.gesturesEnabled) _togglePlay();
        },
        onLongPressStart: _onLongPressStart,
        onLongPressEnd: _onLongPressEnd,
        onVerticalDragStart: _onVerticalDragStart,
        onVerticalDragUpdate: _onVerticalDragUpdate,
        onVerticalDragEnd: (_) => setState(() => _gestureHint = null),
        onHorizontalDragUpdate: _onSeekDrag,
        onHorizontalDragEnd: _onSeekDragEnd,
        child: AspectRatio(
          aspectRatio: controller.value.aspectRatio,
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              VideoPlayer(controller),
              if (_gestureHint != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _gestureHint!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                      ),
                    ),
                  ),
                ),
              if (_showControls) _buildControls(controller),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControls(VideoPlayerController controller) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final position = value.position;
        final duration = value.duration;
        final max = duration.inMilliseconds.toDouble();
        final current = position.inMilliseconds
            .clamp(0, max.isFinite ? max.toInt() : 0)
            .toDouble();
        return Container(
          color: Colors.black54,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              IconButton(
                tooltip: AppI18n.t('seek_back'),
                icon: const Icon(Icons.replay, color: Colors.white),
                onPressed: () => _seekByStep(-1),
              ),
              IconButton(
                icon: Icon(
                  value.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                ),
                onPressed: _togglePlay,
              ),
              IconButton(
                tooltip: AppI18n.t('seek_forward'),
                icon: const Icon(Icons.forward, color: Colors.white),
                onPressed: () => _seekByStep(1),
              ),
              Expanded(
                child: Slider(
                  value: max > 0 ? current : 0,
                  max: max > 0 ? max : 1,
                  onChanged: (v) {
                    unawaited(
                      controller.seekTo(Duration(milliseconds: v.toInt())),
                    );
                  },
                ),
              ),
              Text(
                '${_fmt(position)} / ${_fmt(duration)}',
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
              IconButton(
                tooltip: AppI18n.t('playback_speed'),
                icon: const Icon(Icons.speed, color: Colors.white),
                onPressed: () => unawaited(_pickSpeed(controller)),
              ),
              IconButton(
                icon: Icon(
                  _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                  color: Colors.white,
                ),
                onPressed: _toggleFullscreen,
              ),
            ],
          ),
        );
      },
    );
  }
}
