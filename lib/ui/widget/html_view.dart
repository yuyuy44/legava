/// HTML 片段渲染 - 对应原项目 `<usehtml>` 简介的 Spannable 渲染
///
/// 只覆盖书源简介/动态内容常见的十来种标签，基于项目已有的
/// `package:html`（DOM 解析）把节点转成 Flutter Widget，不引入额外渲染库：
/// 块级（p/div/h1-h6/blockquote/li）→ 独立段落；行内（b/strong/i/em/u/s/code/a）
/// → TextSpan；img → 图片组件（支持相对地址）。
library;

import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// HTML 渲染器
class HtmlView extends StatelessWidget {
  /// 原始 HTML
  final String data;

  /// 文本基准样式
  final TextStyle? style;

  /// 正文颜色
  final Color? textColor;

  /// 链接点击回调
  final void Function(String url)? onTapLink;

  /// 图片长按回调（对应原项目 PhotoDialog）
  final void Function(String url)? onLongPressImage;

  /// 相对地址解析基准（一般传书籍 URL，用于补全相对图片地址）
  final String? baseUrl;

  /// 图片最大宽度（null 表示撑满可用宽度）
  final double? imageMaxWidth;

  const HtmlView({
    super.key,
    required this.data,
    this.style,
    this.textColor,
    this.onTapLink,
    this.onLongPressImage,
    this.baseUrl,
    this.imageMaxWidth,
  });

  @override
  Widget build(BuildContext context) {
    final blocks = HtmlRenderer.render(
      data: data,
      style: style,
      textColor: textColor,
      onTapLink: onTapLink,
      onLongPressImage: onLongPressImage,
      baseUrl: baseUrl,
      imageMaxWidth: imageMaxWidth,
    );
    if (blocks.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: blocks,
    );
  }
}

/// HTML → Widget 转换（纯函数式，便于单测）
class HtmlRenderer {
  const HtmlRenderer._();

  /// 把 HTML 转成若干块级 Widget
  static List<Widget> render({
    required String data,
    TextStyle? style,
    Color? textColor,
    void Function(String url)? onTapLink,
    void Function(String url)? onLongPressImage,
    String? baseUrl,
    double? imageMaxWidth,
  }) {
    if (data.trim().isEmpty) return const [];
    dom.Document document;
    try {
      document = html_parser.parse(data);
    } catch (_) {
      // 解析失败：退化为纯文本（不抛给 UI）
      return [Text(data, style: style)];
    }
    final body = document.body;
    if (body == null) return const [];

    final blocks = _buildBlocks(
      body.nodes,
      baseStyle: style ?? const TextStyle(fontSize: 14, height: 1.6),
      textColor: textColor,
      onTapLink: onTapLink,
      onLongPressImage: onLongPressImage,
      baseUrl: baseUrl,
      imageMaxWidth: imageMaxWidth,
    );
    return blocks;
  }

