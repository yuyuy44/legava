/// 代码视图扩展 - 对应原项目的 CodeViewExtensions.kt
///
/// 功能：提供 Legado、JSON、JavaScript 等语法高亮模式的正则表达式定义
library;

/// Legado 规则模式
final legadoPattern = RegExp(r'\|\||&&|%%|@js:|@Json:|@css:|@@|@XPath:');

/// JSON 模式
final jsonPattern = RegExp(r'"[A-Za-z0-9]*?"\:|"|\{|\}|\[|\]');

/// 换行模式
final wrapPattern = RegExp(r'\\n');

/// 操作符模式
final operationPattern = RegExp(
  r':|==|>|<|!=|>=|<=|->|=|%|-|-=|%=|\+|\-|\-=|\+=|\^|\&|\|::|\?|\*',
);

/// JavaScript 模式
final jsPattern = RegExp(r'var');

/// 为 CodeView 添加 Legado 语法高亮（便捷方法）
void addLegadoPatternToCodeView(dynamic codeView) {
  if (codeView != null && codeView.addLegadoPattern is Function) {
    codeView.addLegadoPattern();
  }
}

/// 为 CodeView 添加 JSON 语法高亮（便捷方法）
void addJsonPatternToCodeView(dynamic codeView) {
  if (codeView != null && codeView.addJsonPattern is Function) {
    codeView.addJsonPattern();
  }
}

/// 为 CodeView 添加 JavaScript 语法高亮（便捷方法）
void addJsPatternToCodeView(dynamic codeView) {
  if (codeView != null && codeView.addJsPattern is Function) {
    codeView.addJsPattern();
  }
}
