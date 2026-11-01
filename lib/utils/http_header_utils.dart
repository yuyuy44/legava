/// HTTP 请求头的清理工具
///
/// 起因：书源 URL 常带 `##变体名` 后缀（如 `https://fanqienovel.com##漫画版`），
/// 它被直接当成 `Referer` 塞进请求头后，Rust HTTP 层会整条拒绝：
///
/// ```
/// 请求失败: Bad Header: invalid header 'Referer: https://fanqienovel.com##漫画版'
/// ```
///
/// 请求一失败，图片就永远加载不出来（封面显示成自绘封面）。
/// 这里统一把「URL → Referer」和「头值兜底清理」收敛到一处。
library;

/// 把 URL 转成可以放进 `Referer` 头的形式
///
/// - 去掉 `#...` 片段（书源的 `##变体名`、漫画章节的 `#itemId` 都在这里）
/// - 非 ASCII 字符按百分号编码（HTTP 头值只允许可见 ASCII）
/// - 去掉换行等控制字符
String refererOf(String? url) {
  if (url == null) return '';
  var value = url;
  final hash = value.indexOf('#');
  if (hash >= 0) value = value.substring(0, hash);
  return sanitizeHeaderValue(value);
}

/// 头值兜底清理：控制字符去掉，非 ASCII 百分号编码
///
/// 不做这一步时，一个非法字符会让**整个请求**失败（Bad Header），
/// 比「悄悄编码」的代价大得多。
String sanitizeHeaderValue(String value) {
  if (value.isEmpty) return value;

  // 只保留可见 ASCII 与空格；其余按 UTF-8 百分号编码
  final buffer = StringBuffer();
  var hasNonAscii = false;
  for (final rune in value.runes) {
    if (rune == 0x0A || rune == 0x0D || rune == 0x09) {
      continue; // 换行/制表符直接丢弃
    }
    if (rune < 0x20 || rune == 0x7F) continue;
    if (rune > 0x7E) {
      hasNonAscii = true;
      break;
    }
  }

  if (!hasNonAscii) {
    for (final rune in value.runes) {
      if (rune == 0x0A || rune == 0x0D || rune == 0x09) continue;
      if (rune < 0x20 || rune == 0x7F) continue;
      buffer.writeCharCode(rune);
    }
    return buffer.toString();
  }

  // 含非 ASCII：整体按 URL 规则编码（保留 :/?&= 等分隔符）
  final cleaned = value.replaceAll(RegExp(r'[\r\n\t]'), '');
  try {
    return Uri.encodeFull(cleaned);
  } catch (_) {
    return cleaned.replaceAll(RegExp(r'[^\x20-\x7E]'), '');
  }
}
