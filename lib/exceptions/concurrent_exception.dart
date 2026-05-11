import 'no_stack_trace_exception.dart';

/// 并发限制异常
/// 
/// 当触发并发限制时抛出，包含需要等待的时间
class ConcurrentException extends NoStackTraceException {
  /// 需要等待的时间（毫秒）
  final int waitTime;
  
  const ConcurrentException(super.message, this.waitTime);
  
  @override
  String toString() => '$runtimeType: $message (waitTime: ${waitTime}ms)';
}
