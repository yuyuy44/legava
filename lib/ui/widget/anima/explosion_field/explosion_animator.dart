/// 爆炸动画器 - 对应原项目的 ExplosionAnimator.kt
///
/// 功能：控制粒子爆炸动画
library;

import 'package:material_ui/material_ui.dart';

import 'on_animator_listener.dart';
import 'utils.dart';

/// 爆炸动画器
class ExplosionAnimator {
  /// 粒子列表
  final List<Particle> particles = [];

  /// 动画监听器
  OnAnimatorListener? listener;

  /// 是否正在运行
  bool isRunning = false;

  /// 开始动画
  void start() {
    isRunning = true;
    listener?.onAnimationStart();
  }

  /// 停止动画
  void stop() {
    isRunning = false;
    listener?.onAnimationEnd();
  }

  /// 更新动画
  void update() {
    if (!isRunning) return;

    for (final particle in particles) {
      particle.update();
    }

    // 检查是否所有粒子都已消失
    if (particles.every((p) => p.alpha <= 0)) {
      stop();
    }
  }
}

/// 粒子类
class Particle {
  double x;
  double y;
  double vx;
  double vy;
  double alpha;
  Color color;
  double size;

  Particle({
    required this.x,
    required this.y,
    required this.color,
    this.size = 5.0,
  }) : vx = ExplosionUtils.randomDouble(-5, 5),
       vy = ExplosionUtils.randomDouble(-10, -2),
       alpha = 1.0;

  void update() {
    x += vx;
    y += vy;
    vy += 0.5; // 重力
    alpha -= 0.02; // 淡出
  }

  void draw(Canvas canvas, Paint paint) {
    if (alpha <= 0) return;

    paint.color = color.withValues(alpha: alpha);
    canvas.drawCircle(Offset(x, y), size, paint);
  }
}
