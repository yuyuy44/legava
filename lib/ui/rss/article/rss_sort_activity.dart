/// RSS 排序页面 - 对应原项目的 RssSortActivity.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/helpers/source/rss_source_extensions.dart';
import 'package:legado_flutter/ui/login/source_login_activity.dart';
import 'package:legado_flutter/ui/rss/article/rss_articles_screen.dart';
import 'package:legado_flutter/ui/rss/article/rss_sort_view_model.dart';
import 'package:legado_flutter/ui/rss/article/read_record_dialog.dart';
import 'package:legado_flutter/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legado_flutter/ui/widget/dialog/variable_dialog.dart';

/// RSS 排序页面
class RssSortActivity extends ConsumerStatefulWidget {
  final String url;

  const RssSortActivity({super.key, required this.url});

  @override
  ConsumerState<RssSortActivity> createState() => _RssSortActivityState();
}

class _RssSortActivityState extends ConsumerState<RssSortActivity>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Pair<String, String>> _sortList = [];

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(rssSortViewModelProvider.notifier).initData(widget.url);
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// 更新 Fragment（标签页）（对应原项目 Line 101-114）
  Future<void> _upFragments() async {
    final state = ref.read(rssSortViewModelProvider);
    final rssSource = state.rssSource;

    if (rssSource == null) return;

    // 解析分类列表（对应原项目 Line 103-106）
    final sortUrls = await RssSourceExtensions.sortUrls(rssSource);

    setState(() {
      _sortList = sortUrls
          .map((entry) => Pair(entry.key, entry.value))
          .toList();
    });

    if (_sortList.isNotEmpty) {
      _tabController = TabController(length: _sortList.length, vsync: this);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSortViewModelProvider);

    // 如果还没有加载分类列表，则加载
    if (_sortList.isEmpty &&
        state.rssSource != null &&
        _tabController.length == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _upFragments();
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(state.title),
        bottom: _sortList.isNotEmpty
            ? TabBar(
                controller: _tabController,
                isScrollable: true,
                tabs: _sortList.map((pair) => Tab(text: pair.first)).toList(),
              )
            : null,
        actions: [
          // 切换布局
          IconButton(
            icon: Icon(state.isGridLayout ? Icons.view_list : Icons.grid_view),
            onPressed: () {
              ref.read(rssSortViewModelProvider.notifier).switchLayout();
            },
          ),
          // 刷新分类（对应原项目 Line 75）
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await ref
                  .read(rssSortViewModelProvider.notifier)
                  .clearSortCache();
              await _upFragments();
            },
          ),
          // 更多菜单
          PopupMenuButton<String>(
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              if (state.rssSource?.loginUrl != null &&
                  state.rssSource!.loginUrl!.isNotEmpty)
                const PopupMenuItem(value: 'login', child: Text('登录')),
              const PopupMenuItem(value: 'set_variable', child: Text('设置源变量')),
              const PopupMenuItem(value: 'edit_source', child: Text('编辑源')),
              // 阅读记录（对应原项目 menu_read_record）
              const PopupMenuItem(value: 'read_record', child: Text('阅读记录')),
              const PopupMenuItem(value: 'clear_articles', child: Text('清除文章')),
            ],
          ),
        ],
      ),
      body: _sortList.isNotEmpty
          ? TabBarView(
              controller: _tabController,
              children: _sortList.map((pair) {
                return RssArticlesScreen(
                  sortName: pair.first,
                  sortUrl: pair.second,
                  isGridLayout: state.isGridLayout,
                  rssSource: state.rssSource,
                );
              }).toList(),
            )
          : const Center(child: CircularProgressIndicator()),
    );
  }

  /// 菜单选择（对应原项目 Line 68-98）
  Future<void> _onMenuSelected(String value) async {
    final notifier = ref.read(rssSortViewModelProvider.notifier);
    final state = ref.read(rssSortViewModelProvider);

    switch (value) {
      case 'login':
        // 登录（对应原项目 Line 70-73）
        if (!mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => SourceLoginActivity(
              sourceType: 'rssSource',
              sourceKey: state.rssSource?.sourceUrl ?? '',
            ),
          ),
        );
        break;

      case 'set_variable':
        // 设置源变量（对应原项目 Line 76, 116-135）
        final rssSource = state.rssSource;
        if (rssSource == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('源不存在')));
          return;
        }

        if (!mounted) return;

        // 获取变量值
        final variableValue = rssSource.getVariable();

        showDialog(
          context: context,
          builder: (context) => VariableDialog(
            title: '设置源变量',
            variableKey: rssSource.getKey(),
            variable: variableValue,
            comment: '源变量可在js中通过source.getVariable()获取',
            callback: _VariableDialogCallbackImpl(rssSource),
          ),
        );
        break;

      case 'edit_source':
        // 跳转到编辑页面（对应原项目 Line 77-81）
        final sourceUrl = state.rssSource?.sourceUrl;
        if (sourceUrl == null || sourceUrl.isEmpty) return;

        if (!mounted) return;
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);

        final result = await navigator.push(
          MaterialPageRoute(
            builder: (context) => RssSourceEditActivity(sourceUrl: sourceUrl),
          ),
        );

        if (result == true && mounted) {
          // 重新初始化数据并更新分类列表
          await notifier.initData(widget.url);
          await _upFragments();
          messenger.showSnackBar(const SnackBar(content: Text('源已更新')));
        }
        break;

      case 'read_record':
        // 阅读记录（对应原项目 Line 94-96: showDialogFragment<ReadRecordDialog>()）
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (_) => const ReadRecordDialog(),
        );
        break;

      case 'clear_articles':
        // 清除文章（对应原项目 Line 83-87）
        await notifier.clearArticles();
        break;
    }
  }
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  const Pair(this.first, this.second);
}

/// VariableDialog 回调实现
class _VariableDialogCallbackImpl implements VariableDialogCallback {
  final RssSource rssSource;

  _VariableDialogCallbackImpl(this.rssSource);

  @override
  void setVariable(String key, String? variable) {
    rssSource.setVariable(variable);
  }
}
