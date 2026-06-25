import 'no_stack_trace_exception.dart';

/// 内容为空异常
///
/// 对应原项目: io.legado.app.exception.ContentEmptyException
/// 原项目: class ContentEmptyException(msg: String) : NoStackTraceException(msg)
/// message 为必填参数（无默认值），调用方需通过资源常量传入本地化消息
class ContentEmptyException extends NoStackTraceException {
  const ContentEmptyException(super.message);
}
