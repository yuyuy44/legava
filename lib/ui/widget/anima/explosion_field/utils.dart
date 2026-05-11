/// 工具类 - 对应原项目的 Utils.kt
///
/// 功能：提供随机数等辅助方法
library;

import 'dart:math';

/// 爆炸动画工具类
class ExplosionUtils {
  static final Random _random = Random();

  /// 生成随机整数
  static int randomInt(int min, int max) {
    return min + _random.nextInt(max - min + 1);
  }

  /// 生成随机浮点数
  static double randomDouble(double min, double max) {
    return min + _random.nextDouble() * (max - min);
  }

  /// 生成随机颜色
  static int randomColor() {
    return 0xFF000000 | _random.nextInt(0xFFFFFF);
  }
}
