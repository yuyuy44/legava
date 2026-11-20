/// 发现页面 - 对应原 Android 项目的 ExploreFragment
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/data/entities/rule/explore_kind.dart';
import 'package:legava/data/entities/rule/flex_child_style.dart';
import 'package:legava/helpers/source/book_source_extensions.dart';
import 'package:legava/ui/book/explore/explore_activity.dart';
import 'package:legava/ui/book/search/book_search_activity.dart';
import 'package:legava/ui/book/search/search_scope.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/book/source/manage/book_source_activity.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/skeleton.dart'; // 骨架屏（加载占位）

import 'explore_view_model.dart';

/// 发现页面
class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  /// EventBus 取消订阅函数列表
  final List<void Function()> _eventUnsubscribes = [];

  @override
  void initState() {
    super.initState();
    // 监听发现页折叠事件（对应原项目 ExploreFragment.compressExplore 双击 Tab 调用）
    _eventUnsubscribes.add(
      observeEvent(EventBus.exploreCompress, (_) {
        compressExplore();
      }),
    );
  }

  @override
  void dispose() {
    for (final unsubscribe in _eventUnsubscribes) {
      unsubscribe();
    }
    _scrollController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  /// 折叠已展开项并滚动到顶部（对应原项目 ExploreFragment.compressExplore()）
  ///
  /// 先尝试折叠已展开项，如果没有已展开项则滚动到顶部
  /// 对应原项目 EInk 模式判断: EInk 用 scrollToPosition（瞬时），非 EInk 用 smoothScrollToPosition（动画）
  void compressExplore() {
    final viewModel = ref.read(exploreViewModelProvider.notifier);
    final compressed = viewModel.compressExplore();
    if (!compressed) {
      // 没有已展开项，滚动到顶部
      if (_scrollController.hasClients) {
        if (AppConfig.instance.isEInkMode) {
          // EInk 模式: 瞬时滚动（对应原项目 rvFind.scrollToPosition(0)）
          _scrollController.jumpTo(0);
        } else {
          // 非 EInk: 动画滚动（对应原项目 rvFind.smoothScrollToPosition(0)）
          _scrollController.animateTo(
            0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exploreViewModelProvider);
    final viewModel = ref.read(exploreViewModelProvider.notifier);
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
              // 对应原项目 ExploreFragment.kt:97 searchView.queryHint = getString(R.string.screen_find)
              hintText: 'screen_find'.getString(context),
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
              suffixIcon: _searchController.text.isNotEmpty
                  ? GestureDetector(
                      onTap: () {
                        _searchController.clear();
                        viewModel.search(null);
                        setState(() {});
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
            textInputAction: TextInputAction.search,
            onChanged: (value) {
              viewModel.search(value.isEmpty ? null : value);
              setState(() {});
            },
          ),
        ),
        actions: [
          // 书源管理入口（对应原项目 main_explore.xml 的 menu_source_manage）
          IconButton(
            icon: const Icon(Icons.source_outlined),
            tooltip: 'book_source_manage'.getString(context),
            color: Theme.of(context).appBarTheme.foregroundColor,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BookSourceManageScreen(),
                ),
              );
            },
          ),
          // 分组菜单按钮（对应原项目 menu_group: ic_groups, 带子菜单）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            tooltip: 'group'.getString(context),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            onSelected: (group) {
              _searchController.text = group.isEmpty ? '' : 'group:$group';
              viewModel.search(group.isEmpty ? null : 'group:$group');
              setState(() {});
            },
            itemBuilder: (context) {
              // 首项「全部书源」（对应原项目 menu_group_all）：清空分组筛选
              return [
                PopupMenuItem(
                  value: '',
                  child: Text('all_source'.getString(context)),
                ),
                ...state.groups.map(
                  (group) => PopupMenuItem(value: group, child: Text(group)),
                ),
              ];
            },
          ),
        ],
      ),
      // 原项目 ExploreFragment.kt:167 只有 tvEmptyMsg 文本提示，无加载态。
      // 此处**保留骨架屏**：加载中预示列表布局，观感优于空白或仅文本，
      // 属合理且更优的增强，不必强制对齐原项目。
      body: state.sources.isEmpty
          ? (state.isLoading
                ? const SkeletonList()
                : Center(
                    child: (state.searchKey == null || state.searchKey!.isEmpty)
                        ? Text('no_explore_source'.getString(context))
                        : const SizedBox.shrink(),
                  ))
          // 快速滚动条（对应上游 showDiscoveryFastScroller）：
          // 开启时常驻拖动把手，关闭时保持系统默认（仅滚动时出现）
          : Scrollbar(
              controller: _scrollController,
              thumbVisibility: AppConfig.instance.showDiscoveryFastScroller,
              child: ListView.builder(
                controller: _scrollController,
                itemCount: state.sources.length,
                itemBuilder: (context, index) {
                  final source = state.sources[index];
                  final isExpanded = state.expandedIndex == index;
                  return _ExploreSourceItem(
                    // 必须按书源标识给 key。
                    //
                    // 本项是 StatefulWidget，分类结果 _exploreKinds 缓存在 State 里。
                    // ListView.builder 按 index 复用 widget，源列表一旦变化
                    //（搜索/分组/排序/启停/编辑后刷新），第 N 位会换成另一个源，
                    // 却复用同一个 State —— 于是该行显示**上一个源**的分类，
                    // 且 didUpdateWidget 的判据（isExpanded/kindsVersion）没变，
                    // 不会触发重载。按 bookSourceUrl 设 key 可让 State 跟随书源。
                    key: ValueKey(source.bookSourceUrl),
                    source: source,
                    isExpanded: isExpanded,
                    // 分类刷新版本号：点击按钮后递增，触发重新执行发现页脚本
                    kindsVersion: state.kindsVersion,
                    onToggle: () => viewModel.toggleExpand(index),
                    onExploreKindTap: (kind) =>
                        _openExplore(source, kind, index, viewModel),
                    onLongPress: (details) => _showItemMenu(
                      source,
                      index,
                      viewModel,
                      details.globalPosition,
                    ),
                  );
                },
              ),
            ),
    );
  }

  /// 打开发现分类详情
  ///
  /// 对应原项目 ExploreFragment.openExplore()
  void _openExplore(
    BookSourcePart source,
    ExploreKind kind,
    int index,
    ExploreViewModel viewModel,
  ) {
    // 按钮项：不跳转，执行 action 后重新生成发现页
    //（如七猫源的频道切换、分组展开折叠、筛选条件设置）
    if (kind.isButton) {
      unawaited(
        _runButtonAction(source, kind.action!, kind.title, index, viewModel),
      );
      return;
    }
    // select / toggle / text：先选值，把「标题 -> 值」写进 infoMap，
    // 再执行 action（上游 ExploreAdapter 的 Type.select / toggle / text）
    if (kind.isSelect) {
      unawaited(_pickSelectValue(source, kind, index, viewModel));
      return;
    }
    if (kind.isToggle) {
      unawaited(_toggleKindValue(source, kind, index, viewModel));
      return;
    }
    if (kind.isText) {
      unawaited(_inputKindValue(source, kind, index, viewModel));
      return;
    }
    if (kind.url == null || kind.url!.isEmpty) return;
    if (kind.title.startsWith('ERROR:')) {
      // 显示错误详情
      unawaited(
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Text('error'.getString(context)),
            content: Text(kind.url ?? ''),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('confirm'.getString(context)),
              ),
            ],
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ExploreActivity(
          sourceUrl: source.bookSourceUrl,
          exploreUrl: kind.url!,
          exploreName: kind.title,
          // 发现 Tab 是「发现入口」，对应上游 putExtra("showExploreCategories", true)
          fromDiscovery: true,
        ),
      ),
    );
  }

  /// 执行发现页按钮的 action，并重新生成发现页
  ///
  /// 按钮的 action 通常通过 source.setVariable() 改变书源状态
  ///（当前频道、展开的分组、筛选条件等），再调用 java.refreshExplore()。
  /// 状态变了就必须清掉发现页缓存，否则仍会读到旧结果。
  Future<void> _runButtonAction(
    BookSourcePart source,
    String action,
    String buttonName,
    int index,
    ExploreViewModel viewModel, {
    Map<String, String>? infoMap,
  }) async {
    try {
      final full = await appDb.bookSourceDao.getBookSource(
        source.bookSourceUrl,
      );
      if (full == null) return;
      await full.runExploreAction(
        action,
        buttonName: buttonName,
        infoMap: infoMap,
      );
    } catch (e) {
      // 对齐上游 evalButtonClick：脚本执行异常写 AppLog；
      // 仍需继续刷新，避免界面无响应。
      AppLog().put(
        'ExploreUI Button $buttonName JavaScript error\n$e',
        error: e,
      );
    }
    // 刷新是「发起后不管」的副作用，无需等待，但必须显式写明，
    // 否则 discarded_futures 无法区分「刻意不等待」与「忘了等待」。
    unawaited(_refreshExplore(source, index, viewModel));
  }

  /// 控件当前取值（`标题 -> 值`）
  ///
  /// 上游 ExploreAdapter 用一个共享的 infoMap：select/toggle/text 选中后
  /// 写入 `infoMap[标题]`，随后执行的 action 用 `infoMap['标题']` 读取
  ///（苹果聚合源的接口切换就是这个机制）。
  final Map<String, String> _controlValues = {};

  /// 交给 action 的取值表（拷贝，避免 action 内改动污染本状态）
  Map<String, String> _buildInfoMap() => Map<String, String>.of(_controlValues);

  /// select 控件：弹出选项，选中后执行 action
  Future<void> _pickSelectValue(
    BookSourcePart source,
    ExploreKind kind,
    int index,
    ExploreViewModel viewModel,
  ) async {
    final chars = kind.charList;
    if (chars.isEmpty) return;
    final current =
        _controlValues[kind.title] ?? kind.defaultChar ?? chars.first;
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(kind.literalViewName ?? kind.title),
        children: [
          for (final value in chars)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(value),
              child: Row(
                children: [
                  Icon(
                    value == current
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: value == current
                        ? Theme.of(dialogContext).colorScheme.primary
                        : Theme.of(dialogContext).colorScheme.outline,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(value)),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    _controlValues[kind.title] = picked;
    await _runButtonAction(
      source,
      kind.action ?? '',
      kind.title,
      index,
      viewModel,
      infoMap: _buildInfoMap(),
    );
  }

  /// toggle 控件：点击在 chars 间循环切换后执行 action
  Future<void> _toggleKindValue(
    BookSourcePart source,
    ExploreKind kind,
    int index,
    ExploreViewModel viewModel,
  ) async {
    final chars = kind.charList;
    if (chars.isEmpty) return;
    final current =
        _controlValues[kind.title] ?? kind.defaultChar ?? chars.first;
    final currentIndex = chars.indexOf(current);
    final next = chars[(currentIndex + 1) % chars.length];
    _controlValues[kind.title] = next;
    await _runButtonAction(
      source,
      kind.action ?? '',
      kind.title,
      index,
      viewModel,
      infoMap: _buildInfoMap(),
    );
  }

  /// text 控件：弹输入框，确认后执行 action
  Future<void> _inputKindValue(
    BookSourcePart source,
    ExploreKind kind,
    int index,
    ExploreViewModel viewModel,
  ) async {
    final controller = TextEditingController(
      text: _controlValues[kind.title] ?? kind.defaultChar ?? '',
    );
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(kind.literalViewName ?? kind.title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(isDense: true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('no'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(controller.text),
            child: Text('confirm'.getString(dialogContext)),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;
    _controlValues[kind.title] = value;
    await _runButtonAction(
      source,
      kind.action ?? '',
      kind.title,
      index,
      viewModel,
      infoMap: _buildInfoMap(),
    );
  }

  /// 显示书源项长按菜单（对应原项目 PopupMenu，不是 BottomSheet）
  ///
  /// 对应原项目 ExploreAdapter.showMenu()
  void _showItemMenu(
    BookSourcePart source,
    int index,
    ExploreViewModel viewModel,
    Offset? position,
  ) {
    // 对应原项目 explore_item.xml 的 PopupMenu
    //
    // 位置原先被硬编码为屏幕右上角，与长按的书源项毫无关联，
    // 长按列表下方的书源时菜单会跑到很远的角落。
    // 改为在实际长按的位置弹出。
    final size = MediaQuery.of(context).size;
    final Offset anchor = position ?? Offset(size.width, 0);
    unawaited(
      showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          anchor.dx,
          anchor.dy,
          size.width - anchor.dx,
          size.height - anchor.dy,
        ),
        items: [
          // 编辑书源（对应原项目 menu_edit）
          PopupMenuItem(value: 'edit', child: Text('edit'.getString(context))),
          // 置顶（对应原项目 menu_top）
          PopupMenuItem(value: 'top', child: Text('to_top'.getString(context))),
          // 登录书源（对应原项目 menu_login）- 仅当有登录URL时显示
          if (source.hasLoginUrl)
            PopupMenuItem(
              value: 'login',
              child: Text('login'.getString(context)),
            ),
          // 搜索书源（对应原项目 menu_search）
          PopupMenuItem(
            value: 'search',
            child: Text('search'.getString(context)),
          ),
          // 刷新探索分类（对应原项目 menu_refresh）
          PopupMenuItem(
            value: 'refresh',
            child: Text('refresh'.getString(context)),
          ),
          // 删除（对应原项目 menu_del）
          PopupMenuItem(
            value: 'delete',
            child: Text('delete'.getString(context)),
          ),
        ],
      ).then((value) {
        if (value == null || !mounted) return;
        switch (value) {
          case 'edit':
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    BookSourceEditActivity(bookSourceUrl: source.bookSourceUrl),
              ),
            );
            break;
          case 'top':
            unawaited(viewModel.topSource(source));
            break;
          case 'login':
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SourceLoginActivity(
                  sourceType: 'bookSource',
                  sourceKey: source.bookSourceUrl,
                ),
              ),
            );
            break;
          case 'search':
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => SearchScreen(
                  searchScope: SearchScope.fromBookSourcePart(source)
                      .toString(),
                ),
              ),
            );
            break;
          case 'refresh':
            unawaited(_refreshExplore(source, index, viewModel));
            break;
          case 'delete':
            _showDeleteConfirmDialog(source, viewModel);
            break;
        }
      }),
    );
  }

  /// 刷新探索分类
  ///
  /// 对应原项目 ExploreAdapter 中刷新分类的逻辑:
  /// 直接调用 BookSourcePart.clearExploreKindsCache() 扩展方法,
  /// 内部委托给 BookSource.clearExploreKindsCache()。
  Future<void> _refreshExplore(
    BookSourcePart source,
    int index,
    ExploreViewModel viewModel,
  ) async {
    try {
      await source.clearExploreKindsCache();
    } catch (e) {
      // 忽略(BookSource 不存在等异常)
    }
    // 用 refreshKinds 而非 compressExplore + toggleExpand：
    // 后者两次状态变更会合并到同一帧，Widget 重建时 isExpanded 前后都是
    // true，didUpdateWidget 判定无变化而跳过加载 —— 界面毫无反应。
    // refreshKinds 递增 kindsVersion，显式触发重新执行发现页脚本。
    viewModel.refreshKinds(index);
  }

  /// 显示删除确认对话框
  // 对应原项目 ExploreFragment.deleteSource Line 215-219
  // alert(R.string.draw) { setMessage(R.string.sure_del + "\n" + source.bookSourceName) ... }
  void _showDeleteConfirmDialog(
    BookSourcePart source,
    ExploreViewModel viewModel,
  ) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text(
            I18nFmt.confirmDeleteWithName(source.bookSourceName,),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                unawaited(viewModel.deleteSource(source));
              },
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 书源项 Widget（支持展开/折叠探索分类）
///
/// 对应原项目 ExploreAdapter 中的 ItemFindBookBinding 布局
/// 原项目布局：ll_title（名称 + 加载动画 + 箭头）+ flexbox（分类标签）
class _ExploreSourceItem extends StatefulWidget {
  final BookSourcePart source;
  final bool isExpanded;
  final int kindsVersion;
  final VoidCallback onToggle;
  final void Function(ExploreKind kind) onExploreKindTap;
  // 携带长按位置，使菜单在手指按下的地方弹出，
  // 而不是固定出现在屏幕角落
  final void Function(LongPressStartDetails details) onLongPress;