  static List<Widget> _buildBlocks(
    List<dom.Node> nodes, {
    required TextStyle baseStyle,
    Color? textColor,
    void Function(String url)? onTapLink,
    void Function(String url)? onLongPressImage,
    String? baseUrl,
    double? imageMaxWidth,
  }) {
    final blocks = <Widget>[];
    final buffer = <InlineSpan>[];

    void flush() {
      if (buffer.isEmpty) return;
      final spans = List<InlineSpan>.from(buffer);
      buffer.clear();
      blocks.add(Text.rich(TextSpan(children: spans), style: baseStyle));
    }

    for (final node in nodes) {
      if (node is dom.Text) {
        final text = _normalizeWhitespace(node.text);
        if (text.isNotEmpty) {
          buffer.add(TextSpan(text: text, style: baseStyle));
        }
        continue;
      }
      if (node is! dom.Element) continue;

      final tag = node.localName ?? '';
      if (_inlineTags.contains(tag)) {
        buffer.add(
          _inlineSpan(node, baseStyle: baseStyle, onTapLink: onTapLink),
        );
        continue;
      }

      // 块级：先结束当前行内行，再单独成块
      flush();
      switch (tag) {
        case 'br':
          blocks.add(const SizedBox(height: 6));
        case 'hr':
          blocks.add(const Divider(height: 12));
        case 'img':
          final image = _buildImage(
            node,
            baseUrl: baseUrl,
            imageMaxWidth: imageMaxWidth,
            onTapLink: onTapLink,
            onLongPressImage: onLongPressImage,
          );
          if (image != null) blocks.add(image);
        case 'h1':
        case 'h2':
        case 'h3':
        case 'h4':
        case 'h5':
        case 'h6':
          blocks.add(
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 2),
              child: Text.rich(
                TextSpan(
                  children: _collectInline(
                    node.nodes,
                    baseStyle: _headingStyle(tag, baseStyle, textColor),
                    onTapLink: onTapLink,
                  ),
                ),
                style: _headingStyle(tag, baseStyle, textColor),
              ),
            ),
          );
        case 'blockquote':
          blocks.add(
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 2, bottom: 2),
              child: Container(
                padding: const EdgeInsets.only(left: 8),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: (textColor ?? Colors.grey).withValues(alpha: 0.3),
                      width: 3,
                    ),
                  ),
                ),
                child: Text.rich(
                  TextSpan(
                    children: _collectInline(
                      node.nodes,
                      baseStyle: baseStyle.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                      onTapLink: onTapLink,
                    ),
                  ),
                  style: baseStyle.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            ),
          );
        case 'ul':
        case 'ol':
          var index = 0;
          for (final item in node.children.where((e) => e.localName == 'li')) {
            index++;
            final marker = tag == 'ol' ? '$index. ' : '• ';
            blocks.add(
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 1, bottom: 1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(marker, style: baseStyle),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          children: _collectInline(
                            item.nodes,
                            baseStyle: baseStyle,
                            onTapLink: onTapLink,
                          ),
                        ),
                        style: baseStyle,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
        case 'table':
        case 'tbody':
        case 'thead':
        case 'tr':
          // 表格按行渲染成「单元格 · 单元格」文本行，避免整块丢失。
          // 解析器会自动补 tbody，故用 querySelectorAll 取全部行。
          for (final row in node.querySelectorAll('tr')) {
            final cells = row.children
                .where((e) => e.localName == 'td' || e.localName == 'th')
                .map((e) => e.text.trim())
                .where((t) => t.isNotEmpty)
                .join(' · ');
            if (cells.isNotEmpty) {
              blocks.add(
                Padding(
                  padding: const EdgeInsets.only(top: 1, bottom: 1),
                  child: Text(cells, style: baseStyle),
                ),
              );
            }
          }
        default:
          // p / div / section / span 等：内容可能含块级子节点，递归展开
          final hasBlockChild = node.nodes.any(
            (child) =>
                child is dom.Element &&
                (child.localName == 'p' ||
                    child.localName == 'div' ||
                    child.localName == 'img' ||
                    child.localName == 'ul' ||
                    child.localName == 'ol'),
          );
          if (hasBlockChild) {
            blocks.addAll(
              _buildBlocks(
                node.nodes,
                baseStyle: baseStyle,
                textColor: textColor,
                onTapLink: onTapLink,
                onLongPressImage: onLongPressImage,
                baseUrl: baseUrl,
                imageMaxWidth: imageMaxWidth,
              ),
            );
          } else {
            final spans = _collectInline(
              node.nodes,
              baseStyle: baseStyle,
              onTapLink: onTapLink,
            );
            if (spans.isNotEmpty) {
              blocks.add(
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text.rich(TextSpan(children: spans), style: baseStyle),
                ),
              );
            }
          }
      }
    }
    flush();
    return blocks;
  }

  /// 收集行内 Span（递归，忽略嵌套块级标签）
  static List<InlineSpan> _collectInline(
    List<dom.Node> nodes, {
    required TextStyle baseStyle,
    void Function(String url)? onTapLink,
  }) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      if (node is dom.Text) {
        final text = _normalizeWhitespace(node.text);
        if (text.isNotEmpty) spans.add(TextSpan(text: text, style: baseStyle));
        continue;
      }
      if (node is! dom.Element) continue;
      final tag = node.localName ?? '';
      if (tag == 'br') {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }
      if (_inlineTags.contains(tag)) {
        spans.add(
          _inlineSpan(node, baseStyle: baseStyle, onTapLink: onTapLink),
        );
      } else {
        // 未识别的行内容器（span/font/small 等）：保留其文本
        spans.addAll(
          _collectInline(
            node.nodes,
            baseStyle: _styleForTag(tag, node, baseStyle),
            onTapLink: onTapLink,
          ),
        );
      }
    }
    return spans;
  }

  /// 单个行内元素 → TextSpan
  static InlineSpan _inlineSpan(
    dom.Element element, {
    required TextStyle baseStyle,
    void Function(String url)? onTapLink,
  }) {
    final tag = element.localName ?? '';
    final style = _styleForTag(tag, element, baseStyle);

    if (tag == 'button') {
      // 对齐 TextViewTagHandler：按钮文本格式为「名称@onclick:JS」。
      // 这里编码成伪 href，由调用方 onTapLink 统一分发，避免新增 API。
      final raw = element.text.trim();
      const marker = '@onclick:';
      final index = raw.indexOf(marker);
      final name = index >= 0 ? raw.substring(0, index).trim() : raw;
      final click = index >= 0 ? raw.substring(index + marker.length).trim() : '';
      if (click.isEmpty || onTapLink == null) {
        return TextSpan(text: name, style: style);
      }
      final payload =
          'legado-button:${Uri.encodeComponent(name)}|${Uri.encodeComponent(click)}';
      return TextSpan(
        text: name,
        style: style.copyWith(
          color: Colors.blue,
          decoration: TextDecoration.underline,
        ),
        recognizer: TapGestureRecognizer()..onTap = () => onTapLink(payload),
      );
    }

    if (tag == 'a') {
      final href = element.attributes['href']?.trim() ?? '';
      final children = _collectInline(
        element.nodes,
        baseStyle: style,
        onTapLink: onTapLink,
      );
      return TextSpan(
        children: children,
        style: style,
        recognizer: (href.isEmpty || onTapLink == null)
            ? null
            : (TapGestureRecognizer()..onTap = () => onTapLink(href)),
      );
    }

    return TextSpan(
      children: _collectInline(
        element.nodes,
        baseStyle: style,
        onTapLink: onTapLink,
      ),
      style: style,
    );
  }

  /// 标签对应的样式叠加
  static TextStyle _styleForTag(
    String tag,
    dom.Element element,
    TextStyle base,
  ) {
    switch (tag) {
      case 'b':
      case 'strong':
        return base.copyWith(fontWeight: FontWeight.bold);
      case 'i':
      case 'em':
        return base.copyWith(fontStyle: FontStyle.italic);
      case 'u':
        return base.copyWith(decoration: TextDecoration.underline);
      case 's':
      case 'strike':
      case 'del':
        return base.copyWith(decoration: TextDecoration.lineThrough);
      case 'code':
        return base.copyWith(fontFamily: 'monospace');
      case 'small':
        return base.copyWith(fontSize: (base.fontSize ?? 14) * 0.85);
      case 'big':
        return base.copyWith(fontSize: (base.fontSize ?? 14) * 1.15);
      case 'a':
        return base.copyWith(
          color: const Color(0xFF2F6FED),
          decoration: TextDecoration.underline,
        );
      case 'strong ':
        return base;
      default:
        // 支持有限的 font color/size 属性
        final colorAttr = element.attributes['color'];
        final sizeAttr = element.attributes['size'];
        var result = base;
        if (colorAttr != null) {
          final parsed = _parseColor(colorAttr);
          if (parsed != null) result = result.copyWith(color: parsed);
        }
        if (sizeAttr != null) {
          final size = double.tryParse(sizeAttr);
          if (size != null && size > 0) {
            result = result.copyWith(fontSize: size);
          }
        }
        return result;
    }
  }

  static TextStyle _headingStyle(String tag, TextStyle base, Color? textColor) {
    final factor = switch (tag) {
      'h1' => 1.5,
      'h2' => 1.35,
      'h3' => 1.2,
      'h4' => 1.1,
      _ => 1.0,
    };
    return base.copyWith(
      fontSize: (base.fontSize ?? 14) * factor,
      fontWeight: FontWeight.bold,
      color: textColor ?? base.color,
      height: 1.4,
    );
  }

  /// 构建图片组件（支持相对地址）
  static Widget? _buildImage(
    dom.Element element, {
    String? baseUrl,
    double? imageMaxWidth,
    void Function(String url)? onTapLink,
    void Function(String url)? onLongPressImage,
  }) {
    var raw = element.attributes['src']?.trim() ?? '';
    if (raw.isEmpty) return null;

    // 上游支持图片 URL 后缀参数：src="https://x/a.jpg,{\"click\":\"JS\"}"
    var click = '';
    final optionStart = raw.lastIndexOf(',{');
    if (optionStart > 0) {
      try {
        final options = jsonDecode(raw.substring(optionStart + 1));
        if (options is Map) {
          click = options['click']?.toString() ?? '';
        }
        raw = raw.substring(0, optionStart).trim();
      } catch (_) {
        // 参数非法时按普通 URL 处理
      }
    }

    final url = resolveUrl(raw, baseUrl);
    if (url == null) return null;
    Widget image = Image.network(
      url,
      width: imageMaxWidth,
      fit: BoxFit.fitWidth,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : const SizedBox(height: 48),
    );
    if ((click.isNotEmpty && onTapLink != null) || onLongPressImage != null) {
      image = GestureDetector(
        onTap: click.isNotEmpty && onTapLink != null
            ? () => onTapLink(
                'legado-button:${Uri.encodeComponent('图片')}|${Uri.encodeComponent(click)}',
              )
            : null,
        onLongPress: onLongPressImage == null ? null : () => onLongPressImage(url),
        child: image,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: image,
      ),
    );
  }

  /// 相对地址补全（//a/b、/a/b、a/b）
  static String? resolveUrl(String url, String? baseUrl) {
    if (url.isEmpty) return null;
    if (url.startsWith('data:')) return null;
    if (url.startsWith('http://') || url.startsWith('https://')) return url;
    if (baseUrl == null || baseUrl.isEmpty) {
      return url.startsWith('//') ? 'https:$url' : null;
    }
    try {
      final base = Uri.parse(baseUrl);
      if (url.startsWith('//')) return '${base.scheme}:$url';
      return base.resolve(url).toString();
    } catch (_) {
      return null;
    }
  }

  /// 折叠空白（HTML 中连续空白视为一个空格）
  static String _normalizeWhitespace(String text) {
    var value = text.replaceAll('\r', '').replaceAll('\t', ' ');
    value = value.replaceAll(RegExp(r'\n+'), ' ');
    value = value.replaceAll(RegExp(r'[ ]{2,}'), ' ');
    return value;
  }

  /// #RRGGBB / #RGB / 颜色名（仅少量常用）
  static Color? _parseColor(String value) {
    final text = value.trim().toLowerCase();
    if (text.startsWith('#')) {
      final hex = text.substring(1);
      if (hex.length == 6) {
        return Color(int.parse('FF$hex', radix: 16));
      }
      if (hex.length == 3) {
        final r = hex[0] * 2, g = hex[1] * 2, b = hex[2] * 2;
        return Color(int.parse('FF$r$g$b', radix: 16));
      }
      return null;
    }
    return _namedColors[text];
  }

  static const Map<String, Color> _namedColors = {
    'red': Color(0xFFE53935),
    'green': Color(0xFF43A047),
    'blue': Color(0xFF1E88E5),
    'gray': Color(0xFF757575),
    'grey': Color(0xFF757575),
    'black': Color(0xFF000000),
  };

  /// 行内标签集合
  static const Set<String> _inlineTags = {
    'a',
    // 上游 <usehtml> 用 <button>名称@onclick:JS</button> 定义可点击按钮
    'button',
    'b',
    'strong',
    'i',
    'em',
    'u',
    's',
    'strike',
    'del',
    'code',
    'small',
    'big',
    'span',
    'font',
  };
}
