import 'no_stack_trace_exception.dart';

/// 文件为空异常
/// 
/// 当读取的文件内容为空时抛出
class EmptyFileException extends NoStackTraceException {
  const EmptyFileException([super.message = '文件内容为空']);
}
