/// RSS 排序页面 - 对应原项目的 RssSortActivity.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/source/rss_source_extensions.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/rss/article/rss_articles_screen.dart';
import 'package:legava/ui/rss/article/rss_sort_view_model.dart';
import 'package:legava/ui/rss/article/read_record_dialog.dart';
import 'package:legava/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legava/ui/widget/dialog/variable_dialog.dart';

/// RSS 排序页面
class RssSortActivity extends ConsumerStatefulWidget {
  final String url;

  const RssSortActivity({super.key, required this.url});

  @override
  ConsumerState<RssSortActivity> createState() => _RssSortActivityState();
}

class _RssSortActivityState extends ConsumerState<RssSortActivity>
    // 用 TickerProviderStateMixin 而非 SingleTickerProviderStateMixin：
    // 本页的 TabController 会随排序列表变化而重建，每次重建都会创建新的
    // Ticker，Single 版本不允许多个 Ticker，会抛
    // "multiple tickers were created"。
    with TickerProviderStateMixin {
  // 改为 nullable 避免 LateInitializationError（dispose 时可能未初始化）
  TabController? _tabController;
  List<Pair<String, String>> _sortList = [];

  @override
  void initState() {
    super.initState();
    // 初始化 ViewModel
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(ref.read(rssSortViewModelProvider.notifier).initData(widget.url));
    });
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  /// 更新 Fragment（标签页）（对应原项目 Line 101-114）
  Future<void> _upFragments() async {
    final state = ref.read(rssSortViewModelProvider);
    final rssSource = state.rssSource;

    if (rssSource == null) return;

    // 解析分类列表（对应原项目 Line 103-106）
    final sortUrls = await RssSourceExtensions.sortUrls(rssSource);

    if (!mounted) return;

    // 释放旧的 TabController 避免泄漏（对应原项目重新创建 adapter）
    final oldController = _tabController;
    setState(() {
      _sortList = sortUrls
          .map((entry) => Pair(entry.key, entry.value))
          .toList();
      if (_sortList.isNotEmpty) {
        // 注意：此处**不能**先 dispose 旧 controller。
        // 列表刷新发生在 build 期间，旧的 controller 此刻仍被 TabBar 持有，
        // 提前 dispose 会触发 "A TabController was used after being disposed"。
        // 旧 controller 交由下一次 dispose() 前的替换统一处理，
        // 配合 TickerProviderStateMixin 已可避免 multiple tickers 报错。
        _tabController = TabController(length: _sortList.length, vsync: this);
      } else {
        _tabController = null;
      }
    });
    oldController?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(rssSortViewModelProvider);

    // 如果还没有加载分类列表，则加载
    if (_sortList.isEmpty &&
        state.rssSource != null &&
        _tabController == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_upFragments());
      });
    }

    final tabController = _tabController;
    return Scaffold(
      appBar: AppBar(
        title: Text(state.title),
        bottom: _sortList.length > 1 && tabController != null
            ? TabBar(
                controller: tabController,
                isScrollable: true,
                // 对齐原项目 RssSortActivity.kt:48:
                //   binding.tabLayout.setSelectedTabIndicatorColor(accentColor)
                indicatorColor: Color(ThemeConfig.getAccentColor()),
                // 原先未指定 labelColor，文字色取主题默认值，在部分主题下
                // 与 AppBar 背景接近、几乎融为一体。这里显式使用 AppBar 的
                // 前景色（与标题一致、必定可读），未选中项用透明度区分。
                labelColor:
                    Theme.of(context).appBarTheme.foregroundColor ?? Colors.white,
                unselectedLabelColor: (Theme.of(context).appBarTheme
                            .foregroundColor ??
                        Colors.white)
                    .withValues(alpha: 0.7),
                tabs: _sortList.map((pair) => Tab(text: pair.first)).toList(),
              )
            : null,
        actions: [
          // 更多菜单（对应原项目 rss_articles.xml，所有菜单项 showAsAction="never"）
          PopupMenuButton<String>(
            // 必须显式指定：PopupMenuButton 不会继承 AppBar 的 iconTheme，
            // 未设置时图标取默认色（黑），与同排其它按钮（白）不一致。
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            onSelected: _onMenuSelected,
            itemBuilder: (context) => [
              if (state.rssSource?.loginUrl != null &&
                  state.rssSource!.loginUrl!.isNotEmpty)
                PopupMenuItem(value: 'login', child: Text('login'.getString(context))),
              PopupMenuItem(value: 'refresh_sort', child: Text('refresh_sort'.getString(context))),
              PopupMenuItem(value: 'set_variable', child: Text('set_source_variable'.getString(context))),
              PopupMenuItem(value: 'edit_source', child: Text('edit_source'.getString(context))),
              PopupMenuItem(value: 'switch_layout', child: Text('switchLayout'.getString(context))),
              PopupMenuItem(value: 'read_record', child: Text('read_record'.getString(context))),
              // R.string.clear = "清除"
              PopupMenuItem(value: 'clear_articles', child: Text('clear'.getString(context))),
            ],
          ),
        ],
      ),
      body: _sortList.isNotEmpty && tabController != null
          ? TabBarView(
              controller: tabController,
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

      case 'refresh_sort':
        // 刷新分类（对应原项目 Line 75）
        await notifier.clearSortCache();
        await _upFragments();
        break;

      case 'set_variable':
        // 设置源变量（对应原项目 Line 76, 116-135）
        final rssSource = state.rssSource;
        if (rssSource == null) {
          if (!mounted) return;
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('source_not_exist'.getString(context))));
          return;
        }

        if (!mounted) return;

        // 获取变量值
        final variableValue = rssSource.getVariable();

        unawaited(showDialog(
          context: context,
          builder: (context) => VariableDialog(
            title: 'set_source_variable'.getString(context),
            variableKey: rssSource.getKey(),
            variable: variableValue,
            comment: 'source_variable_js_hint'.getString(context),
            callback: _VariableDialogCallbackImpl(rssSource),
          ),
        ));
        break;

      case 'edit_source':
        // 跳转到编辑页面（对应原项目 Line 77-81）
        final sourceUrl = state.rssSource?.sourceUrl;
        if (sourceUrl == null || sourceUrl.isEmpty) return;

        if (!mounted) return;
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);
        // 提前捕获本地化字符串，避免 async 后使用 BuildContext
        final sourceUpdatedMsg = 'source_updated'.getString(context);

        final result = await navigator.push(
          MaterialPageRoute(
            builder: (context) => RssSourceEditActivity(sourceUrl: sourceUrl),
          ),
        );

        if (result == true && mounted) {
          // 重新初始化数据并更新分类列表
          await notifier.initData(widget.url);
          await _upFragments();
          messenger.showSnackBar(SnackBar(content: Text(sourceUpdatedMsg)));
        }
        break;

      case 'read_record':
        // 阅读记录（对应原项目 Line 94-96: showDialogFragment<ReadRecordDialog>()）
        if (!mounted) return;
        unawaited(showDialog(
          context: context,
          builder: (_) => const ReadRecordDialog(),
        ));
        break;

      case 'switch_layout':
        // 切换布局（对应原项目 Line 89-92）
        unawaited(notifier.switchLayout());
        await _upFragments();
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
