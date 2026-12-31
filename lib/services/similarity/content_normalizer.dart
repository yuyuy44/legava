/// 正文归一化（对应上游 ContentNormalizer.kt）
///
/// 去 HTML 标签、URL、广告/分页提示行、全半角归一、压缩空白，
/// 只保留用于相似度比较的有效文本。
library;

import 'dart:convert';

class ContentNormalizer {
  ContentNormalizer._();

  static final RegExp _htmlTag = RegExp(r'<[^>]+>');
  static final RegExp whitespace = RegExp(
    r'[\s\u3000\u00A0\u200B-\u200D\uFEFF]+',
  );
  static final RegExp _urlLine = RegExp(
    r'https?://\S+|www\.[a-zA-Z0-9-]+\.[a-zA-Z]{2,}',
    caseSensitive: false,
  );
  static final RegExp _standalonePaginationLine = RegExp(
    r'^[（(\[【\s]*(?:本章未完|本节未完|未完待续|精彩内容未完)[^。！？!\n）)\]】]{0,24}'
    r'(?:下一页|下页|翻页|继续阅读|点击|精彩继续|敬请期待)(?:(?:后面的)?精彩内容|后续内容|全文)?'
    r'[。！!？?~…\s]*[）)\]】\s]*$',
  );

  /// 正文中间的分页/未完提示片段（对应上游 defaultAdPatterns 首条）
  static final RegExp _paginationFragment = RegExp(
    r'[（(\[【]?(?:本章未完|本节未完|未完待续|精彩内容未完)'
    r'[^。！？!\n）)\]】]{0,24}'
    r'(?:下一页|下页|翻页|继续阅读|点击|精彩继续|敬请期待)'
    r'(?:(?:后面的)?精彩内容|后续内容|全文)?[。！!？?~…]*[）)\]】]?',
  );
  static final List<RegExp> _adPatterns = [
    RegExp(r'^(?:请记住本站域名|最新章节请访问|手机版阅读网址|天才一秒记住|一秒记住).*'),
    RegExp(
      r'^(ps|p\.s\.|作者有话说|求月票|求订阅|求推荐票|求打赏|感谢.*?(打赏|月票|推荐))[:：\s].*',
      caseSensitive: false,
    ),
    RegExp(r'[（(](?:求月票|求订阅|求推荐票|求追读|求收藏|未完待续)[^）)]{0,20}[）)]$'),
    RegExp(r'正在手打中,请稍等片刻.*'),
    RegExp(r'内容更新后,请重新刷新页面.*'),
  ];

  /// 全角转半角（对应上游 fullWidthToHalfWidth）
  static String fullWidthToHalfWidth(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      if (rune >= 0xFF01 && rune <= 0xFF5E) {
        buffer.writeCharCode(rune - 0xFEE0);
      } else if (rune == 0x3000) {
        buffer.writeCharCode(0x20);
      } else {
        buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }

  /// 只保留汉字、字母、数字并转小写（对应上游 extractEffectiveChars）
  static String extractEffectiveChars(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final effective =
          (rune >= 0x4E00 && rune <= 0x9FFF) ||
          (rune >= 0x3400 && rune <= 0x4DBF) ||
          (rune >= 0xF900 && rune <= 0xFAFF) ||
          (rune >= 0x30 && rune <= 0x39) ||
          (rune >= 0x41 && rune <= 0x5A) ||
          (rune >= 0x61 && rune <= 0x7A) ||
          (rune >= 0x00C0 && rune <= 0x024F);
      if (effective) buffer.writeCharCode(rune);
    }
    return buffer.toString().toLowerCase();
  }

  static String normalize(String raw) {
    var text = raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(?:p|div)>', caseSensitive: false), '\n')
        .replaceAll(_htmlTag, '');
    final lines = <String>[];
    for (final line in const LineSplitter().convert(text)) {
      var trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (_standalonePaginationLine.hasMatch(trimmed)) continue;
      // 移除广告/站点域名片段而非整行（对齐上游 stripAdFragments）
      trimmed = trimmed.replaceAll(_urlLine, '');
      trimmed = trimmed.replaceAll(_paginationFragment, '');
      for (final pattern in _adPatterns) {
        trimmed = trimmed.replaceAll(pattern, '');
      }
      if (trimmed.trim().isNotEmpty) lines.add(trimmed);
    }
    return extractEffectiveChars(fullWidthToHalfWidth(lines.join('\n')));
  }
}
