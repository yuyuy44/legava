/// Jsoup 的 `absUrl` 语义（纯函数，便于单测）
///
/// `package:html` 的元素没有 baseUri 概念，而 Jsoup 的 `Element` 自带一个：
/// `attr("abs:href")` / `absUrl("href")` 会用它把相对地址解析成绝对地址。
/// 书源里这种写法很常见，拿不到绝对地址就会拼出错误的章节链接。
///
/// 语义对齐 Jsoup 的 `Node.absUrl`：
/// - 属性为空 → `''`
/// - 已经是绝对地址 → 原样返回（不做规范化，保留原始写法）
/// - 没有 baseUri → `''`（Jsoup 同样返回空，而不是返回相对地址）
/// - 其余情况按 RFC 3986 相对解析（`//host/path` 会继承 base 的 scheme）
library;

/// 把 [raw] 按 [base] 解析成绝对地址
String jsoupAbsUrl(String raw, String base) {
  final value = raw.trim();
  if (value.isEmpty) return '';

  final uri = Uri.tryParse(value);
  if (uri == null) return value;

  // 已带 scheme（http:、https:、data:、javascript: …）→ 原样返回
  if (uri.hasScheme) return value;

  // 没有 base 时 Jsoup 返回空串，而不是相对地址
  if (base.isEmpty) return '';

  final baseUri = Uri.tryParse(base.trim());
  if (baseUri == null || !baseUri.hasScheme) return value;

  try {
    return baseUri.resolveUri(uri).toString();
  } catch (_) {
    return value;
  }
}

/// 计算文档的有效 baseUri
///
/// HTML 里的 `<base href>` 会覆盖调用方传入的 base（相对写法按传入的 base
/// 再解析一次），与 Jsoup 的 `Element.baseUri()` 一致。
String jsoupEffectiveBase(String base, String? baseHref) {
  final href = baseHref?.trim() ?? '';
  if (href.isEmpty) return base;
  final resolved = jsoupAbsUrl(href, base);
  // <base href> 是相对地址但调用方没给 base 时，退回原始值
  return resolved.isEmpty ? href : resolved;
}
