/// 旋转圆形封面（对应上游 CoverRotationController.kt）
///
/// 播放时匀速旋转、暂停时停在当前角度、关闭旋转开关时平滑归正；
/// 无封面时用默认封面合成书名作者并铺满圆形控件（对齐上游 12/25）。
library;

import 'package:material_ui/material_ui.dart';

import '../../../helpers/config/app_config.dart';

class RotatingCover extends StatefulWidget {
  final String? coverUrl;
  final String? title;
  final String? author;
  final bool isPlaying;
  final double size;
  final bool circular;

  const RotatingCover({
    super.key,
    this.coverUrl,
    this.title,
    this.author,
    required this.isPlaying,
    required this.size,
    this.circular = true,
  });

  @override
  State<RotatingCover> createState() => _RotatingCoverState();
}

class _RotatingCoverState extends State<RotatingCover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 24),
    );
    _sync();
  }

  @override
  void didUpdateWidget(covariant RotatingCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final enabled = AppConfig.instance.coverRotation && widget.isPlaying;
    if (enabled) {
      if (!_controller.isAnimating) _controller.repeat();
    } else if (_controller.isAnimating) {
      _controller.stop();
    }
    if (!AppConfig.instance.coverRotation && _controller.value != 0) {
      _controller.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasCover = widget.coverUrl?.isNotEmpty ?? false;
    final content = hasCover
        ? Image(
            image: ResizeImage(NetworkImage(widget.coverUrl!), width: 600),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => _fallbackCover(theme),
          )
        : _fallbackCover(theme);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final child = SizedBox(
          width: widget.size,
          height: widget.size,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              widget.circular ? widget.size / 2 : 12,
            ),
            child: Transform.rotate(
              angle: _controller.value * 2 * 3.141592653589793,
              child: content,
            ),
          ),
        );
        return widget.circular
            ? DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: theme.colorScheme.shadow.withValues(alpha: 0.25),
                      blurRadius: 16,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: child,
              )
            : child;
      },
    );
  }

  Widget _fallbackCover(ThemeData theme) {
    return Container(
      color: theme.colorScheme.primaryContainer,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.music_note,
            size: widget.size * 0.3,
            color: theme.colorScheme.onPrimaryContainer,
          ),
          if (widget.title != null && widget.title!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              widget.title!,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.colorScheme.onPrimaryContainer,
                fontSize: widget.size * 0.09,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          if (widget.author != null && widget.author!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              widget.author!,
              maxLines: 1,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.colorScheme.onPrimaryContainer,
                fontSize: widget.size * 0.07,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
