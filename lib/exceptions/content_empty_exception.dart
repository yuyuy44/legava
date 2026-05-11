import 'no_stack_trace_exception.dart';

/// 内容为空异常
/// 
/// 当抓取到的章节内容为空时抛出
class ContentEmptyException extends NoStackTraceException {
  const ContentEmptyException([super.message = '章节内容为空']);
}
