/// 浏览器主页（二级页面）
///
/// 由订阅源界面的「浏览器」入口进入。页面包含搜索区域（地址栏）与网址收藏，
/// 搜索框位置可在设置中调整为顶部或底部。
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/browser/browser_page.dart';

/// 浏览器主页
class BrowserHomePage extends StatefulWidget {
  const BrowserHomePage({super.key});

  @override
  State<BrowserHomePage> createState() => _BrowserHomePageState();
}

class _BrowserHomePageState extends State<BrowserHomePage> {
  final TextEditingController _searchController = TextEditingController();

  /// 网址收藏
  List<Map<String, String>> _bookmarks = [];

  /// 搜索/地址栏历史
  List<String> _searchHistory = [];

  /// 搜索框位置（top / bottom）
  late String _searchBarPosition;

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
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 判断输入是否为网址/域名（而非搜索关键词）
  static bool _looksLikeUrl(String input) {
    final s = input.trim();
    if (s.isEmpty || s.contains(' ')) return false;
    if (s.startsWith('http://') || s.startsWith('https://')) return true;
    // 域名：至少含一个点，各级由字母/数字/连字符组成，可带端口与路径
    return RegExp(
      r'^[a-zA-Z0-9-]+(\.[a-zA-Z0-9-]+)+(:\d+)?(/.*)?$',
    ).hasMatch(s);
  }

  /// 地址栏跳转：域名直接访问，否则用搜索引擎搜索
  void _go() {
    final input = _searchController.text.trim();
    if (input.isEmpty) return;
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
      builder: (dialogContext) => AlertDialog(
        title: Text('history'.getString(dialogContext)),
        content: history.isEmpty
            ? const SizedBox.shrink()
            : SizedBox(
                width: double.maxFinite,
                child: ListView.builder(
                  shrinkWrap: true,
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
  }

  /// 清除输入并关闭键盘
  void _clear() {
    _searchController.clear();
    FocusScope.of(context).unfocus();
    if (mounted) setState(() {});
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
                color: Theme.of(
                  context,
                ).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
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

  /// 设置：搜索引擎 + 搜索框位置
  Future<void> _showSettings() async {
    final customController = TextEditingController(
      text: AppConfig.instance.customSearchEngineUrl,
    );
    String selected = AppConfig.instance.browserSearchEngine;
    String position = _searchBarPosition;

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('browser_settings'.getString(context)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'search_engine'.getString(context),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                // 用 ListTile + 勾选图标，规避 RadioListTile 的弃用 API
                for (final key in AppConfig.kSearchEngines.keys)
                  ListTile(
                    dense: true,
                    title: Text(_engineName(key)),
                    trailing: selected == key
                        ? Icon(
                            Icons.check,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    onTap: () => setDialogState(() => selected = key),
                  ),
                ListTile(
                  dense: true,
                  title: Text('custom'.getString(context)),
                  trailing: selected == 'custom'
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => setDialogState(() => selected = 'custom'),
                ),
                if (selected == 'custom') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: customController,
                    // labelText 用示例表明 %s 为关键词占位符
                    decoration: const InputDecoration(
                      labelText: 'https://example.com/search?q=%s',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    keyboardType: TextInputType.url,
                  ),
                ],
                const Divider(height: 20),
                Text(
                  'search_bar_position'.getString(context),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                ListTile(
                  dense: true,
                  title: Text('top'.getString(context)),
                  trailing: position == 'top'
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => setDialogState(() => position = 'top'),
                ),
                ListTile(
                  dense: true,
                  title: Text('bottom'.getString(context)),
                  trailing: position == 'bottom'
                      ? Icon(
                          Icons.check,
                          color: Theme.of(context).colorScheme.primary,
                        )
                      : null,
                  onTap: () => setDialogState(() => position = 'bottom'),
                ),
              ],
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
        ),
      ),
    );

    final customUrl = customController.text.trim();
    customController.dispose();
    if (ok != true) return;

    // 自定义但缺少占位符时回落百度，避免生成无效 URL
    if (selected == 'custom' && !customUrl.contains('%s')) {
      selected = 'baidu';
    }

    if (!mounted) return;
    setState(() => _searchBarPosition = position);
    AppConfig.instance.browserSearchEngine = selected;
    AppConfig.instance.browserSearchBarPosition = position;
    if (selected == 'custom') {
      AppConfig.instance.customSearchEngineUrl = customUrl;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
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
          if (_searchBarPosition == 'top') _buildSearchBar(theme),
          Expanded(child: _buildBookmarks(theme)),
          if (_searchBarPosition == 'bottom') _buildSearchBar(theme),
        ],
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
            child: TextField(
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
          // 历史记录入口：查看/复用历史输入，并可在弹窗内一键清空
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'history'.getString(context),
            onPressed: _showSearchHistory,
          ),
          const SizedBox(width: 4),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            tooltip: 'clear'.getString(context),
            visualDensity: VisualDensity.compact,
            onPressed: _clear,
          ),
          IconButton.filledTonal(
            icon: const Icon(Icons.arrow_forward, size: 20),
            tooltip: 'go'.getString(context),
            visualDensity: VisualDensity.compact,
            onPressed: _go,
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
