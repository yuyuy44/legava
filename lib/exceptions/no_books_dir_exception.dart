import 'no_stack_trace_exception.dart';

/// 未配置书籍目录异常
/// 
/// 当用户未配置书籍存储目录时抛出
class NoBooksDirException extends NoStackTraceException {
  const NoBooksDirException([super.message = '未配置书籍存储目录']);
}
