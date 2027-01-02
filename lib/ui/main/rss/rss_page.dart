/// RSS 订阅页面 - 对应原 Android 项目的 RssFragment
library;

import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/app_toast.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:collection';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';

import 'rss_view_model.dart';

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/ui/rss/source/manage/rss_source_activity.dart';
import 'package:legava/ui/rss/source/edit/rss_source_edit_activity.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/rss/read/read_rss_activity.dart';
import 'package:legava/ui/rss/read/rss_single_url_page.dart';
import 'package:legava/ui/rss/article/rss_sort_activity.dart';
import 'package:legava/ui/rss/article/read_record_dialog.dart';
import 'package:legava/ui/rss/article/rss_read_record_navigator.dart';
import 'package:legava/ui/rss/favorites/rss_favorites_activity.dart';
import 'package:legava/ui/rss/subscription/rule_sub_activity.dart';
import 'package:legava/ui/browser/browser_home_page.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/utils/color_utils.dart';

/// RSS 订阅页面
///
/// 对应原项目 RssFragment
/// 布局：TitleBar（搜索栏 + 收藏/分组/设置按钮）+ 4 列网格
class RssPage extends ConsumerStatefulWidget {
  const RssPage({super.key});

  @override
  ConsumerState<RssPage> createState() => _RssPageState();
}

class _RssPageState extends ConsumerState<RssPage> {
  /// 搜索关键词（对应原项目 searchView）
  String _searchKey = '';

  /// 分组列表（对应原项目 groups）
  final LinkedHashSet<String> _groups = LinkedHashSet<String>();

  /// 订阅源数据流订阅
  StreamSubscription<List<RssSource>>? _rssFlowJob;

  /// 分组数据流订阅
  StreamSubscription<List<String>>? _groupsFlowJob;

  /// 当前显示的订阅源列表
  List<RssSource> _sources = [];

