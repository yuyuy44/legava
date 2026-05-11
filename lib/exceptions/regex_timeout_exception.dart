import 'no_stack_trace_exception.dart';

/// 正则表达式超时异常
/// 
/// 当正则表达式执行超时时抛出
class RegexTimeoutException extends NoStackTraceException {
  const RegexTimeoutException([super.message = '正则表达式执行超时']);
}
