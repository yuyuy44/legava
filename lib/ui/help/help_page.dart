/// 帮助文档页面（对应原项目帮助文档系统）
///
/// D8 帮助文档增强：
/// - 左侧文档目录 + 右侧 Markdown 内容渲染
/// - 按文件名 / 标题 / 正文内容三维度搜索
/// - 搜索命中文档内关键词高亮
/// - 文档内二级章节大纲，点击跳转到对应小节
/// - 窄屏自动折叠为单栏（列表 ⇄ 内容）导航
library;

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/intent_help.dart';
import 'package:markdown/markdown.dart' as md;

/// 需要接管渲染的 Markdown 块级标签
///
/// 只覆盖承载正文文字的标签（段落 / 标题 / 列表项 / 引用），
/// 行内标签（em/strong/code/link）由父容器的 TextSpan 递归处理。
const List<String> _highlightTags = [
  'p',
  'h1',
  'h2',
  'h3',
  'h4',
  'h5',
  'h6',
  'li',
  'blockquote',
];

/// 文档内二级章节（大纲条目）
class _DocSection {
  const _DocSection(this.level, this.title);

  /// 标题层级（2 或 3）
  final int level;

  /// 标题文本
  final String title;
}

/// 接管块级标签渲染：关键词高亮 + 标题锚点
///
/// [flutter_markdown_plus] 的 `MarkdownElementBuilder` 是抽象类而非函数类型，
/// 因此这里继承后在 [visitElementAfterWithContext] 里把整段文字交给
/// [_HighlightTextBuilder.mark] 递归打标，并对 h2/h3 挂 [GlobalKey] 供大纲跳转。
class _SectionBuilder extends MarkdownElementBuilder {
  _SectionBuilder({required this.keyword, required this.anchorKeys});

  /// 搜索关键词（小写，空串表示不高亮）
  final String keyword;

  /// 标题文本 -> 锚点键（用于大纲跳转）
  final Map<String, GlobalKey> anchorKeys;

  @override
  bool isBlockElement() => true;

  @override
  Widget? visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final raw = _HighlightTextBuilder.of(element);
    if (raw == null) return null;
    final span = keyword.isEmpty
        ? TextSpan(text: raw)
        : _HighlightTextBuilder.mark(TextSpan(text: raw), keyword, context);
    final anchor = anchorKeys[raw];
    final text = Text.rich(span, style: preferredStyle);
    return anchor == null ? text : KeyedSubtree(key: anchor, child: text);
  }
}

/// TextSpan 关键词高亮工具
class _HighlightTextBuilder {
  const _HighlightTextBuilder._();

  /// 提取元素下所有直接文本节点
  static String? of(md.Element element) {
    final buffer = StringBuffer();
    var found = false;
    for (final child in element.children ?? const <md.Node>[]) {
      if (child is md.Text) {
        buffer.write(child.text);
        found = true;
      }
    }
    return found ? buffer.toString() : null;
  }

  /// 递归在 InlineSpan 中标记命中关键词
  static InlineSpan mark(
    InlineSpan span,
    String keyword,
    BuildContext context,
  ) {
    if (span is! TextSpan) return span;
    final children = span.children;
    if (children != null && children.isNotEmpty) {
      return TextSpan(
        style: span.style,
        children: children.map((e) => mark(e, keyword, context)).toList(),
      );
    }
    final raw = span.text;
    if (raw == null || raw.isEmpty || keyword.isEmpty) return span;

    final lowerRaw = raw.toLowerCase();
    final matches = <int>[];
    var from = 0;
    while (true) {
      final hit = lowerRaw.indexOf(keyword, from);
      if (hit < 0) break;
      matches.add(hit);
      from = hit + keyword.length;
    }
    if (matches.isEmpty) return span;

    final scheme = Theme.of(context).colorScheme;
    final highlight = TextStyle(
      backgroundColor: scheme.primaryContainer,
      color: scheme.onPrimaryContainer,
      fontWeight: FontWeight.bold,
    );
    final parts = <InlineSpan>[];
    var cursor = 0;
    for (final hit in matches) {
      if (hit > cursor) {
        parts.add(
          TextSpan(text: raw.substring(cursor, hit), style: span.style),
        );
      }
      parts.add(
        TextSpan(
          text: raw.substring(hit, hit + keyword.length),
          style: (span.style ?? const TextStyle()).merge(highlight),
        ),
      );
      cursor = hit + keyword.length;
    }
    if (cursor < raw.length) {
      parts.add(TextSpan(text: raw.substring(cursor), style: span.style));
    }
    return TextSpan(style: span.style, children: parts);
  }
}

