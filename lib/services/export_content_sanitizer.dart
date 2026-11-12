import 'dart:convert';

import 'package:legava/constants/app_pattern.dart';

/// 导出内容净化 - 对应上游 `service/ExportContentSanitizer.kt`
///
/// 导出的 TXT/HTML 里混着段评图标（书源用 `getDP(...)` / `dpshow(...)` 之类
/// 的点击脚本插入的小图），以及零宽空格/BOM。直接导出会变成一行行噪声。
/// 上游按「图片 src 的选项」识别段评图标并在导出时剔除。
final RegExp _legacyReviewClick = RegExp(
  r'^(?:getDP\(\s*\d+\s*,\s*\d+\s*\)|getZP\(\s*\d+\s*\))$',
);

final RegExp _legacyReviewShow = RegExp(
  r'^(?:dp|zp)show\(\s*\d+\s*\)$',
  caseSensitive: false,
);

final RegExp _legacyReviewUrl = RegExp(
  r'^(?:dp|zp)url\([\s\S]*\)$',
  caseSensitive: false,
);

final RegExp _exportInvisibleChars = RegExp('[\u200B\uFEFF]');

/// 去掉段评图标与不可见字符（保留普通插图）
String sanitizeExportContent(String content) {
  final matcher = AppPattern.imgPattern.allMatches(content);
  if (matcher.isEmpty) {
    return content.replaceAll(_exportInvisibleChars, '');
  }

  final buffer = StringBuffer();
  var start = 0;
  for (final match in matcher) {
    if (match.start > start) {
      buffer.write(content.substring(start, match.start));
    }
    final src = match.group(1);
    if (!isExportReviewImage(src)) {
      buffer.write(match.group(0));
    }
    start = match.end;
  }
  if (start < content.length) {
    buffer.write(content.substring(start));
  }
  return buffer.toString().replaceAll(_exportInvisibleChars, '');
}

/// 去掉全部图片（不导出图片文件时使用）
String removeExportImages(String content) {
  final matcher = AppPattern.imgPattern.allMatches(content);
  if (matcher.isEmpty) return content;

  final buffer = StringBuffer();
  var start = 0;
  for (final match in matcher) {
    buffer.write(content.substring(start, match.start));
    start = match.end;
  }
  if (start < content.length) {
    buffer.write(content.substring(start));
  }
  return buffer.toString();
}

/// 段评图标判定
///
/// 三种历史写法都要识别：
/// 1. `click: getDP(a,b)` / `getZP(a)`
/// 2. `click: dpshow(a)` + `js: dpurl(...)`
/// 3. `style: text` + `reviewCount > 0` + 有 click
bool isExportReviewImage(String? src) {
  if (src == null || src.isEmpty) return false;
  final optionStart = src.indexOf(',{');
  if (optionStart < 0) return false;

  Map<String, dynamic>? options;
  try {
    final decoded = jsonDecode(src.substring(optionStart + 1));
    if (decoded is Map<String, dynamic>) options = decoded;
  } catch (_) {
    return false;
  }
  if (options == null) return false;

  final click = options['click']?.toString().trim();
  if (click != null && _legacyReviewClick.hasMatch(click)) return true;
  if (click != null && _legacyReviewShow.hasMatch(click)) {
    final js = options['js']?.toString().trim();
    if (js != null && _legacyReviewUrl.hasMatch(js)) return true;
  }

  final style = options['style']?.toString();
  final reviewCount = int.tryParse(options['reviewCount']?.toString() ?? '');
  if (reviewCount == null) return false;
  return (style == 'text' || style == 'TEXT') &&
      reviewCount > 0 &&
      click != null &&
      click.isNotEmpty;
}
