/// 浏览器主页（二级页面）
///
/// 由订阅源界面的「浏览器」入口进入。页面包含搜索区域（地址栏）与网址收藏，
/// 搜索框位置可在设置中调整为顶部或底部。
library;

import 'dart:async';
import 'dart:convert' show utf8;

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:legava/helpers/browser/search_suggestion_parser.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:keyboard_actions/keyboard_actions.dart';
import 'package:legava/ui/browser/browser_page.dart';
import 'package:legava/ui/widget/history_toggle.dart';
import 'package:legava/ui/widget/keyboard/keyboard_shortcut_bar.dart';
import 'package:legava/utils/app_charset.dart';
import 'package:legava/utils/app_i18n.dart';

/// 地址栏候选项
class _SuggestionItem {
  const _SuggestionItem({
    required this.value,
    required this.label,
    this.isHistory = false,
  });

  /// 点击候选项后填入输入框/执行搜索的文本
  final String value;

  /// 列表中显示的文本
  final String label;

  final bool isHistory;
}

/// 浏览器主页
class BrowserHomePage extends StatefulWidget {
  const BrowserHomePage({super.key});

  @override
  State<BrowserHomePage> createState() => _BrowserHomePageState();
}

class _BrowserHomePageState extends State<BrowserHomePage> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 网址收藏
  List<Map<String, String>> _bookmarks = [];

  /// 搜索/地址栏历史
  List<String> _searchHistory = [];

  /// 搜索框位置（top / bottom）
  late String _searchBarPosition;

  /// 搜索引擎建议（自定义接口 + 内置接口解析）
  final ValueNotifier<List<_SuggestionItem>> _suggestions =
      ValueNotifier<List<_SuggestionItem>>(const []);
  Timer? _suggestionDebounce;
  int _suggestionGeneration = 0;

  /// 搜索引擎显示名
  static const Map<String, String> _engineNames = {
    'baidu': '百度',
    'bing': 'Bing',
    'google': 'Google',
    'duckduckgo': 'DuckDuckGo',
    'sogou': '搜狗',
    'so360': '360',
  };

  static String _engineName(String key) => _engineNames[key] ?? key;

  @override
  void initState() {
    super.initState();
    _searchBarPosition = AppConfig.instance.browserSearchBarPosition;
    _bookmarks = AppConfig.instance.browserBookmarks;
    _searchHistory = AppConfig.instance.browserSearchHistory;
    _searchController.addListener(_onInputChanged);
  }

  @override
  void dispose() {
    _suggestionDebounce?.cancel();
    _searchController.removeListener(_onInputChanged);
    _suggestions.dispose();
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    _suggestionDebounce?.cancel();
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      _suggestions.value = const [];
      return;
    }

    // 真实浏览器会显示“当前输入项 + 搜索该项 + 历史匹配”；
    // 搜索引擎建议属于异步补充，网络失败也不能让候选区只有一条。
    final local = <_SuggestionItem>[
      _SuggestionItem(value: query, label: query),
    ];
    if (AppConfig.instance.showSearchHistory) {
      for (final item in _searchHistory) {
        if (item != query && item.toLowerCase().contains(query.toLowerCase())) {
          local.add(_SuggestionItem(value: item, label: item, isHistory: true));
        }
      }
    }
    _suggestions.value = local.take(8).toList();

    // URL 输入不需要搜索引擎关键词建议；历史/当前输入项已显示。
    if (_looksLikeUrl(query) || !AppConfig.instance.browserSearchSuggestions) {
      return;
    }
    final generation = ++_suggestionGeneration;
    _suggestionDebounce = Timer(const Duration(milliseconds: 250), () {
      unawaited(_loadEngineSuggestions(query, generation));
    });
  }

  Future<void> _loadEngineSuggestions(String query, int generation) async {
    final template = AppConfig.instance.searchSuggestionUrl;
    final uri = Uri.parse(
      AppI18n.format(template, [Uri.encodeComponent(query)]),
    );
    if (!uri.isAbsolute || (uri.scheme != 'http' && uri.scheme != 'https')) {
      return;
    }
    try {
      final response = await http
          .get(uri, headers: {'User-Agent': AppConfig.instance.userAgent})
          .timeout(const Duration(seconds: 4));
      if (!mounted || generation != _suggestionGeneration) return;
      if (response.statusCode != 200) return;

      final contentType = response.headers['content-type'] ?? '';
      final charset = RegExp(
        r'charset\s*=\s*([A-Za-z0-9_-]+)',
        caseSensitive: false,
      ).firstMatch(contentType)?.group(1);
      final encoding = AppCharset.getByName(charset, utf8) ?? utf8;
      final body = encoding.decode(response.bodyBytes);

      final parsed = SearchSuggestionParser.parse(body);
      final merged = <_SuggestionItem>[..._suggestions.value];
      for (final item in parsed) {
        if (item == query ||
            merged.any((candidate) => candidate.value == item)) {
          continue;
        }
        merged.add(_SuggestionItem(value: item, label: item));
      }
      _suggestions.value = merged.take(8).toList();
    } catch (_) {
      // 建议属于增强能力：接口失败时静默保留历史建议，不影响正常访问。
    }
  }

  /// 判断输入是否为网址/域名（而非搜索关键词）
  static bool _looksLikeUrl(String input) {
    final s = input.trim();
    if (s.isEmpty || s.contains(' ')) return false;
    if (s.startsWith('http://') || s.startsWith('https://')) return true;
    // 域名：至少含一个点，各级由字母/数字/连字符组成，可带端口与路径
    return RegExp(r'^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+(:\d+)?(/.*)?$')
        .hasMatch(s);
  }

  /// 地址栏跳转：域名直接访问，否则用搜索引擎搜索
  void _go() {
    final input = _searchController.text.trim();
    if (input.isEmpty) return;
    _suggestions.value = const [];
    _suggestionGeneration++;
    _addSearchHistory(input);
    FocusScope.of(context).unfocus();

    if (_looksLikeUrl(input)) {
      unawaited(_openUrl(input));
    } else {
      final url = AppConfig.instance.searchEngineUrl.replaceAll(
        '%s',
        Uri.encodeComponent(input),
      );
      unawaited(_openUrl(url, title: input));
    }
  }

  /// 打开网址（返回后同步收藏，可能已在浏览器页内新增）
  Future<void> _openUrl(String url, {String? title}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BrowserPage(url: url, title: title),
      ),
    );
    if (!mounted) return;
    setState(() => _bookmarks = AppConfig.instance.browserBookmarks);
  }

  /// 追加一条搜索/地址栏历史（去重后置于最前，超出上限自动截断）
  void _addSearchHistory(String input) {
    if (!AppConfig.instance.recordSearchHistory) return;
    final list = AppConfig.instance.browserSearchHistory.toList();
    list.removeWhere((e) => e == input);
    list.insert(0, input);
    AppConfig.instance.browserSearchHistory = list;
    if (mounted) setState(() => _searchHistory = list);
  }

  /// 清空搜索历史
  Future<void> _clearSearchHistory() async {
    AppConfig.instance.browserSearchHistory = const [];
    if (mounted) setState(() => _searchHistory = []);
  }

  /// 显示搜索历史对话框（可点击填充地址栏，并可一键清空）
  Future<void> _showSearchHistory() async {
    // 用内存中的 _searchHistory：initState 载入、增删时同步更新
    final history = _searchHistory;
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final historyHeight = (MediaQuery.sizeOf(dialogContext).height * 0.45)
            .clamp(220.0, 380.0)
            .toDouble();
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Row(
              children: [
                Expanded(child: Text('history'.getString(dialogContext))),
                HistoryToggle(onSettingsChanged: () => setDialogState(() {})),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: historyHeight,
              child: Visibility(
                visible: AppConfig.instance.showSearchHistory,
                maintainSize: true,
                maintainAnimation: true,
                maintainState: true,
                child: ListView.builder(
                  itemCount: history.length,
                  itemBuilder: (itemContext, index) => ListTile(
                    title: Text(
                      history[index],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      Navigator.pop(dialogContext);
                      _searchController.text = history[index];
                      if (mounted) setState(() {});
                      _go();
                    },
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () async {
                  await _clearSearchHistory();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                child: Text('clear'.getString(dialogContext)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text('close'.getString(dialogContext)),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 清除输入并关闭键盘
  void _clear() {
    _searchController.clear();
    _suggestions.value = const [];
    _suggestionGeneration++;
    FocusScope.of(context).unfocus();
    if (mounted) setState(() {});
  }

  void _useSuggestion(String value) {
    _searchController.text = value;
    _suggestions.value = const [];
    _suggestionGeneration++;
    _go();
  }

  Widget _buildSuggestions(ThemeData theme) {
    return ValueListenableBuilder<List<_SuggestionItem>>(
      valueListenable: _suggestions,
      builder: (context, suggestions, _) {
        if (suggestions.isEmpty) return const SizedBox.shrink();
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: suggestions.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final suggestion = suggestions[index];
                return ListTile(
                  dense: true,
                  leading: Icon(
                    suggestion.isHistory ? Icons.history : Icons.north_east,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    suggestion.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _useSuggestion(suggestion.value),
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// 确认删除收藏（内容两行：标题信息一行、网址一行）
  Future<void> _confirmRemove(int index) async {
    final item = _bookmarks[index];
    final name = item['name'] ?? '';
    final url = item['url'] ?? '';

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('delete'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name.isNotEmpty ? name : url),
            const SizedBox(height: 6),
            Text(
              url,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).textTheme.bodySmall?.color
                    ?.withValues(alpha: 0.7),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('delete'.getString(context)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final updated = [..._bookmarks]..removeAt(index);
    setState(() => _bookmarks = updated);
    AppConfig.instance.browserBookmarks = updated;
  }

  /// 设置：搜索引擎 + 搜索引擎建议 + 搜索框位置
  Future<void> _showSettings() async {
    final customController = TextEditingController(
      text: AppConfig.instance.customSearchEngineUrl,
    );
    String selected = AppConfig.instance.browserSearchEngine;
    String defaultSuggestionUrl = AppConfig.suggestionUrlFor(selected);
    bool suggestionEdited = false;
    final savedSuggestionUrl = AppConfig.instance.browserSearchSuggestionUrl;
    // 跟随搜索引擎时输入框为空，当前接口只在 placeholder 展示；
    // 只有用户手动填写过 %s 模板才作为 value 回填。
    final initialSuggestionUrl = savedSuggestionUrl.contains('%s')
        ? savedSuggestionUrl
        : '';
    final suggestionController = TextEditingController(
      text: initialSuggestionUrl,
    );
    var suggestionMode = initialSuggestionUrl.isNotEmpty ? 'custom' : 'follow';
    suggestionController.addListener(() {
      if (suggestionController.text == defaultSuggestionUrl) return;
      suggestionEdited = true;
    });
    String position = _searchBarPosition;

    final dialogHeight = (MediaQuery.sizeOf(context).height * 0.62)
        .clamp(360.0, 560.0)
        .toDouble();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          void selectEngine(String value) {
            final oldDefault = AppConfig.suggestionUrlFor(selected);
            if (!suggestionEdited ||
                suggestionController.text.isEmpty ||
                suggestionController.text == oldDefault) {
              defaultSuggestionUrl = AppConfig.suggestionUrlFor(value);
              // 跟随引擎不写入 value，只更新 placeholder。
              suggestionController.clear();
              suggestionEdited = false;
              suggestionMode = 'follow';
            }
            selected = value;
          }

          Widget labeledDropdown<T>({
            required String label,
            required T value,
            required List<DropdownMenuItem<T>> items,
            required void Function(T?) onChanged,
          }) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                DropdownButtonFormField<T>(
                  initialValue: value,
                  isExpanded: true,
                  isDense: true,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  items: items,
                  onChanged: onChanged,
                ),
              ],
            );
          }

          final engineItems = <DropdownMenuItem<String>>[
            for (final key in AppConfig.kSearchEngines.keys)
              DropdownMenuItem<String>(
                value: key,
                child: Text(_engineName(key)),
              ),
            DropdownMenuItem<String>(
              value: 'custom',
              child: Text('custom'.getString(context)),
            ),
          ];
          return AlertDialog(
            title: Text('browser_settings'.getString(context)),
            content: SizedBox(
              width: double.maxFinite,
              height: dialogHeight,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    labeledDropdown<String>(
                      label: 'search_engine'.getString(context),
                      value: selected,
                      items: engineItems,
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => selectEngine(value));
                      },
                    ),
                    if (selected == 'custom')
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: TextField(
                          controller: customController,
                          decoration: const InputDecoration(
                            labelText: 'https://example.com/search?q=%s',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.url,
                        ),
                      ),
                    const Divider(height: 20),
                    labeledDropdown<String>(
                      label: 'search_engine_suggestions'.getString(context),
                      value: suggestionMode,
                      items: [
                        DropdownMenuItem<String>(
                          value: 'follow',
                          child: Text(
                            'suggestion_follow_engine'.getString(context),
                          ),
                        ),
                        DropdownMenuItem<String>(
                          value: 'custom',
                          child: Text(
                            'suggestion_custom_endpoint'.getString(context),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          suggestionMode = value;
                          if (value == 'follow') {
                            suggestionController.clear();
                            suggestionEdited = false;
                          } else {
                            suggestionEdited = true;
                          }
                        });
                      },
                    ),
                    if (suggestionMode == 'custom')
                      Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 4),
                        child: TextField(
                          controller: suggestionController,
                          decoration: InputDecoration(
                            labelText: 'search_suggestion_url'.getString(
                              context,
                            ),
                            hintText: defaultSuggestionUrl,
                            isDense: true,
                            border: const OutlineInputBorder(),
                          ),
                          keyboardType: TextInputType.url,
                        ),
                      ),
                    const Divider(height: 20),
                    labeledDropdown<String>(
                      label: 'search_bar_position'.getString(context),
                      value: position,
                      items: [
                        DropdownMenuItem<String>(
                          value: 'top',
                          child: Text('top'.getString(context)),
                        ),
                        DropdownMenuItem<String>(
                          value: 'bottom',
                          child: Text('bottom'.getString(context)),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => position = value);
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text('cancel'.getString(context)),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: Text('confirm'.getString(context)),
              ),
            ],
          );
        },
      ),
    );

    final customUrl = customController.text.trim();
    final suggestionUrl = suggestionController.text.trim();
    customController.dispose();
    suggestionController.dispose();
    if (ok != true) return;

    // 自定义但缺少占位符时回落百度，避免生成无效 URL
    if (selected == 'custom' && !customUrl.contains('%s')) {
      selected = 'baidu';
    }

    final effectiveSuggestionUrl = AppConfig.suggestionUrlFor(selected);
    final customSuggestionUrl =
        suggestionUrl.isNotEmpty &&
            suggestionUrl.contains('%s') &&
            suggestionUrl != effectiveSuggestionUrl
        ? suggestionUrl
        : '';

    if (!mounted) return;
    setState(() => _searchBarPosition = position);
    AppConfig.instance.browserSearchEngine = selected;
    AppConfig.instance.browserSearchBarPosition = position;
    AppConfig.instance.browserSearchSuggestions = true;
    AppConfig.instance.browserSearchSuggestionUrl = customSuggestionUrl;
    if (selected == 'custom') {
      AppConfig.instance.customSearchEngineUrl = customUrl;
    }
    _suggestions.value = const [];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return KeyboardActions(
      enabled: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text('browser'.getString(context)),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'browser_settings'.getString(context),
              onPressed: _showSettings,
            ),
          ],
        ),
        body: Column(
          children: [
            if (_searchBarPosition == 'top') ...[
              _buildSearchBar(theme),
              _buildSuggestions(theme),
            ],
            Expanded(child: _buildBookmarks(theme)),
            if (_searchBarPosition == 'bottom') ...[
              _buildSuggestions(theme),
              _buildSearchBar(theme),
            ],
          ],
        ),
      ),
    );
  }

  /// 搜索区域（地址栏 + 清除/访问按钮）
  Widget _buildSearchBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: KeyboardField(
              focusNode: _searchFocusNode,
              footer: KeyboardShortcutBar.browserFooter(
                _searchController,
                _searchFocusNode,
              ),
              showBar: false,
              child: TextField(
                focusNode: _searchFocusNode,
                controller: _searchController,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'search_or_enter_url'.getString(context),
                  isDense: true,
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  prefixIcon: const Icon(Icons.search, size: 18),
                  prefixIconConstraints: const BoxConstraints(
                    minWidth: 34,
                    minHeight: 34,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
                textInputAction: TextInputAction.go,
                keyboardType: TextInputType.url,
                onSubmitted: (_) => _go(),
              ),
            ),
          ),
          // 主流地址栏行为：无输入时不显示清除/前往，保持地址栏更宽。
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'clear'.getString(context),
                    visualDensity: VisualDensity.compact,
                    onPressed: _clear,
                  ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _searchController,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton.filledTonal(
                    icon: const Icon(Icons.arrow_forward, size: 20),
                    tooltip: 'go'.getString(context),
                    visualDensity: VisualDensity.compact,
                    onPressed: _go,
                  ),
          ),
          // 历史记录入口：查看/复用历史输入，开关在历史弹窗内最右侧
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'history'.getString(context),
            onPressed: _showSearchHistory,
          ),
        ],
      ),
    );
  }

  /// 收藏区域（为空时显示占位）
  ///
  /// 采用与 Chrome / Safari 类似的图标网格：每项为「圆形站点图标 + 名称」，
  /// 内容居中，网格整体自左向右排布。
  Widget _buildBookmarks(ThemeData theme) {
    if (_bookmarks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.bookmark_border,
                size: 40,
                color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 12),
              Text(
                'browser_no_bookmarks'.getString(context),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.textTheme.bodySmall?.color?.withValues(
                    alpha: 0.7,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 分区标题，贴近 Chrome / Safari 的「快捷方式 / 收藏夹」分区
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
          child: Text(
            'bookmark'.getString(context),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.textTheme.bodySmall?.color?.withValues(alpha: 0.75),
            ),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              // 每列最大宽度：窄屏约 3~4 列，宽屏自动多列，贴近浏览器快捷方式网格
              maxCrossAxisExtent: 96,
              mainAxisExtent: 96,
              crossAxisSpacing: 4,
              mainAxisSpacing: 8,
            ),
            itemCount: _bookmarks.length,
            itemBuilder: (context, index) => _buildBookmarkItem(theme, index),
          ),
        ),
      ],
    );
  }

  /// 站点图标地址：优先 favicon
  static String _faviconUrl(String url) {
    try {
      final uri = Uri.parse(url);
      if (uri.host.isEmpty) return '';
      return '${uri.scheme.isEmpty ? 'https' : uri.scheme}://${uri.host}/favicon.ico';
    } catch (_) {
      return '';
    }
  }

  /// 取网址主机部分（副标题用，比完整 URL 简洁）
  static String _hostOf(String url) {
    try {
      final host = Uri.parse(url).host;
      return host.isEmpty ? url : host;
    } catch (_) {
      return url;
    }
  }

  /// 单个收藏项：圆形图标 + 名称 + 主机，内容居中
  Widget _buildBookmarkItem(ThemeData theme, int index) {
    final item = _bookmarks[index];
    final name = item['name'] ?? '';
    final url = item['url'] ?? '';
    final favicon = _faviconUrl(url);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openUrl(url, title: name.isNotEmpty ? name : null),
      // 长按删除
      onLongPress: () => _confirmRemove(index),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: theme.colorScheme.surfaceContainerHighest,
              ),
              clipBehavior: Clip.antiAlias,
              child: favicon.isEmpty
                  ? Icon(
                      Icons.language,
                      size: 22,
                      color: theme.colorScheme.onSurfaceVariant,
                    )
                  : CachedNetworkImage(
                      imageUrl: favicon,
                      fit: BoxFit.cover,
                      // 取不到 favicon 时回退通用图标，不留空白
                      errorWidget: (context, url, error) => Icon(
                        Icons.language,
                        size: 22,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              name.isNotEmpty ? name : _hostOf(url),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
            Text(
              _hostOf(url),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: theme.textTheme.bodySmall?.color?.withValues(
                  alpha: 0.55,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
