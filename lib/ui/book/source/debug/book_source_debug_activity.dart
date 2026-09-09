import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/ui/qrcode/qrcode_result.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'book_source_debug_view_model.dart';

/// 书源调试页面 - 对应原 Android 项目的 BookSourceDebugActivity.kt
class BookSourceDebugScreen extends ConsumerStatefulWidget {
  final String bookSourceUrl;

  const BookSourceDebugScreen({super.key, required this.bookSourceUrl});

  @override
  ConsumerState<BookSourceDebugScreen> createState() =>
      _BookSourceDebugScreenState();
}

class _BookSourceDebugScreenState extends ConsumerState<BookSourceDebugScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _searchFocusNode = FocusNode();

  /// 是否显示帮助视图（对应原项目 openOrCloseHelp）
  bool _showHelp = true;

  /// checkKeyWord 文本（对应原项目 textMy）
  String _checkKeyWord = AppI18n.t('my');

  @override
  void initState() {
    super.initState();
    // 初始化调试（对应原项目 onActivityCreated Line 47-61）
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final bookSource =
          await ref.read(bookSourceDebugProvider.notifier).init(
                widget.bookSourceUrl,
              );
      if (bookSource != null && mounted) {
        _initHelpView(bookSource);
      }
    });

    // 监听搜索框焦点变化（对应原项目 setOnQueryTextFocusChangeListener Line 86-88）
    _searchFocusNode.addListener(() {
      if (mounted) {
        setState(() {
          _showHelp = _searchFocusNode.hasFocus;
        });
      }
    });
  }

  /// 初始化帮助视图（对应原项目 initHelpView Line 93-122）
  void _initHelpView(dynamic bookSource) async {
    // 设置 checkKeyWord（对应原项目 Line 94-98）
    final checkKeyWord = bookSource.ruleSearch?.checkKeyWord;
    if (checkKeyWord != null && checkKeyWord.trim().isNotEmpty) {
      _checkKeyWord = checkKeyWord;
    }

    // 加载发现分类（对应原项目 initExploreKinds Line 121）
    final hasError =
        await ref.read(bookSourceDebugProvider.notifier).loadExploreKinds();
    if (hasError && mounted) {
      // 关闭帮助视图并清除搜索框焦点
      // 对应原项目: openOrCloseHelp(false); searchView.clearFocus();
      setState(() => _showHelp = false);
      _searchFocusNode.unfocus();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 开始搜索（对应原项目 startSearch Line 182-189）
  void _startSearch(String key) {
    if (key.isEmpty) {
      key = 'my'.getString(context);
    }
    ref.read(bookSourceDebugProvider.notifier).clearLogs();
    ref.read(bookSourceDebugProvider.notifier).startDebug(
      key,
      // start 回调：显示加载状态（对应原项目 binding.rotateLoading.visible()）
      start: () {
        ref.read(bookSourceDebugProvider.notifier).setLoading(true);
      },
      // error 回调：显示错误提示（对应原项目 toastOnUi("未获取到书源")）
      error: () {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('no_book_source_loaded'.getString(context))),
          );
        }
      },
    );
  }

  /// 前缀自动补全（对应原项目 prefixAutoComplete Line 158-169）
  void _prefixAutoComplete(String prefix) {
    final query = _searchController.text;
    if (query.isEmpty || query.length <= 2) {
      _searchController.text = prefix;
      _searchController.selection = TextSelection.fromPosition(
        TextPosition(offset: prefix.length),
      );
    } else {
      if (!query.startsWith(prefix)) {
        _searchController.text = '$prefix$query';
        _searchController.selection = TextSelection.fromPosition(
          TextPosition(offset: '$prefix$query'.length),
        );
      }
      // 提交搜索
      _startSearch(_searchController.text);
    }
  }

  /// 显示源码对话框（对应原项目 showDialogFragment(TextDialog("html", src))）
  void _showSourceDialog(String title, String content) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              content.isEmpty ? 'no_data_label'.getString(context) : content,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('close'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示帮助对话框（对应原项目 showHelp("debugHelp")）
  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('help'.getString(context)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('book_source_debug'.getString(context), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text('debug_search_hint_bullet'.getString(context)),
              SelectableText('system_demo_label'.getString(context), style: const TextStyle(fontFamily: 'monospace')),
              const SizedBox(height: 4),
              Text('debug_explore_hint_bullet'.getString(context)),
              SelectableText(
                'yuepiao_demo_url'.getString(context),
                style: const TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_detail_hint_bullet'.getString(context)),
              const SelectableText(
                '  https://m.qidian.com/book/1015609210',
                style: TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_toc_hint_bullet'.getString(context)),
              const SelectableText(
                '  ++https://www.zhaishuyuan.com/read/30394',
                style: TextStyle(fontFamily: 'monospace'),
              ),
              const SizedBox(height: 4),
              Text('debug_content_hint_bullet'.getString(context)),
              const SelectableText(
                '  --https://www.zhaishuyuan.com/chapter/30394/20940996',
                style: TextStyle(fontFamily: 'monospace'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text('dialog_confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示发现分类选择器（对应原项目 textFx.onLongClick selector）
  void _showExploreKindSelector() {
    final notifier = ref.read(bookSourceDebugProvider.notifier);
    final state = ref.read(bookSourceDebugProvider);
    final titles = notifier.getExploreKindTitles();

    if (titles.isEmpty) return;

    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'select_explore'.getString(context),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const Divider(height: 1),
            ...List.generate(titles.length, (index) {
              return ListTile(
                title: Text(titles[index]),
                selected: index == state.selectedExploreIndex,
                onTap: () {
                  notifier.selectExploreKind(index);
                  if (!mounted) return;
                  Navigator.of(context).pop();
                  // 选择后自动搜索（对应原项目 searchView.setQuery）
                  final exploreText = notifier.getExploreKindText();
                  if (exploreText != null) {
                    _searchController.text = exploreText;
                    _startSearch(exploreText);
                  }
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(bookSourceDebugProvider);
    final notifier = ref.read(bookSourceDebugProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        // 搜索框嵌入 AppBar（对应原项目 TitleBar + SearchView）
        title: TextField(
          controller: _searchController,
          focusNode: _searchFocusNode,
          decoration: InputDecoration(
            hintText: 'search_book_key'.getString(context),
            border: InputBorder.none,
            hintStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontSize: 16,
          ),
          onSubmitted: (value) {
            _searchFocusNode.unfocus();
            setState(() => _showHelp = false);
            _startSearch(value.trim().isEmpty ? 'my'.getString(context) : value.trim());
          },
        ),
        actions: [
          // 扫描二维码（对应原项目 menu_scan + qrCodeResult）
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () async {
              final result = await QrCodeResult.launch(context);
              if (!mounted) return;
              if (result != null && result.isNotEmpty) {
                // 扫描结果作为搜索关键词进行调试（对应原项目 startSearch(it)）
                _searchController.text = result;
                _searchFocusNode.unfocus();
                setState(() => _showHelp = false);
                _startSearch(result);
              }
            },
            tooltip: 'scan_qr_code'.getString(context),
          ),
          // 更多菜单（对应原项目 onCompatCreateOptionsMenu）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) => _onMenuItemSelected(value, state, notifier),
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'menu_search_src',
                child: Text('search_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_book_src',
                child: Text('boo_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_toc_src',
                child: Text('toc_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_content_src',
                child: Text('content_src'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_refresh_explore',
                child: Text('refresh_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'menu_help',
                child: Text('help'.getString(context)),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 帮助视图（对应原项目 help 布局 Line 39-205）
          // 仅在搜索框有焦点时显示
          if (_showHelp) _buildHelpView(state, notifier),

          // 加载状态
          // 对齐原项目 BookSourceDebugActivity.kt:67:
          //   binding.rotateLoading.loadingColor = accentColor
          if (state.isLoading)
            LinearProgressIndicator(
              color: Color(ThemeConfig.getAccentColor()),
            )
          else if (state.error != null)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                state.error!,
                style: const TextStyle(color: Colors.red),
              ),
            ),

          // 调试日志列表（对应原项目 RecyclerView + Adapter）
          Expanded(
            child: state.logs.isEmpty
                ? Center(child: Text('waiting_debug'.getString(context)))
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: state.logs.length,
                    itemBuilder: (context, index) {
                      final log = state.logs[index];
                      return _DebugLogItem(log: log);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  /// 构建帮助视图（对应原项目 activity_source_debug.xml 中的 help 布局）
  Widget _buildHelpView(BookSourceDebugState state,
      BookSourceDebugNotifier notifier) {
    // 获取发现分类文本
    final exploreText = notifier.getExploreKindText() ?? 'system_demo_url'.getString(context);
    final hasExploreError = exploreText.startsWith('ERROR:');
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: theme.colorScheme.surfaceContainerHighest,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 调试搜索说明
          Text(
            'debug_search_hint'.getString(context),
            style: TextStyle(
              color: theme.hintColor,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          // 搜索快捷按钮行
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              // 我的按钮（对应原项目 textMy）
              _HelpButton(
                text: _checkKeyWord,
                onPressed: () {
                  _searchController.text = _checkKeyWord;
                  _searchFocusNode.unfocus();
                  setState(() => _showHelp = false);
                  _startSearch(_checkKeyWord);
                },
              ),
              // 系统按钮（对应原项目 textXt）
              _HelpButton(
                text: 'system_label'.getString(context),
                onPressed: () {
                  _searchController.text = 'system_label'.getString(context);
                  _searchFocusNode.unfocus();
                  setState(() => _showHelp = false);
                  _startSearch('system_label'.getString(context));
                },
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 调试发现说明
          Text(
            'debug_explore_hint'.getString(context),
            style: TextStyle(
              color: theme.hintColor,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          // 发现按钮（对应原项目 textFx）
          _HelpButton(
            text: exploreText,
            onPressed: hasExploreError
                ? null
                : () {
                    _searchController.text = exploreText;
                    _searchFocusNode.unfocus();
                    setState(() => _showHelp = false);
                    _startSearch(exploreText);
                  },
            onLongPress: () => _showExploreKindSelector(),
          ),
          const SizedBox(height: 8),

          // 调试详情页说明
          Text(
            'debug_detail_hint'.getString(context),
            style: TextStyle(
              color: theme.hintColor,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          // 详情按钮（对应原项目 textInfo）
          _HelpButton(
            text: 'https://m.qidian.com/book/1015609210',
            onPressed: () {
              final query = _searchController.text.trim();
              if (query.isNotEmpty) {
                _searchController.text = query;
                _searchFocusNode.unfocus();
                setState(() => _showHelp = false);
                _startSearch(query);
              }
            },
          ),
          const SizedBox(height: 8),

          // 调试目录页说明
          Text(
            'debug_toc_hint'.getString(context),
            style: TextStyle(
              color: theme.hintColor,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          // 目录按钮（对应原项目 textToc）
          _HelpButton(
            text: '++https://www.zhaishuyuan.com/read/30394',
            onPressed: () => _prefixAutoComplete('++'),
          ),
          const SizedBox(height: 8),

          // 调试正文页说明
          Text(
            'debug_content_hint'.getString(context),
            style: TextStyle(
              color: theme.hintColor,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 4),
          // 正文按钮（对应原项目 textContent）
          _HelpButton(
            text: '--https://www.zhaishuyuan.com/chapter/30394/20940996',
            onPressed: () => _prefixAutoComplete('--'),
          ),
        ],
      ),
    );
  }

  /// 菜单项选择处理（对应原项目 onCompatOptionsItemSelected Line 196-212）
  void _onMenuItemSelected(String value, BookSourceDebugState state,
      BookSourceDebugNotifier notifier) {
    switch (value) {
      case 'menu_search_src':
        _showSourceDialog('search_src'.getString(context), state.searchSrc);
        break;
      case 'menu_book_src':
        _showSourceDialog('boo_src'.getString(context), state.bookSrc);
        break;
      case 'menu_toc_src':
        _showSourceDialog('toc_src'.getString(context), state.tocSrc);
        break;
      case 'menu_content_src':
        _showSourceDialog('content_src'.getString(context), state.contentSrc);
        break;
      case 'menu_refresh_explore':
        // 对应原项目: openOrCloseHelp(true); initExploreKinds()
        _refreshExploreKinds(notifier);
        break;
      case 'menu_help':
        _showHelpDialog();
        break;
    }
  }

  /// 刷新发现分类（对应原项目 menu_refresh_explore Line 203-208）
  ///
  /// 对应原项目: adapter.clearItems(); openOrCloseHelp(true); initExploreKinds()
  Future<void> _refreshExploreKinds(BookSourceDebugNotifier notifier) async {
    // 打开帮助视图（对应原项目 openOrCloseHelp(true)）
    setState(() => _showHelp = true);
    final hasError = await notifier.refreshExploreKinds();
    if (hasError && mounted) {
      // 关闭帮助视图并清除搜索框焦点
      // 对应原项目 initExploreKinds 错误时: openOrCloseHelp(false); searchView.clearFocus()
      setState(() => _showHelp = false);
      _searchFocusNode.unfocus();
    }
  }
}

/// 帮助按钮 Widget（对应原项目 activity_source_debug.xml 中的 TextView 按钮）
class _HelpButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;

  const _HelpButton({
    required this.text,
    this.onPressed,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.85,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: onPressed != null
              ? Theme.of(context).colorScheme.secondaryContainer
              : Theme.of(context).disabledColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: onPressed != null
                ? Theme.of(context).colorScheme.onSecondaryContainer
                : Theme.of(context).disabledColor,
          ),
        ),
      ),
    );
  }
}

/// 调试日志项 Widget
class _DebugLogItem extends StatelessWidget {
  final DebugLogItem log;

  const _DebugLogItem({required this.log});

  @override
  Widget build(BuildContext context) {
    // 根据状态设置颜色
    Color textColor;
    IconData? icon;

    switch (log.state) {
      case -1: // 错误
        textColor = Colors.red;
        icon = Icons.error;
        break;
      case 1000: // 完成
        textColor = Colors.green;
        icon = Icons.check_circle;
        break;
      default: // 正常
        textColor =
            Theme.of(context).textTheme.bodyMedium?.color ?? Colors.black;
        icon = Icons.info;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: textColor),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              log.message,
              style: TextStyle(color: textColor, fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );
  }
}