  const _ExploreSourceItem({
    // 供列表按书源标识复用 State，避免源列表变化时错位
    super.key,
    required this.source,
    required this.isExpanded,
    required this.kindsVersion,
    required this.onToggle,
    required this.onExploreKindTap,
    required this.onLongPress,
  });

  @override
  State<_ExploreSourceItem> createState() => _ExploreSourceItemState();
}

class _ExploreSourceItemState extends State<_ExploreSourceItem> {
  bool _isLoadingKinds = false;
  List<ExploreKind>? _exploreKinds;

  /// 控件动态显示名（viewName 求值结果）
  ///
  /// 上游 `ExploreKind.viewName` 可以是单引号字面量，也可以是 JS 表达式
  ///（如 159txt 的「线路: m.159txt.com」）。求值是异步的，先按 title 渲染，
  /// 求完再替换，避免阻塞分类展示。
  final Map<ExploreKind, String> _viewNames = {};

  @override
  void initState() {
    super.initState();
    if (widget.isExpanded) {
      unawaited(_loadExploreKinds());
    }
  }

  @override
  void didUpdateWidget(_ExploreSourceItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 版本号变化也要重载：点击发现页按钮后 expandedIndex 可能没变，
    // 只有 kindsVersion 递增能表明分类需要重新生成。
    if ((widget.isExpanded && !oldWidget.isExpanded) ||
        (widget.isExpanded && widget.kindsVersion != oldWidget.kindsVersion)) {
      unawaited(_loadExploreKinds());
    } else if (!widget.isExpanded && oldWidget.isExpanded) {
      setState(() {
        _exploreKinds = null;
        _isLoadingKinds = false;
      });
    }
  }

