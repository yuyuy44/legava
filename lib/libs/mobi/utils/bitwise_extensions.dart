/// MOBI位运算扩展工具类
///
/// 对应原项目: lib/mobi/utils/BitwiseExtensions.kt
///
/// 提供位运算的辅助方法
class BitwiseExtensions {
  /// Byte与Int进行AND运算
  static int byteAnd(int byte, int mask) {
    return byte & mask;
  }

  /// Short与Int进行AND运算
  static int shortAnd(int short, int mask) {
    return short & mask;
  }

  /// Int与Long进行AND运算
  static int intAnd(int value, int mask) {
    return value & mask;
  }
}
