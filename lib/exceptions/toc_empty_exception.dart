import 'no_stack_trace_exception.dart';

/// 目录为空异常
/// 
/// 当解析到的章节目录为空时抛出
class TocEmptyException extends NoStackTraceException {
  const TocEmptyException([super.message = '章节目录为空']);
}
