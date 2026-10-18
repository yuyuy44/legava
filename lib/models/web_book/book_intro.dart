/// 书籍简介内容类型识别 - 对应原项目 BookInfo.kt / BookInfoActivity.showBookIntro
///
/// 书源可返回带前缀的简介，由应用选择渲染方式：
/// - `<usehtml>…</usehtml>`：HTML 片段，按富文本渲染
/// - `<useweb>…</useweb>`：HTML 片段，用 WebView 渲染（脚本/样式更完整）
/// - `<md>…</md>`：Markdown 文本
///
/// 前缀不完整（缺少闭合标签）时按上游行为**原样展示纯文本**，
/// 避免把半截 HTML 当富文本渲染成空白。
library;

/// 简介渲染类型
enum BookIntroKind {
  /// 纯文本（含默认无前缀）
  plain,

  /// HTML 片段（usehtml）
  html,

  /// WebView 渲染（useweb）
  web,

  /// Markdown（md）
  markdown,
}

/// 简介解析结果
class BookIntro {
  /// 渲染类型
  final BookIntroKind kind;

  /// 实际内容（已剥离前缀标签；plain 时与原文本一致）
  final String content;

  const BookIntro({required this.kind, required this.content});

  /// 是否为富文本（需要 WebView / Markdown 渲染）
  bool get isRichText => kind != BookIntroKind.plain;

  /// 是否支持折叠（对应上游：useweb 走 WebView，不参与折叠）
  bool get collapsible => kind != BookIntroKind.web;

  /// 是否为带前缀的简介（对应上游 `introTrimS.startsWith(...)` 判断）
  static bool hasPrefix(String intro) {
    final trimmed = intro.trimLeft();
    return trimmed.startsWith('<usehtml>') ||
        trimmed.startsWith('<useweb>') ||
        trimmed.startsWith('<md>');
  }

  /// 解析简介
  ///
  /// 规则与上游一致：
  /// - 前缀匹配且存在闭合标签 → 取标签之间的内容；
  /// - 前缀匹配但无闭合标签 → 按纯文本原样返回（避免误渲染）。
  static BookIntro parse(String? intro) {
    final text = intro ?? '';
    if (text.isEmpty) return const BookIntro(kind: BookIntroKind.plain, content: '');

    final trimmed = text.trimLeft();
    final prefixes = <String, BookIntroKind>{
      '<usehtml>': BookIntroKind.html,
      '<useweb>': BookIntroKind.web,
      '<md>': BookIntroKind.markdown,
    };

    for (final entry in prefixes.entries) {
      final open = entry.key;
      if (!trimmed.startsWith(open)) continue;
      // 对应上游 intro.lastIndexOf("<")：末尾闭合标签的起始位置
      final closeIndex = trimmed.lastIndexOf('<');
      if (closeIndex <= open.length - 1) {
        // 只有前缀没有闭合标签：原样展示
        return BookIntro(kind: BookIntroKind.plain, content: text);
      }
      final body = trimmed.substring(open.length, closeIndex).trim();
      if (body.isEmpty) {
        return BookIntro(kind: BookIntroKind.plain, content: text);
      }
      return BookIntro(kind: entry.value, content: body);
    }

    return BookIntro(kind: BookIntroKind.plain, content: text);
  }
}
