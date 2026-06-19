/// HTML格式化工具类
///
/// 用于清理和格式化HTML内容
library;

import 'package:html/parser.dart' as html_parser;
import '../models/analyze_rule/analyze_url.dart'; // AnalyzeUrl
import '../utils/network_utils.dart'; // NetworkUtils

class HtmlFormatter {
  /// &nbsp; 实体（对应原项目 nbspRegex = "(&nbsp;)+"）
  static final RegExp nbspRegex = RegExp(r'(&nbsp;)+');

  /// &ensp; &emsp; 实体（对应原项目 espRegex = "(&ensp;|&emsp;)"）
  static final RegExp espRegex = RegExp(r'(&ensp;|&emsp;)');

  /// 不可打印字符（对应原项目 noPrintRegex）
  static final RegExp noPrintRegex =
      RegExp(r'(&thinsp;|&zwnj;|&zwj;|\u2009|\u200C|\u200D)');

  /// 块级标签，替换为换行（对应原项目 wrapHtmlRegex）
  static final RegExp wrapHtmlRegex =
      RegExp(r'</?(?:div|p|br|hr|h\d|article|dd|dl)[^>]*>');

  /// HTML 注释（对应原项目 commentRegex = "<!--[^>]*-->"）
  static final RegExp commentRegex = RegExp(r'<!--[^>]*-->');

  /// 非 img 的 HTML 标签（对应原项目 notImgHtmlRegex）
  static final RegExp notImgHtmlRegex =
      RegExp(r'</?(?!img)[a-zA-Z]+(?=[ >])[^<>]*>');

  /// 所有 HTML 标签（对应原项目 otherHtmlRegex）
  static final RegExp otherHtmlRegex =
      RegExp(r'</?[a-zA-Z]+(?=[ >])[^<>]*>');

  /// 图片标签匹配（对应原项目 formatImagePattern，CASE_INSENSITIVE）
  /// 支持 3 种匹配模式：
  /// 1. 带参数的 URL（{...} 格式）—— group(1)
  /// 2. data-src 或 src 属性 —— group(2)
  /// 3. data-* 属性 —— group(3)
  /// 注：使用 \x27 表示单引号，以兼容 Dart 原始字符串语法
  static final RegExp formatImagePattern = RegExp(
    r'<img[^>]*\ssrc\s*=\s*[\x27"]([^\x27"{>]*\{(?:[^{}]|\{[^}>]+\})+\})[\x27"][^>]*>|<img[^>]*\s(?:data-src|src)\s*=\s*[\x27"]([^\x27">]+)[\x27"][^>]*>|<img[^>]*\sdata-[^=>]*=\s*[\x27"]([^\x27">]*)[\x27"][^>]*>',
    caseSensitive: false,
  );

  /// 合并换行周围空白（对应原项目 indent1Regex = "\s*\n+\s*"）
  static final RegExp indent1Regex = RegExp(r'\s*\n+\s*');

  /// 移除开头空白（对应原项目 indent2Regex = "^[\n\s]+"）
  static final RegExp indent2Regex = RegExp(r'^[\n\s]+');

  /// 移除结尾空白（对应原项目 lastRegex = "[\n\s]+$"）
  static final RegExp lastRegex = RegExp(r'[\n\s]+$');

  /// 格式化HTML内容（移除多余标签、空白等）
  ///
  /// [html] HTML内容
  /// [otherRegex] 自定义标签移除正则，默认为 [otherHtmlRegex]（移除所有标签）
  static String format(String? html, [RegExp? otherRegex]) {
    if (html == null || html.isEmpty) return '';
    otherRegex ??= otherHtmlRegex;
    return html
        .replaceAll(nbspRegex, ' ')
        .replaceAll(espRegex, ' ')
        .replaceAll(noPrintRegex, '')
        .replaceAll(wrapHtmlRegex, '\n')
        .replaceAll(commentRegex, '')
        .replaceAll(otherRegex, '')
        .replaceAll(indent1Regex, '\n　　')
        .replaceAll(indent2Regex, '　　')
        .replaceAll(lastRegex, '');
  }

  /// 格式化HTML并保持图片标签（对应原项目 formatKeepImg）
  ///
  /// [html] HTML内容
  /// [redirectUrl] 重定向URL，用于解析相对路径
  ///
  /// 返回: 格式化后的HTML，保留<img>标签
  static String formatKeepImg(String? html, {String? redirectUrl}) {
    if (html == null || html.isEmpty) return '';

    final keepImgHtml = format(html, notImgHtmlRegex);

    final sb = StringBuffer();
    var appendPos = 0;
    for (final match in formatImagePattern.allMatches(keepImgHtml)) {
      var param = '';
      final group1 = match.group(1);
      final group2 = match.group(2);
      final group3 = match.group(3);

      String url;
      if (group1 != null) {
        // 带参数的 URL（{...} 格式），分离 URL 与参数
        final urlMatcher = AnalyzeUrl.paramPattern.firstMatch(group1);
        if (urlMatcher != null) {
          param = ',${group1.substring(urlMatcher.end)}';
          url = group1.substring(0, urlMatcher.start);
        } else {
          url = group1;
        }
      } else {
        url = group2 ?? group3 ?? '';
      }

      final absoluteUrl = NetworkUtils.getAbsoluteURL(
        redirectUrl ?? '',
        url,
      );

      sb
        ..write(keepImgHtml.substring(appendPos, match.start))
        ..write('<img src="$absoluteUrl$param">');
      appendPos = match.end;
    }
    if (appendPos < keepImgHtml.length) {
      sb.write(keepImgHtml.substring(appendPos));
    }
    return sb.toString();
  }

  /// 清理HTML标签，只保留文本
  static String stripTags(String? html) {
    if (html == null || html.isEmpty) return '';

    try {
      final document = html_parser.parseFragment(html);
      return (document.text ?? '').trim();
    } catch (e) {
      // 简单正则移除标签
      return html.replaceAll(RegExp(r'<[^>]*>'), '').trim();
    }
  }
}
