/// Result 封装类 - 对应原 Android 项目的 Result 类型
///
/// 用于处理可能失败的操作，提供类型安全的错误处理
library;

/// Result 封装类
class Result<T> {
  final T? value;
  final String? error;
  final bool isSuccess;

  Result._({this.value, this.error, required this.isSuccess});

  /// 创建成功结果
  factory Result.success(T value) {
    return Result._(value: value, isSuccess: true);
  }

  /// 创建错误结果
  factory Result.error(String message) {
    return Result._(error: message, isSuccess: false);
  }

  /// 获取值或抛出异常
  T getOrThrow() {
    if (!isSuccess) {
      throw Exception(error ?? '未知错误');
    }
    return value!;
  }

  /// 获取值或默认值
  T getOrElse(T defaultValue) {
    return isSuccess ? value! : defaultValue;
  }

  /// 是否为成功且值不为 null
  bool get isOk => isSuccess && value != null;

  /// 是否为失败
  bool get isErr => !isSuccess;

  /// 映射成功结果的值
  Result<R> map<R>(R Function(T) transform) {
    if (!isSuccess || value == null) {
      return Result<R>.error(error ?? '未知错误');
    }
    try {
      return Result<R>.success(transform(value as T));
    } catch (e) {
      return Result<R>.error('转换失败: $e');
    }
  }

  /// 链式调用
  Result<R> flatMap<R>(Result<R> Function(T) transform) {
    if (!isSuccess || value == null) {
      return Result<R>.error(error ?? '未知错误');
    }
    try {
      return transform(value as T);
    } catch (e) {
      return Result<R>.error('转换失败: $e');
    }
  }

  @override
  String toString() {
    if (isSuccess) {
      return 'Result.success($value)';
    } else {
      return 'Result.error($error)';
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Result<T> &&
        other.isSuccess == isSuccess &&
        other.value == value &&
        other.error == error;
  }

  @override
  int get hashCode => Object.hash(isSuccess, value, error);
}
