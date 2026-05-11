/// HTML格式化工具类
///
/// 用于清理和格式化HTML内容
library;

import 'package:html/parser.dart' as html_parser;
import '../utils/network_utils.dart'; // NetworkUtils

class HtmlFormatter {
  /// 格式化HTML内容（移除多余标签、空白等）
  static String format(String? html) {
    if (html == null || html.isEmpty) return '';

    try {
      // 解析HTML
      final document = html_parser.parseFragment(html);

      // 移除script和style标签
      document.querySelectorAll('script').forEach((e) => e.remove());
      document.querySelectorAll('style').forEach((e) => e.remove());

      // 获取文本并清理空白
      String text = document.text ?? '';

      // 移除多余空白
      text = text.replaceAll(RegExp(r'\s+'), ' ').trim();

      return text;
    } catch (e) {
      // 如果解析失败，返回原始文本
      return html.trim();
    }
  }

  /// 格式化HTML并保持图片标签（对应原项目 formatKeepImg）
  ///
  /// [html] HTML内容
  /// [redirectUrl] 重定向URL，用于解析相对路径
  ///
  /// 返回: 格式化后的HTML，保留<img>标签
  static String formatKeepImg(String? html, {String? redirectUrl}) {
    if (html == null || html.isEmpty) return '';

    try {
      // 第一步：格式化HTML，移除不需要的标签但保留img
      String formatted = _formatNotImg(html);

      // 第二步：处理图片URL，转换为绝对路径
      final imgPattern = RegExp(
        r'<img[^>]*src=["\x27]?([^"\x27>\s,]+)["\x27]?[^>]*>',
        caseSensitive: false,
      );

      final result = StringBuffer();
      int lastEnd = 0;

      for (final match in imgPattern.allMatches(formatted)) {
        // 添加匹配前的文本
        result.write(formatted.substring(lastEnd, match.start));

        // 提取图片URL
        String imgUrl = match.group(1) ?? '';

        // 处理URL参数（对应原项目的 paramPattern）
        String param = '';
        final paramMatch = RegExp(r',\s*(?=\{)').firstMatch(imgUrl);
        if (paramMatch != null) {
          param = ',${imgUrl.substring(paramMatch.end)}';
          imgUrl = imgUrl.substring(0, paramMatch.start);
        }

        // 转换为绝对URL
        String absoluteUrl = NetworkUtils.getAbsoluteURL(
          redirectUrl ?? '',
          imgUrl,
        );

        // 构建新的img标签
        result.write('<img src="$absoluteUrl$param">');

        lastEnd = match.end;
      }

      // 添加剩余文本
      if (lastEnd < formatted.length) {
        result.write(formatted.substring(lastEnd));
      }

      return result.toString();
    } catch (e) {
      // 如果处理失败，返回原始HTML
      return html;
    }
  }

  /// 格式化HTML但不包含图片（内部方法）
  static String _formatNotImg(String html) {
    try {
      final document = html_parser.parseFragment(html);

      // 移除script和style标签
      document.querySelectorAll('script').forEach((e) => e.remove());
      document.querySelectorAll('style').forEach((e) => e.remove());

      // 获取HTML字符串
      return document.outerHtml;
    } catch (e) {
      return html;
    }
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