/// 帮助文档页面
class HelpPage extends ConsumerStatefulWidget {
  const HelpPage({super.key});

  @override
  ConsumerState<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends ConsumerState<HelpPage> {
  /// 所有帮助文档文件名（无扩展名），对应 assets/web/help/md/
  static const List<String> _allHelpDocs = [
    'appHelp',
    'debugHelp',
    'dictRuleHelp',
    'ExtensionContentType',
    'httpTTSHelp',
    'jsHelp',
    'readMenuHelp',
    'regexHelp',
    'replaceRuleHelp',
    'ruleHelp',
    'SourceMBookHelp',
    'SourceMRssHelp',
    'txtTocRuleHelp',
    'webDavBookHelp',
    'webDavHelp',
    'xpathHelp',
  ];

  /// 窄屏折叠成单栏的宽度阈值
  static const double _narrowWidthThreshold = 720;

  /// 文档原始 Markdown 内容缓存（docName -> content）
  final Map<String, String> _contents = {};

  /// 文档显示标题缓存（docName -> 标题，取正文一级标题）
  final Map<String, String> _titles = {};

  /// 文档二级章节缓存（docName -> 大纲条目）
  final Map<String, List<_DocSection>> _sections = {};

  /// 当前文档的标题锚点（标题文本 -> GlobalKey）
  final Map<String, GlobalKey> _anchorKeys = {};

  /// 当前选中的文档文件名
  String? _selectedDoc;

  /// 搜索关键词（小写）
  String _keyword = '';

  /// 搜索过滤后的文档列表
  List<String> _filteredDocs = [];

  /// 是否仍在预加载文档
  bool _preloading = true;

  /// 窄屏单栏模式下当前展示的是列表还是内容
  bool _narrowShowList = true;

  @override
  void initState() {
    super.initState();
    _filteredDocs = List.from(_allHelpDocs);
    _selectedDoc = _allHelpDocs.first;
    unawaited(_preloadAll());
  }

  /// 预加载全部帮助文档，供内容搜索使用
  Future<void> _preloadAll() async {
    for (final doc in _allHelpDocs) {
      final content = await _loadDocContent(doc);
      _contents[doc] = content;
      _titles[doc] = _extractTitle(content) ?? _docDisplayName(doc);
      _sections[doc] = _extractSections(content);
    }
    if (!mounted) return;
    setState(() {
      _preloading = false;
      _applyFilter();
      _rebuildAnchors();
    });
  }

  /// 加载指定文档的 Markdown 内容
  Future<String> _loadDocContent(String docName) async {
    try {
      return await rootBundle.loadString('assets/web/help/md/$docName.md');
    } catch (_) {
      return '';
    }
  }

  /// 从 Markdown 正文提取一级标题作为显示名
  String? _extractTitle(String content) {
    for (final line in const LineSplitter().convert(content)) {
      final trimmed = line.trim();
      if (trimmed.startsWith('# ')) {
        return trimmed.substring(2).trim();
      }
    }
    return null;
  }

  /// 提取二/三级标题作为文档内大纲（跳过代码块内的 # 注释）
  static List<_DocSection> _extractSections(String content) {
    final result = <_DocSection>[];
    final seen = <String>{};
    var inFence = false;
    for (final line in const LineSplitter().convert(content)) {
      final trimmed = line.trim();
      if (trimmed.startsWith('```')) {
        inFence = !inFence;
        continue;
      }
      if (inFence) continue;
      final match = RegExp(r'^(#{2,3})\s+(.+)$').firstMatch(trimmed);
      if (match == null) continue;
      final title = match.group(2)!.trim();
      if (title.isEmpty || !seen.add(title)) continue;
      result.add(_DocSection(match.group(1)!.length, title));
    }
    return result;
  }

  /// 当前文档的二级章节大纲
  List<_DocSection> get _currentSections =>
      _selectedDoc == null ? const [] : (_sections[_selectedDoc] ?? const []);

  /// 滚动到指定章节
  ///
  /// 首次点击时锚点可能还没挂载（MarkdownBody 懒构建），此时直接跳过。
  void _scrollToSection(_DocSection section) {
    final anchor = _anchorKeys[section.title];
    final anchorContext = anchor?.currentContext;
    if (anchorContext == null) return;
    unawaited(
      Scrollable.ensureVisible(
        anchorContext,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
        alignment: 0,
      ),
    );
  }

  /// 关键词变化后重新过滤文档列表
  void _onKeywordChanged(String keyword) {
    setState(() {
      _keyword = keyword.trim().toLowerCase();
      _applyFilter();
    });
  }

  /// 依据当前关键词过滤文档列表
  ///
  /// 三个维度依次匹配：文件名、文档标题、文档正文。
  void _applyFilter() {
    if (_keyword.isEmpty) {
      _filteredDocs = List.from(_allHelpDocs);
    } else {
      _filteredDocs = _allHelpDocs.where((doc) {
        if (doc.toLowerCase().contains(_keyword)) return true;
        if ((_titles[doc] ?? '').toLowerCase().contains(_keyword)) return true;
        return (_contents[doc] ?? '').toLowerCase().contains(_keyword);
      }).toList();
    }
    // 当前选中文档被过滤掉时，自动切到第一个命中文档
    if (_selectedDoc != null && !_filteredDocs.contains(_selectedDoc)) {
      _selectedDoc = _filteredDocs.isEmpty ? null : _filteredDocs.first;
      _rebuildAnchors();
    }
  }

  /// 选择文档（窄屏下自动切到内容页）
  void _selectDoc(String doc) {
    setState(() {
      _selectedDoc = doc;
      _narrowShowList = false;
      _rebuildAnchors();
    });
  }

  /// 为当前文档的章节重建锚点键
  void _rebuildAnchors() {
    _anchorKeys.clear();
    for (final section in _currentSections) {
      _anchorKeys.putIfAbsent(section.title, GlobalKey.new);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < _narrowWidthThreshold;
        return Scaffold(
          appBar: AppBar(
            title: Text('help_docs'.getString(context)),
            leading: isNarrow && !_narrowShowList
                ? IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => setState(() => _narrowShowList = true),
                  )
                : null,
            actions: [
              if (isNarrow && _narrowShowList)
                IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () => _showSearchDialog(context),
                )
              else if (_currentSections.isNotEmpty)
                Builder(
                  builder: (scaffoldContext) => IconButton(
                    icon: const Icon(Icons.format_list_bulleted),
                    tooltip: 'doc_outline'.getString(context),
                    onPressed: () =>
                        Scaffold.of(scaffoldContext).openEndDrawer(),
                  ),
                ),
            ],
          ),
          endDrawer: _buildOutlineDrawer(),
          body: isNarrow ? _buildNarrowBody() : _buildWideBody(),
        );
      },
    );
  }

  /// 文档内二级章节大纲抽屉
  Widget _buildOutlineDrawer() {
    final sections = _currentSections;
    return Drawer(
      child: ListView.builder(
        itemCount: sections.isEmpty ? 1 : sections.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
              child: Text(
                'doc_outline'.getString(context),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            );
          }
          if (sections.isEmpty) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text('no_sections'.getString(context)),
            );
          }
          final section = sections[index - 1];
          return ListTile(
            dense: true,
            contentPadding: EdgeInsets.only(
              left: section.level == 3 ? 32 : 16,
              right: 8,
            ),
            title: Text(section.title, style: const TextStyle(fontSize: 14)),
            onTap: () {
              Navigator.of(context).pop();
              _scrollToSection(section);
            },
          );
        },
      ),
    );
  }

  /// 宽屏：左目录 + 右内容
  Widget _buildWideBody() {
    return Row(
      children: [
        SizedBox(width: 280, child: _buildDocList()),
        const VerticalDivider(width: 1),
        Expanded(child: _buildDocContent()),
      ],
    );
  }

  /// 窄屏：单栏展示
  Widget _buildNarrowBody() {
    return _narrowShowList ? _buildDocList() : _buildDocContent();
  }

  /// 左侧文档目录
  Widget _buildDocList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'search_docs_hint'.getString(context),
              prefixIcon: const Icon(Icons.search, size: 18),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            onChanged: _onKeywordChanged,
          ),
        ),
        Expanded(
          child: _preloading
              ? const Center(child: CircularProgressIndicator())
              : _filteredDocs.isEmpty
              ? Center(
                  child: Text(
                    'no_docs_found'.getString(context),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  itemCount: _filteredDocs.length,
                  itemBuilder: (context, index) {
                    final doc = _filteredDocs[index];
                    final isSelected = _selectedDoc == doc;
                    return ListTile(
                      selected: isSelected,
                      title: Text(
                        _titles[doc] ?? _docDisplayName(doc),
                        style: TextStyle(
                          fontWeight: isSelected
                              ? FontWeight.bold
                              : FontWeight.normal,
                          color: isSelected
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                      ),
                      onTap: () => _selectDoc(doc),
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// 右侧文档内容
  Widget _buildDocContent() {
    final doc = _selectedDoc;
    if (doc == null) {
      return EmptyView(text: 'select_doc'.getString(context));
    }
    final content = _contents[doc];
    if (content == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (content.isEmpty) {
      return Center(
        child: Text(
          'load_failed'.getString(context),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            _titles[doc] ?? _docDisplayName(doc),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: MarkdownBody(
            data: content,
            styleSheet: _buildStyleSheet(context),
            builders: {
              for (final tag in _highlightTags)
                tag: _SectionBuilder(
                  keyword: _keyword,
                  anchorKeys: _anchorKeys,
                ),
            },
            onTapLink: (text, href, title) {
              if (href != null) {
                unawaited(IntentHelp.openBrowser(href));
              }
            },
            selectable: true,
          ),
        ),
      ],
    );
  }

  /// Markdown 排版样式
  MarkdownStyleSheet _buildStyleSheet(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MarkdownStyleSheet(
      p: TextStyle(fontSize: 15, color: scheme.onSurfaceVariant, height: 1.7),
      h1: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
      ),
      h2: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
      ),
      h3: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: scheme.onSurface,
      ),
      h4: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.bold,
        color: scheme.onSurfaceVariant,
      ),
      h5: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.bold,
        color: scheme.onSurfaceVariant,
      ),
      h6: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.bold,
        color: scheme.onSurfaceVariant,
      ),
      code: TextStyle(
        fontSize: 13,
        fontFamily: 'monospace',
        backgroundColor: scheme.surfaceContainerHighest,
      ),
      blockquote: TextStyle(
        fontSize: 14,
        color: scheme.onSurfaceVariant,
        fontStyle: FontStyle.italic,
      ),
      listBullet: TextStyle(
        fontSize: 14,
        color: scheme.onSurfaceVariant,
        height: 1.5,
      ),
    );
  }

  /// 显示搜索对话框（窄屏下用于在目录页直接输入关键词）
  Future<void> _showSearchDialog(BuildContext context) async {
    final controller = TextEditingController(text: _keyword);
    await showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('search_docs'.getString(context)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'search_docs_hint'.getString(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              _onKeywordChanged(controller.text);
              Navigator.pop(dialogContext);
            },
            child: Text('ok'.getString(context)),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  /// 兜底显示名：把驼峰/下划线分隔的文件名转成可读标题
  String _docDisplayName(String docName) {
    final name = docName
        .replaceAll(RegExp(r'(?<=[a-z])(?=[A-Z])'), ' ')
        .replaceAll('_', ' ')
        .replaceAll('-', ' ');
    if (name.isEmpty) return docName;
    return name[0].toUpperCase() + name.substring(1);
  }
}
