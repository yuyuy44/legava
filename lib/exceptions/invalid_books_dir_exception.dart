import 'no_stack_trace_exception.dart';

/// 书籍目录无效异常
/// 
/// 当配置的书籍目录路径无效时抛出
class InvalidBooksDirException extends NoStackTraceException {
  const InvalidBooksDirException([super.message = '书籍目录路径无效']);
}