  /// 加载探索分类
  ///
  /// 对应原项目 ExploreAdapter.convert() 中 exIndex == position 的逻辑:
  /// 直接调用 BookSourcePart.exploreKinds() 扩展方法,
  /// 内部委托给 BookSource.exploreKinds()。
  Future<void> _loadExploreKinds() async {
    setState(() {
      _isLoadingKinds = true;
    });

    // 趁用户还在看分类，提前把本书源的 JS worker 启动起来。
    // 分类结果即使命中缓存，这一步也照做——它服务的正是下一步点击标签。
    widget.source.prewarmExploreWorker();

    try {
      final kinds = await widget.source.exploreKinds();

      if (!mounted) return;
      setState(() {
        _isLoadingKinds = false;
        _exploreKinds = kinds;
        _viewNames.clear();
      });
      // 先按 title 渲染，再异步补上 viewName 的动态文案
      unawaited(_resolveViewNames(kinds));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingKinds = false;
        // 标题只给简短提示（完整原因放 url，点击弹窗查看），
        // 避免把整段异常堆栈直接铺在发现页上。
        _exploreKinds = [ExploreKind(title: 'ERROR:加载分类失败', url: e.toString())];
      });
    }
  }

  /// 批量求值控件的 viewName
  ///
  /// 单引号字面量直接取引号内文本（不执行 JS）；其余当表达式求值。
  Future<void> _resolveViewNames(List<ExploreKind> kinds) async {
    final resolved = <ExploreKind, String>{};
    final pending = <ExploreKind>[];
    final scripts = <String>[];

    for (final kind in kinds) {
      final literal = kind.literalViewName;
      if (literal != null) {
        resolved[kind] = literal;
        continue;
      }
      final js = kind.viewName;
      if (js == null || js.trim().isEmpty) continue;
      pending.add(kind);
      scripts.add(js);
    }

    // 多个动态文案合并成一次求值：worker 只有一条 reply 槽，不能并发
    // evaluate；逐个 await 又会让控件数量线性叠加到展开耗时上。
    if (pending.isNotEmpty) {
      final values = await widget.source.evalExploreUiJsBatch(scripts);
      for (var i = 0; i < pending.length; i++) {
        final text = values[i];
        if (text != null) resolved[pending[i]] = text;
      }
    }

    if (!mounted || resolved.isEmpty) return;
    setState(() => _viewNames.addAll(resolved));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // 对应原项目 bg_find_book_group: 圆角6dp半透明背景
    final groupBgColor = theme.brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);

    // InkWell 只有 onLongPress（不提供按下位置），
    // 这里用 GestureDetector 的 onLongPressStart 拿到坐标，
    // 点击与水波纹仍交给 InkWell。
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: widget.onLongPress,
      child: InkWell(
        onTap: widget.onToggle,
        child: Padding(
          // 对应原项目 item_find_book.xml: padding 16dp水平, 12dp垂直
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 标题行（对应原项目 ll_title: 名称 + 加载动画 + 箭头）
              Container(
                // 对应原项目 bg_find_book_group: 圆角6dp半透明背景
                decoration: BoxDecoration(
                  color: groupBgColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  children: [
                    // 书源名称（对应原项目 tv_name: weight=1, primaryText）
                    Expanded(
                      child: Text(
                        widget.source.bookSourceName,
                        style: TextStyle(
                          fontSize: 16,
                          color: theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                    ),
                    // 加载动画（对应原项目 rotate_loading: 20dp x 20dp）
                    if (_isLoadingKinds)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    // 展开/折叠箭头（对应原项目 iv_status: 20dp x 20dp, ic_arrow_right/ic_arrow_down）
                    Icon(
                      widget.isExpanded
                          ? Icons.keyboard_arrow_down
                          : Icons.keyboard_arrow_right,
                      size: 20,
                      color: theme.hintColor,
                    ),
                  ],
                ),
              ),
              // 探索分类标签区域（对应原项目 flexbox: marginTop=8dp, padding=3dp）
              if (widget.isExpanded) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 8, right: 8, top: 8),
                  child: _isLoadingKinds
                      ? const SizedBox.shrink()
                      : _exploreKinds != null && _exploreKinds!.isNotEmpty
                      ? Builder(
                          builder: (context) {
                            // 预计算 screenWidth 避免每个 chip 调用 MediaQuery.of
                            // 使用 sizeOf 仅订阅 size 变化（对应原项目 View 宽度属性访问）
                            final screenWidth = MediaQuery.sizeOf(context)
                                .width;
                            return _buildKindsLayout(
                              _exploreKinds!,
                              screenWidth,
                            );
                          },
                        )
                      : _exploreKinds != null && _exploreKinds!.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'no_explore_kind'.getString(context),
                            style: const TextStyle(color: Colors.grey),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// 构建分类标签（对应原项目 item_fillet_text.xml）
  /// 原项目：圆角16dp按钮风格，14sp文字，margin=3dp，padding 4dp上下/12dp左右
  Widget _buildKindChip(
    ExploreKind kind,
    FlexChildStyle kindStyle,
    double screenWidth,
  ) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = theme.colorScheme.primary;

    // 交互控件（button / select / toggle / text）与普通标签（打开列表）
    // 用不同外观区分。
    //
    // 原项目两者样式完全一致，但它们是两类操作：标签点了会打开新列表，
    // 控件点了会改变当前页内容。混在一起时无法分辨，也看不出选中了哪个。
    final isButton = kind.isControl;

    // 错误项：发现页脚本执行失败时生成的提示标签。
    //
    // 原项目把它显示为 `ERROR:<消息>` 的普通标签，点击弹窗看堆栈。
    // 这里额外用错误色 + 图标标出，避免和正常分类混淆。
    final isError = kind.title.startsWith('ERROR:');
    final errorColor = theme.colorScheme.error;

    // 无 url 的普通项：分组分隔条（「▱▱▱▱男频榜单▱▱▱▱」「——」）之类，
    // 点了没有目标。上游只是把 onTap 置空，外观与可点击分类完全一致，
    // 用户看不出哪些能点；这里额外弱化（无底色、次要文字色），
    // 让「能点的分类」和「纯标题/分隔条」一眼可分。
    final isPlain =
        !isButton && !isError && (kind.url == null || kind.url!.isEmpty);

    // 对应原项目 selector_fillet_btn_bg: 圆角16dp半透明背景
    final chipBgColor = (isButton || isError || isPlain)
        ? Colors.transparent
        : (isDark
              ? Colors.white.withValues(alpha: 0.15)
              : Colors.black.withValues(alpha: 0.08));

    // 对应原项目 item_fillet_text.xml: 14sp, primaryText
    final textStyle = TextStyle(
      fontSize: 14,
      color: isError
          ? errorColor
          : isPlain
          ? theme.colorScheme.outline
          : (isButton ? accent : theme.textTheme.bodyLarge?.color),
      fontWeight: (isButton || isError) ? FontWeight.w600 : FontWeight.normal,
    );

    // 是否可点击：有 url 的普通分类、type=button 的按钮项，或错误项（查看原因）。
    //
    // 原项目仅以 url 是否为空判断（url 为空时 setOnClickListener(null)），
    // 但按钮项天然没有 url，只有 action（JS）。若沿用该判断，
    // 按钮的 onTap 恒为 null，点了完全没反应——表现为发现页「有一部分点不动」。
    final tappable =
        isButton || isError || (kind.url != null && kind.url!.isNotEmpty);

    // 用 Ink 而非 Container + decoration：
    // Container 的背景色绘制在 InkWell 的水波纹**之上**，会把按压反馈完全
    // 盖住，导致点上去毫无反应感。
    // 原项目用 selector_fillet_btn_bg（按压态变色）提供了这个反馈，
    // Ink 会把装饰画在 Material 上，水波纹才可见。
    //
    // 说明：原项目 UI 层没有「选中态」概念，当前频道由书源自己在标题里
    // 写入 ● 等符号表示，故这里不对标题里的符号做特殊着色。
    Widget chip = Padding(
      // 对应原项目 item_fillet_text.xml: margin=3dp
      padding: const EdgeInsets.all(3),
      child: Ink(
        decoration: BoxDecoration(
          color: chipBgColor,
          // 按钮项 / 错误项描边，与实心标签区分
          border: (isButton || isError)
              ? Border.all(
                  color: (isError ? errorColor : accent).withValues(alpha: 0.7),
                )
              : null,
          // 对应原项目 shape_fillet_btn: 圆角16dp
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: tappable ? () => widget.onExploreKindTap(kind) : null,
          child: Padding(
            // 对应原项目 padding: 4dp上下, 12dp左右
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: isError
                ? Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline, size: 14, color: errorColor),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          // 去掉 ERROR: 前缀，只显示给用户的说明
                          kind.title.substring('ERROR:'.length),
                          style: textStyle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  )
                : Text(
                    // 控件文案：动态 viewName 优先，其次单引号字面量，最后 title
                    _viewNames[kind] ?? kind.literalViewName ?? kind.title,
                    style: textStyle,
                    // 对应上游 ExploreAdapter 的 layout_justifySelf → tv.gravity。
                    // 书源给了 flexBasisPercent（chip 有明确宽度）时对齐才可见，
                    // 自适应宽度的 chip 上三者视觉等价，与原项目一致。
                    textAlign: kindStyle.justifyAlign,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
          ),
        ),
      ),
    );

    // 应用 FlexChildStyle（对应原项目 kind.style().apply(tv)）
    if (kindStyle.layoutFlexBasisPercent > 0) {
      // layoutFlexBasisPercent: 基于父容器宽度的百分比
      chip = SizedBox(
        width: kindStyle.layoutFlexBasisPercent * screenWidth,
        child: chip,
      );
    }

    return chip;
  }

  /// 按 layout_wrapBefore 把分类分行排布
  ///
  /// 发现项的 style 支持 layout_wrapBefore（强制该项另起一行），
  /// 书源正是靠它做出「频道一行、该频道标签一行」的层级排布。
  ///
  /// 原先在单个 Wrap 里用「嵌套 Wrap + 无限宽 SizedBox」取巧实现，
  /// 而 Wrap 对无限宽子项的行为并不保证换行，层级因此丢失，
  /// 表现为所有标签连成一片、看不出分组。
  /// 改为显式按行拆分，每行一个 Wrap，行为确定。
  Widget _buildKindsLayout(List<ExploreKind> kinds, double screenWidth) {
    final rows = <List<ExploreKind>>[];
    var current = <ExploreKind>[];

    for (final kind in kinds) {
      if (kind.getStyle().layoutWrapBefore && current.isNotEmpty) {
        rows.add(current);
        current = <ExploreKind>[];
      }
      current.add(kind);
    }
    if (current.isNotEmpty) rows.add(current);

    // layout_flexBasisPercent 以**父容器**宽度为基准，
    // 而非屏幕宽度（父容器左右各 16dp padding）。
    final parentWidth = screenWidth - 32;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: rows
          .map(
            (row) => Wrap(
              spacing: 6,
              runSpacing: 6,
              children: row
                  .map((k) => _buildKindChip(k, k.getStyle(), parentWidth))
                  .toList(),
            ),
          )
          .toList(),
    );
  }
}