  /// 搜索控制器
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _initGroupData();
    _upRssFlowJob();
  }

  @override
  void dispose() {
    unawaited(_rssFlowJob?.cancel());
    unawaited(_groupsFlowJob?.cancel());
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 初始化分组数据（对应原项目 initGroupData Line 140-155）
  void _initGroupData() {
    unawaited(_groupsFlowJob?.cancel());
    _groupsFlowJob = appDb.rssSourceDao.flowEnabledGroups().listen((groups) {
      if (mounted) {
        setState(() {
          _groups.clear();
          _groups.addAll(groups);
        });
      }
    });
  }

  /// 更新 RSS 数据流（对应原项目 upRssFlowJob Line 157-178）
  void _upRssFlowJob([String? searchKey]) {
    unawaited(_rssFlowJob?.cancel());

    Stream<List<RssSource>> stream;
    if (searchKey == null || searchKey.isEmpty) {
      stream = appDb.rssSourceDao.flowEnabled();
    } else if (searchKey.startsWith('group:')) {
      final key = searchKey.substring('group:'.length);
      stream = appDb.rssSourceDao.flowEnabledByGroup(key);
    } else {
      stream = appDb.rssSourceDao.flowEnabledSearch(searchKey);
    }

    _rssFlowJob = stream.listen((sources) {
      if (mounted) {
        setState(() {
          _sources = sources;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(rssViewModelProvider.notifier);
    final theme = Theme.of(context);

    // 对应原项目 view_search.xml: 圆角半透明背景搜索栏
    final searchBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);

    // 对齐原项目 searchView.applyTint(primaryTextColor)
    // isDarkTheme 语义为 isColorLight(primaryColor), 浅色 primary 返回深色文字, 深色 primary 返回浅色文字
    final searchTextColor = ColorUtils.getPrimaryTextColor(
      ColorUtils.isColorLight(theme.primaryColor),
    );

    return Scaffold(
      appBar: AppBar(
        // 对应原项目 TitleBar: 标题 + 搜索栏嵌入
        title: SizedBox(
          height: 30,
          // 对应原项目 bg_searchview: 圆角35dp半透明背景
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            decoration: InputDecoration(
              // 对应原项目 queryHint = "订阅"
              hintText: 'rss'.getString(context),
              // 对齐原项目 searchView.applyTint(primaryTextColor)
              hintStyle: TextStyle(
                fontSize: 14,
                color: searchTextColor.withValues(alpha: 0.6),
              ),
              // 对应原项目 searchHintIcon = ic_search_hint
              prefixIcon: Icon(
                Icons.search,
                size: 16,
                color: searchTextColor.withValues(alpha: 0.7),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 28),
              suffixIcon: _searchKey.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        _searchKey = '';
                        _upRssFlowJob();
                      },
                      child: Icon(
                        Icons.clear,
                        size: 16,
                        color: searchTextColor.withValues(alpha: 0.7),
                      ),
                    )
                  : null,
              suffixIconConstraints: const BoxConstraints(minWidth: 28),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(),
              filled: true,
              fillColor: searchBgColor,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(35),
                borderSide: BorderSide.none,
              ),
            ),
            style: TextStyle(fontSize: 14, color: searchTextColor),
            // 对应原项目 RssFragment.kt:112 searchView.isSubmitButtonEnabled = true
            textInputAction: TextInputAction.search,
            onChanged: (value) {
              _searchKey = value;
              _upRssFlowJob(value);
            },
          ),
        ),
        actions: [
          // 阅读记录（对应原项目 main_rss.xml: menu_read_record）
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'read_record'.getString(context),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => ReadRecordDialog(
                  onRecordTap: (record) => openRssReadRecord(context, record),
                ),
              );
            },
          ),
          // 收藏按钮（对应原项目 menu_rss_star: ic_star, showAsAction=always）
          IconButton(
            icon: const Icon(Icons.star),
            tooltip: 'favorite'.getString(context),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RssFavoritesActivity()),
              );
            },
          ),
          // 分组按钮（对应原项目 menu_group: ic_groups, 带子菜单）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: 'group'.getString(context),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            onSelected: (value) {
              _searchController.text = value;
              _searchKey = value;
              _upRssFlowJob(value);
            },
            itemBuilder: (context) {
              return _groups.map((group) {
                return PopupMenuItem<String>(
                  value: 'group:$group',
                  child: Text(group),
                );
              }).toList();
            },
          ),
          // 设置按钮（对应原项目 menu_rss_config: ic_settings, 打开 RssSourceActivity）
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'setting'.getString(context),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const RssSourceActivity()),
              );
            },
          ),
        ],
      ),
      // 对应原项目 fragment_rss.xml: GridLayoutManager + spanCount=4
      // 原项目固定 4 列网格,无布局切换功能
      // 入口固定、网格滚动：规则订阅与浏览器入口始终可见，
      // 仅订阅源网格随内容滚动，避免项目多时入口被推出视野。
      body: Column(
        children: [
          _buildRuleSubEntry(),
          _buildBrowserEntry(),
          Expanded(child: _buildGridView(notifier)),
        ],
      ),
    );
  }

  /// 构建网格视图（对应原项目 fragment_rss.xml: GridLayoutManager + spanCount=4）
  Widget _buildGridView(RssViewModel notifier) {
    // 使用 LayoutBuilder 获取实际可用宽度，避免 MediaQuery.sizeOf 与实际不一致
    return LayoutBuilder(
      builder: (context, constraints) {
        // 动态计算 childAspectRatio，对应原项目 item_rss.xml: height=wrap_content
        // 原项目 item 高度: padding(16) + icon(50) + marginTop(16) + text(2行13sp≈34) + padding(16) = 132dp
        // Flutter 文字渲染含 ascent/descent 度量, 实际高度略大于 13*行高*2,
        // 增加 buffer 至 142.0 以避免 overflow
        final availableWidth =
            constraints.maxWidth -
            16 -
            24; // sliver padding(8*2) + cross spacing(8*3)
        final cellWidth = availableWidth / 4;
        const itemHeight = 142.0; // padding(32) + icon(50) + spacing(16) + text(34) + buffer(10)
        final childAspectRatio = cellWidth / itemHeight;

        return CustomScrollView(
          slivers: [
            // 空状态提示（对应原项目 tv_empty_msg: R.string.rss_source_empty）
            // 原项目 visibility=gone, 仅在数据为空时显示
            if (_sources.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Text(
                      'rss_source_empty'.getString(context),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).textTheme.bodyMedium?.color
                            ?.withValues(alpha: 0.54),
                      ),
                    ),
                  ),
                ),
              )
            else
              // 订阅源网格（对应原项目 GridLayoutManager spanCount=4）
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4, // 对应原项目 spanCount=4
                    childAspectRatio: childAspectRatio,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final source = _sources[index];
                    return RepaintBoundary(
                      child: _buildRssSourceGridItem(source, notifier),
                    );
                  }, childCount: _sources.length),
                ),
              ),
          ],
        );
      },
    );
  }

  /// 构建订阅源网格项（对应原项目 item_rss.xml）
  /// 原项目布局：图标(50dp x 50dp, radius=12dp)在上，名称(13sp, 2行, secondaryText)在下, padding 16dp
  Widget _buildRssSourceGridItem(RssSource source, RssViewModel notifier) {
    return GestureDetector(
      onLongPressStart: (details) =>
          _showItemMenu(source, notifier, details.globalPosition),
      behavior: HitTestBehavior.translucent,
      child: InkWell(
        onTap: () => _openRss(source, notifier),
        child: Padding(
          // 对应原项目 item_rss.xml: padding 16dp
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // 图标（对应原项目 iv_icon: 50dp x 50dp, radius=12dp）
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: source.sourceIcon.isNotEmpty
                      ? Image.network(
                          source.sourceIcon,
                          cacheWidth: 100,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.rss_feed,
                            size: 30,
                            color: Colors.grey,
                          ),
                        )
                      : const Icon(
                          Icons.rss_feed,
                          size: 30,
                          color: Colors.grey,
                        ),
                ),
              ),
              const SizedBox(height: 16),
              // 名称（对应原项目 tv_name: 13sp, 2行, secondaryText, 居中, ellipsize=end）
              // 原项目 textColor=@color/secondaryText (#8a000000), 不区分 enabled/disabled
              Text(
                source.sourceName,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  // 对齐 @color/secondaryText = #8a000000 (54% black)
                  color: Theme.of(context).textTheme.bodyMedium?.color
                      ?.withValues(alpha: 0.54),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建规则订阅入口（对应原项目 addHeaderView Line 129-137）
  /// 原项目使用 ItemRssBinding 布局：图标(image_legado) + 名称(规则订阅)
  /// 列表项横向布局：图标在左，名称在右
  Widget _buildRuleSubEntry() {
    return InkWell(
      onTap: () {
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const RuleSubActivity()));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            // 图标（对应原项目 ivIcon: image_legado）
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              ),
              child: const Icon(Icons.subscriptions, size: 24),
            ),
            const SizedBox(width: 16),
            // 名称（对应原项目 tvName: 规则订阅）
            Expanded(
              child: Text(
                'rule_subscription'.getString(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建浏览器入口（Flutter 新增）
  ///
  /// 风格与「规则订阅」入口保持一致：左侧图标 + 右侧名称。
  /// 点击进入浏览器主页，搜索区域与网址收藏都在该页面内，
  /// 从而避免功能区挤占订阅源网格的展示空间。
  Widget _buildBrowserEntry() {
    return InkWell(
      onTap: () {
        Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const BrowserHomePage()));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: Theme.of(context).primaryColor.withValues(alpha: 0.1),
              ),
              child: const Icon(Icons.language, size: 24),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'browser'.getString(context),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示长按菜单（对应原项目 RssAdapter.showMenu + rss_main_item.xml）
  /// 使用长按位置定位菜单，使菜单显示在项目附近
  void _showItemMenu(RssSource source, RssViewModel notifier, Offset position) {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final RelativeRect relativeRect = RelativeRect.fromRect(
      Rect.fromPoints(position, position),
      Offset.zero & overlay.size,
    );
    unawaited(
      showMenu<String>(
        context: context,
        position: relativeRect,
        items: [
          // 置顶（对应原项目 menu_top, R.string.to_top）
          PopupMenuItem(value: 'top', child: Text('to_top'.getString(context))),
          // 编辑（对应原项目 menu_edit, R.string.edit）
          PopupMenuItem(value: 'edit', child: Text('edit'.getString(context))),
          // 登录（对应原项目 RssAdapter.kt:68，仅 loginUrl 非空显示）
          if ((source.loginUrl ?? '').isNotEmpty)
            PopupMenuItem(
              value: 'login',
              child: Text('login'.getString(context)),
            ),
          // 禁用源（对应原项目 menu_disable, R.string.disable_source）
          PopupMenuItem(
            value: 'disable',
            child: Text('disable_source'.getString(context)),
          ),
          // 删除（对应原项目 menu_del, R.string.delete）
          PopupMenuItem(
            value: 'delete',
            child: Text('delete'.getString(context)),
          ),
        ],
      ).then((value) {
        if (value == null || !mounted) return;
        switch (value) {
          case 'top':
            unawaited(notifier.topSource([source]));
            break;
          case 'edit':
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    RssSourceEditActivity(sourceUrl: source.sourceUrl),
              ),
            );
            break;
          case 'login':
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SourceLoginActivity(
                  sourceKey: source.sourceUrl,
                  sourceType: 'rssSource',
                ),
              ),
            );
            break;
          case 'disable':
            unawaited(notifier.disable(source));
            break;
          case 'delete':
            unawaited(_showDeleteConfirmDialog(source, notifier));
            break;
        }
      }),
    );
  }

  /// 显示删除确认对话框
  ///
  /// 对应原项目 RssFragment.del(rssSource) Line 209-217:
  /// alert(R.string.draw) { setMessage(getString(R.string.sure_del) + "\n" + rssSource.sourceName) }
  /// R.string.draw = "提醒", R.string.sure_del = "是否确认删除？"
  Future<void> _showDeleteConfirmDialog(
    RssSource source,
    RssViewModel notifier,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('draw'.getString(context)),
        content: Text(I18nFmt.confirmDeleteWithName(source.sourceName)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'delete'.getString(context),
              style: const TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await notifier.del([source]);
      // 删除后手动从列表移除，避免 Drift 嵌套事务导致流不自动触发 UI 更新
      if (mounted) {
        setState(() {
          _sources.removeWhere((s) => s.sourceUrl == source.sourceUrl);
        });
      }
    }
  }

  /// 打开订阅源
  ///
  /// 对应原项目: RssFragment.openRss(rssSource: RssSource)
  Future<void> _openRss(RssSource source, RssViewModel notifier) async {
    try {
      if (source.singleUrl) {
        final url = await notifier.getSingleUrl(source);

        if (!mounted) return;

        if (url == null || url.isEmpty) {
          AppToast.showMessage(AppI18n.t('wrong_format'));
          return;
        }
        if (url.startsWith('http')) {
          // 对应上游 ReadRssActivity 的 singleUrl 模式：
          // 无分类、无列表规则，直接把地址当网页显示。
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => RssSingleUrlPage(source: source, url: url),
            ),
          );
        } else {
          await _openExternalUrl(url);
        }
      } else {
        // 对应上游 RssFragment.launchRssWithHtml：
        // startHtml 非空时先求值（支持 @js: / <js>），拿到 HTML 就打开「启动页」，
        // 否则进分类页。
        final startHtml = await _resolveStartHtml(source);
        if (!mounted) return;
        if (startHtml != null && startHtml.trim().isNotEmpty) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ReadRssActivity(
                origin: source.sourceUrl,
                title: source.sourceName,
                startHtml: startHtml,
              ),
            ),
          );
          return;
        }
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RssSortActivity(url: source.sourceUrl),
          ),
        );
      }
    } catch (e) {
      if (mounted) AppToast.showMessage('$e');
    }
  }

  /// 求值 `RssSource.startHtml`（对应上游 `RssViewModel.launchRssWithHtml`）
  ///
  /// - `@js:` / `<js>` 形式交给源作用域执行 JS；
  /// - 其它情况原样作为 HTML；
  /// - 求值失败/为空时返回 null，调用方回退到分类页。
  Future<String?> _resolveStartHtml(RssSource source) async {
    final raw = source.startHtml;
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final trimmed = raw.trim();
      if (trimmed.startsWith('@js:')) {
        final result = await source.evalJSAsync(trimmed.substring(4));
        return result?.toString();
      }
      if (trimmed.startsWith('<js>')) {
        final end = trimmed.lastIndexOf('<');
        if (end <= 4) return null;
        final result = await source.evalJSAsync(trimmed.substring(4, end));
        return result?.toString();
      }
      return raw;
    } catch (e) {
      AppLog().put('解析订阅源 startHtml 失败', error: e);
      return null;
    }
  }

  /// 打开外部 URL
  Future<void> _openExternalUrl(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(I18nFmt.openUrlUnableArg(url))));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.openUrlFailedArg(e))));
    }
  }
}
