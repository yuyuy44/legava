import 'no_stack_trace_exception.dart';

/// 目录为空异常
///
/// 对应原项目: io.legado.app.exception.TocEmptyException
/// 原项目: class TocEmptyException(msg: String) : NoStackTraceException(msg)
/// message 为必填参数（无默认值），调用方需通过资源常量传入本地化消息
class TocEmptyException extends NoStackTraceException {
  const TocEmptyException(super.message);
}
