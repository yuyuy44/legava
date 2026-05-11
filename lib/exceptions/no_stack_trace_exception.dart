/// 不记录错误堆栈的异常基类
/// 
/// 用于已知且不需要详细堆栈信息的异常，减少日志噪音
class NoStackTraceException implements Exception {
  final String message;
  
  const NoStackTraceException([this.message = '']);
  
  @override
  String toString() => message.isEmpty ? runtimeType.toString() : '$runtimeType: $message';
}
