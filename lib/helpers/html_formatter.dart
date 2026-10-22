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
  /// 支持 4 种匹配模式：
  /// 1. 带参数的 URL（{...} 格式）—— group(1)
  /// 2. `data-src` / `data-original` / `data-srcset` —— group(2)（懒加载原图优先）
  /// 3. 双引号 `src` —— group(3)
  /// 4. 其它 `data-*` 或单引号 `src` —— group(4)
  static final RegExp formatImagePattern = RegExp(
    '''<img[^>]*\\ssrc\\s*=\\s*['"]([^'"{>]*\\{(?:[^{}]|\\{[^}>]+\\}+)\\})['"][^>]*>|<img[^>]*\\sdata-(?:src|original|srcset)\\s*=\\s*['"]([^'">]+)['"][^>]*>|<img[^>]*\\ssrc\\s*=\\s*"([^">]+)"[^>]*>|<img[^>]*\\s(?:data-[^=>]*|src)=\\s*['"]([^'">]*)['"][^>]*>''',
    caseSensitive: false,
  );

  /// 合并换行周围空白（对应原项目 indent1Regex = "\s*\n+\s*"）
  static final RegExp indent1Regex = RegExp(r'\s*\n+\s*');

  /// 移除开头空白（对应原项目 indent2Regex = "^[\n\s]+"）
  static final RegExp indent2Regex = RegExp(r'^[\n\s]+');

  /// 移除结尾空白（对应原项目 lastRegex = "[\n\s]+$"）
  static final RegExp lastRegex = RegExp(r'[\n\s]+$');

  /// 字面量转义换行还原（对应原项目 normalizeEscapedLineBreaks）
  ///
  /// 源把正文 JSON 化后返回时，换行是字面量 `\n` 而不是真换行；
  /// 不还原整章会变成一整段。
  static String normalizeEscapedLineBreaks(String text) {
    return text
        .replaceAll(r'\r\n', '\n')
        .replaceAll(r'\n', '\n')
        .replaceAll(r'\r', '\n');
  }

  /// 格式化HTML内容（移除多余标签、空白等）
  ///
  /// [html] HTML内容
  /// [otherRegex] 自定义标签移除正则，默认为 [otherHtmlRegex]（移除所有标签）
  static String format(String? html, [RegExp? otherRegex]) {
    return _formatText(html, otherRegex ?? otherHtmlRegex, '　　');
  }

  /// 格式化简介（对应原项目 formatIntro：不补段首缩进）
  static String formatIntro(String? html) {
    return _formatText(html, otherHtmlRegex, '');
  }

  static String _formatText(
    String? html,
    RegExp otherRegex,
    String paragraphIndent,
  ) {
    if (html == null || html.isEmpty) return '';
    return normalizeEscapedLineBreaks(html)
        .replaceAll(nbspRegex, ' ')
        .replaceAll(espRegex, ' ')
        .replaceAll(noPrintRegex, '')
        .replaceAll(wrapHtmlRegex, '\n')
        .replaceAll(commentRegex, '')
        .replaceAll(otherRegex, '')
        .replaceAll(indent1Regex, '\n$paragraphIndent')
        .replaceAll(indent2Regex, paragraphIndent)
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
      final group4 = match.group(4);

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
        // 对齐上游优先级：data-src/original/srcset → src → 其它 data-*
        url = group2 ?? group3 ?? group4 ?? '';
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
