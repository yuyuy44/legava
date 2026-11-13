/// 爆炸视图 - 对应原项目的 ExplosionView.kt
///
/// 功能：显示粒子爆炸效果
library;

import 'package:material_ui/material_ui.dart';

import 'explosion_animator.dart';
import 'on_animator_listener.dart';

/// 爆炸视图
class ExplosionView extends StatefulWidget {
  /// 触发位置
  final Offset? triggerPoint;

  /// 动画监听器
  final OnAnimatorListener? listener;

  const ExplosionView({super.key, this.triggerPoint, this.listener});

  @override
  State<ExplosionView> createState() => _ExplosionViewState();
}

class _ExplosionViewState extends State<ExplosionView>
    with TickerProviderStateMixin {
  late ExplosionAnimator _animator;
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _animator = ExplosionAnimator();
    _animator.listener = widget.listener;

    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 800),
        )..addListener(() {
          _animator.update();
        });

    if (widget.triggerPoint != null) {
      _explode(widget.triggerPoint!);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _explode(Offset point) {
    // 创建粒子
    for (int i = 0; i < 30; i++) {
      final particle = Particle(
        x: point.dx,
        y: point.dy,
        color: Colors.orange,
        size: 3.0,
      );
      _animator.particles.add(particle);
    }

    _animator.start();
    _controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: _ExplosionPainter(_animator),
          child: const SizedBox.expand(),
        );
      },
    );
  }
}

class _ExplosionPainter extends CustomPainter {
  final ExplosionAnimator animator;

  _ExplosionPainter(this.animator);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();

    for (final particle in animator.particles) {
      particle.draw(canvas, paint);
    }
  }

  @override
  bool shouldRepaint(_ExplosionPainter oldDelegate) {
    return oldDelegate.animator != animator;
  }
}
