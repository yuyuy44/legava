library;

import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_selector/file_selector.dart'; // 文件选择器
import 'package:share_plus/share_plus.dart'; // 分享
import 'package:legava/ui/widget/dialog/import_url_dialog.dart'; // 导入URL对话框
import 'package:legava/ui/widget/dialog/text_dialog.dart'; // TextDialog
import 'package:legava/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart'; // DragSelectReorderableListView
import 'package:legava/helpers/config/local_config.dart'; // LocalConfig
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/source_share_passphrase.dart'; // 源分享口令编解码
import 'book_source_view_model.dart';
import 'book_source_sort.dart';
import '../edit/book_source_edit_activity.dart'; // 书源编辑页面
import '../edit/js_source_edit_page.dart'; // JS 单文件书源编辑页
import 'package:legava/ui/association/import_book_source_dialog.dart'; // 导入书源对话框
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/models/js_source/js_source_upsert.dart'; // JsSourceUpsert
import 'group_manage_dialog.dart'; // 分组管理对话框
import 'package:legava/models/check_source.dart'; // CheckSource
import 'package:legava/services/check_source_service.dart'; // checkSourceService
import '../debug/book_source_debug_activity.dart'; // 书源调试页面
import 'book_source_adapter.dart'; // BookSourceItem
import 'package:legava/ui/login/source_login_activity.dart'; // 书源登录
import 'package:legava/ui/book/search/search_scope.dart'; // SearchScope
import 'package:legava/ui/book/search/book_search_activity.dart'; // SearchScreen
import 'package:legava/data/entities/book_source_part.dart'; // BookSourcePart
import 'package:legava/ui/qrcode/qrcode_result.dart'; // QrCodeResult
import 'package:legava/ui/config/check_source_config_dialog.dart'; // CheckSourceConfigDialog
import 'package:legava/models/debug.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:flutter_localization/flutter_localization.dart'; // Debug

part 'book_source_activity_parts.dart';

/// 书源管理界面 - 对应原 Android 项目的 BookSourceActivity.kt
class BookSourceManageScreen extends ConsumerStatefulWidget {
  const BookSourceManageScreen({super.key});

  @override
  ConsumerState<BookSourceManageScreen> createState() =>
      _BookSourceManageScreenState();
}

class _BookSourceManageScreenState
    extends ConsumerState<BookSourceManageScreen> {
  /// 搜索控制器
  final _searchController = TextEditingController();

  /// 是否显示搜索栏
  bool _showSearchBar = false;

  /// 当前搜索词是否来自「校验后自动筛选失效源」
  ///
  /// 这种筛选是**结果视图**，不是用户手动搜索：关键词不该可编辑
  ///（点一下冒出光标会让人以为自己要输入）。点返回或清除即退出。
  bool _isInvalidFilter = false;

  @override
  void initState() {
    super.initState();
    // 恢复校验（对应原项目 resumeCheckSource Line 530-537）
    _resumeCheckSource();
    // 首次帮助提示（对应原项目 Line 154-156: if (!LocalConfig.bookSourcesHelpVersionIsLast) showHelp("SourceMBookHelp")）
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!LocalConfig.bookSourcesHelpVersionIsLast) {
        unawaited(_showHelp());
      }
    });
  }

  @override
  void dispose() {
    // 离开页面前清掉进度 SnackBar：它的时长是分钟级，
    // 不清就会跟着用户跑到下一个页面底部（校验完成与否都碍事）。
    _clearCheckSnackBars();

    // CheckSourceService 是 App 级单例，而 onProgress/onComplete 是 static 字段。
    // 若不在页面销毁时解绑，闭包会一直持有本页的 BuildContext / State / WidgetRef，
    // 造成整棵页面子树无法被 GC。校验任务本身由服务继续持有，不受解绑影响。
    CheckSourceService.onProgress = null;
    CheckSourceService.onComplete = null;
    _searchController.dispose();
    super.dispose();
  }

  /// 恢复校验（对应原项目 resumeCheckSource Line 530-537）
  ///
  /// 页面重建时必须**重新绑定回调**：dispose 里已把 onProgress/onComplete
  /// 置 null（避免闭包持有旧页面的 context），若这里只调 resume()，
  /// 校验虽然仍在后台跑，但新页面收不到任何进度与完成提示。
  void _resumeCheckSource() {
    if (!Debug.isChecking) return;
    // 全部动作延后到首帧之后：
    // initState 阶段本 widget 还没插入树，此时绑定回调 / 推进度会走到
    // ScaffoldMessenger.of(context)，找不到祖先直接抛异常（表现为
    // 「校验中退出页面再回来」时 build 报错并整页白屏）。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _bindCheckCallbacks();
      checkSourceService.resume();
      checkSourceService.notifyCurrentProgress();
    });
  }

  /// 绑定校验的进度 / 完成回调
  ///
  /// 抽成方法供「开始校验」和「重进页面恢复」共用，避免两处逻辑漂移。
  void _bindCheckCallbacks() {
    CheckSourceService.onProgress = (message, current, total) {
      if (!mounted) return;
      // 批次已经结束：迟到的进度回调不能再弹提示。
      // 否则它会顶掉刚显示出来的「校验完成」，并且因为时长很长而一直挂着
      //（书源很多时，尾部任务的进度回调可能晚于批次收尾）。
      if (!checkSourceService.isRunning) return;
      // `0/N` 是启动提示，交给带「停止」按钮的那条 SnackBar 展示。
      // 这里若也弹一条，会把带按钮的那条顶掉（按钮一闪而过）。
      if (current == 0) return;
      // 必须替换而不是排队：showSnackBar 是先进先出队列，
      // 每条都要依次播完，进度一多就会积压，
      // 「校验完成」要等前面全部消失才轮到——看起来像卡住。
      //
      // duration 给足：进度条应当**常驻**，直到下一条进度把它替换、
      // 或全部完成后由 onComplete 用 clearSnackBars() 顶掉。
      // 给 1 秒会导致校验慢时进度条反复消失，界面看着像没在跑。
      //
      // 用 maybeOf 兜底：页面正在销毁/重建的瞬间找不到 ScaffoldMessenger，
      // 用 of() 会抛异常把 build 带崩。
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        // 必须限制内容行数：书源名 + URL 很长时，Text 会横向撑满，
        // 把右侧的 action（关闭按钮）挤出屏幕——看起来就是「没有关闭按钮」。
        SnackBar(
          content: Text(
            message,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          // 1 分钟 + 关闭按钮：
          // - 正常续期靠下一条进度替换（书源间隔通常远小于 1 分钟）
          // - 单源最长 60s（CheckSource.timeout 默认 180s，但常见失败很快），
          //   无新进度期间也会被下一条顶掉
          // - 关闭按钮兜住「onComplete 没能清理」的情况，用户随时能自己收掉
          duration: const Duration(minutes: 1),
          action: SnackBarAction(
            label: 'close'.getString(context),
            onPressed: () => messenger.hideCurrentSnackBar(),
          ),
        ),
      );
    };

    CheckSourceService.onComplete = () {
      if (kDebugMode) {
        debugPrint('[check] onComplete ui mounted=$mounted');
      }
      // 先无条件清一次：onProgress 的进度条时长为 5 分钟，
      // 若因页面销毁走到下面的 return，这条常驻提示会一直挂在底部
      _clearCheckSnackBars();
      if (!mounted) return;
      // 本端增强：本批检查期间收集到的 Packages 兼容缺口。
      // 不自动弹窗打扰，只在完成提示里给一个「查看」入口。
      final report = CheckSourceService.missingPackagesReport();
      final hasMissing = report != '（无）';

      // 先切换筛选、再弹提示：提示里要说明「为什么页面变成了筛选结果」，
      // 否则用户会以为校验把自己带到了另一个页面。
      final filtered = _autoFilterInvalidSources(context, ref);

      // 清空队列：完成提示必须立刻可见，不能被之前的进度条挡住
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger != null) {
        // 带统计：只给一句「校验完成」信息量太少，用户看不出好坏比例
        final buffer = StringBuffer()
          ..write('check_complete'.getString(context))
          ..write(' · ${AppI18n.t('source_check_passed')} ')
          ..write(checkSourceService.passedCount)
          ..write(' / ${AppI18n.t('source_check_failed')} ')
          ..write(checkSourceService.failedCount);
        if (filtered) {
          buffer
            ..write('，')
            ..write('found_invalid_book_source_filtered'.getString(context));
        }
        if (hasMissing) {
          buffer.write('（有兼容缺口）');
        }
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            content: Text(buffer.toString()),
            // 结果明细比缺口更重要（能看出哪个源失败、为什么），
            // 缺口入口挪到明细对话框里
            duration: Duration(seconds: filtered || hasMissing ? 8 : 5),
            action: SnackBarAction(
              label: '查看详情',
              onPressed: () => _showCheckResultDialog(
                context,
                missingReport: hasMissing ? report : null,
              ),
            ),
          ),
        );
      }
    };
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.watch(bookSourceManageProvider.notifier);
    final state = ref.watch(bookSourceManageProvider);

    // 使用 PopScope 拦截返回键（对应原项目 finish Line 765-771）
    return PopScope(
      canPop: !_showSearchBar,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        // 搜索状态下按返回清空搜索（对应原项目 searchView.setQuery("", true)）
        if (_showSearchBar) {
          _searchController.clear();
          notifier.setSearchKey('');
          setState(() {
            _showSearchBar = false;
            _isInvalidFilter = false;
          });
        }
      },
      child: Scaffold(
        appBar: _buildAppBar(context, state, notifier, ref),
        body: Column(
          children: [
            // 筛选结果视图的常驻标识：否则用户只看到列表变短，
            // 分不清「这是筛选后的结果」还是「书源丢了」
            if (_isInvalidFilter) _buildFilterBanner(context, notifier),
            Expanded(child: _buildBody(context, state, notifier)),
          ],
        ),
        // 原项目无 FAB，添加书源仅通过菜单项 menu_add_book_source
      ),
    );
  }

  /// 筛选结果视图的常驻提示条
  ///
  /// 校验完成后会自动把列表切到「失效」筛选。没有这条提示时，
  /// 页面和书源管理页长得完全一样，用户会以为进了另一个页面。
  Widget _buildFilterBanner(
    BuildContext context,
    BookSourceManageNotifier notifier,
  ) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 8),
        child: Row(
          children: [
            Icon(
              Icons.filter_alt_outlined,
              size: 18,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '当前为校验结果视图：只显示校验失效的书源',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
            TextButton(
              onPressed: () {
                _searchController.clear();
                notifier.setSearchKey('');
                setState(() {
                  _showSearchBar = false;
                  _isInvalidFilter = false;
                });
              },
              child: const Text('退出筛选'),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建 AppBar（支持多选模式和搜索模式）
  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    BookSourceManageState state,
    BookSourceManageNotifier notifier,
    WidgetRef ref,
  ) {
    // AppBar 里的 TextField 不会继承强调色，需要显式取前景色，
    // 否则搜索关键词用的是 onSurface，在主题色背景上对比度不对。
    final theme = Theme.of(context);
    final appBarForeground =
        theme.appBarTheme.foregroundColor ?? theme.colorScheme.onSurface;

    if (state.isMultiSelectMode) {
      // 多选模式 AppBar
      return AppBar(
        // 显示已选数量（对齐原项目 BookSourceActivity.upCountView：
        // `selectActionBar.upCountView(adapter.selection.size, adapter.itemCount)`）。
        //
        // 注意：此前一度认为原项目不显示数量（只查了 upSelectCount，
        // 而书源页重写的是 upCountView），结论是错的，已纠正。
        //
        // 只统计**当前可见列表**里的选中项：校验后自动筛选「失效」会
        // 过滤掉部分已选源，用 selectedSources.length 会出现
        //「标题 3 项、列表里只看到 2 个勾选」。按可见项统计永远一致。
        title: Text(
          AppI18n.tFormat('selected_count_items', [
            state.sources
                .where((s) => state.selectedSources.contains(s))
                .length,
          ]),
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () {
            notifier.exitMultiSelectMode();
          },
        ),
        actions: [
          // 全选/取消全选（对应原项目 selectAll）
          IconButton(
            icon: Icon(
              state.selectedSources.length == state.sources.length
                  ? Icons.deselect
                  : Icons.select_all,
            ),
            onPressed: () {
              notifier.selectAllSources();
            },
          ),
          // 批量操作菜单（对应原项目 book_source_sel.xml）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              unawaited(_handleBatchAction(context, value, notifier, state));
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'enable',
                child: Text('enable'.getString(context)),
              ),
              PopupMenuItem(
                value: 'disable',
                child: Text('disable_label'.getString(context)),
              ),
              PopupMenuItem(
                value: 'top',
                child: Text('to_top'.getString(context)),
              ),
              PopupMenuItem(
                value: 'bottom',
                child: Text('to_bottom'.getString(context)),
              ),
              PopupMenuItem(
                value: 'enableExplore',
                child: Text('enable_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'disableExplore',
                child: Text('disable_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'group',
                child: Text('add_to_group_action'.getString(context)),
              ),
              PopupMenuItem(
                value: 'removeGroup',
                child: Text('remove_from_group'.getString(context)),
              ),
              PopupMenuItem(
                value: 'checkSource',
                child: Text('check_selected'.getString(context)),
              ),
              PopupMenuItem(
                value: 'exportSelection',
                child: Text('export_selected'.getString(context)),
              ),
              PopupMenuItem(
                value: 'shareSelection',
                child: Text('share_selected'.getString(context)),
              ),
              PopupMenuItem(
                value: 'exportPassphraseSelection',
                child: Text('export_passphrase'.getString(context)),
              ),
              PopupMenuItem(
                value: 'checkInterval',
                child: Text('range_select'.getString(context)),
              ),
              PopupMenuItem(
                value: 'revert',
                child: Text('revert_selection'.getString(context)),
              ),
              PopupMenuItem(
                value: 'delete',
                child: Text('action_del'.getString(context)),
              ),
            ],
          ),
        ],
      );
    } else if (_showSearchBar) {
      // 搜索模式 AppBar（对应原项目 SearchView）
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            _searchController.clear();
            notifier.setSearchKey('');
            setState(() {
              _showSearchBar = false;
              // 退出时要解锁，否则下次手动搜索仍是只读
              _isInvalidFilter = false;
            });
          },
        ),
        title: TextField(
          controller: _searchController,
          // 筛选结果视图**不自动聚焦**（避免一进来就冒光标、弹键盘），
          // 但仍可编辑：用户要能把它改成别的筛选词，
          // 否则筛选视图就被锁死在「失效」这一条上了。
          autofocus: !_isInvalidFilter,
          // TextField 不会继承 AppBar 的 foregroundColor，默认用 onSurface；
          // 在主题 AppBar 背景上对比度不对（关键词看起来偏灰/发黑）。
          // 显式取 AppBar 前景色，提示文本用其半透明版本。
          style: TextStyle(color: appBarForeground),
          cursorColor: appBarForeground,
          decoration: InputDecoration(
            hintText: 'search_book_source_hint'.getString(context),
            hintStyle: TextStyle(
              color: appBarForeground.withValues(alpha: 0.7),
            ),
            border: InputBorder.none,
            // 清除按钮放在**输入框内部**右侧（对齐原项目 SearchView 的
            // `close_btn`）：之前放在 AppBar 的 actions 里，尺寸和位置都
            // 像「关闭页面」，容易误点。
            // 有内容才显示，且只清关键词、保持搜索态便于继续输入。
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchController,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  color: appBarForeground.withValues(alpha: 0.8),
                  tooltip: 'cancel'.getString(context),
                  onPressed: () {
                    _searchController.clear();
                    notifier.setSearchKey('');
                    // 用户手动清空 → 已脱离「校验结果视图」语义
                    if (_isInvalidFilter) {
                      setState(() {
                        _isInvalidFilter = false;
                      });
                    }
                  },
                );
              },
            ),
          ),
          // 实时搜索（对应原项目 onQueryTextChange）
          onChanged: (value) {
            // 用户改了关键词 → 已经脱离「校验结果视图」，
            // 提示条与清除按钮要跟着恢复正常搜索语义
            if (_isInvalidFilter) {
              setState(() {
                _isInvalidFilter = false;
              });
            }
            notifier.setSearchKey(value);
          },
          onSubmitted: (value) {
            // 对应原项目 onQueryTextSubmit 返回 false（不做额外操作）
          },
        ),
        // 不给右侧清除按钮：左侧返回已能退出搜索/筛选，
        // 而「只清关键词」在筛选中没有实际意义（列表会变成全量，
        // 但 AppBar 仍是搜索态，反而更混乱）。原项目的 SearchView
        // 也是靠返回收起、靠输入框本身清空。
        actions: const [],
      );
    } else {
      // 正常模式 AppBar
      return AppBar(
        title: Text('book_source_manage'.getString(context)),
        actions: [
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              setState(() {
                _showSearchBar = true;
              });
            },
          ),
          // 排序按钮（对应原项目 ic_sort showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.sort),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'sort'.getString(context),
            onSelected: (value) {
              _handleSortAction(value, ref);
            },
            itemBuilder: (context) => [
              // 降序开关（对应原项目 menu_sort_desc checkable）
              AccentCheckedPopupMenuItem<String>(
                value: 'sort_desc',
                checked: !state.sortAscending,
                label: 'descending_order'.getString(context),
              ),
              const PopupMenuDivider(),
              // 排序方式（对应原项目 menu_group_sort checkableBehavior="single"）
              ...BookSourceSort.values.map((sortType) {
                String label;
                switch (sortType) {
                  case BookSourceSort.defaultSort:
                    label = 'bookshelf_px_3'.getString(context);
                  case BookSourceSort.weight:
                    label = 'weight_sort'.getString(context);
                  case BookSourceSort.name:
                    label = 'sort_by_name'.getString(context);
                  case BookSourceSort.url:
                    label = 'url_sort'.getString(context);
                  case BookSourceSort.update:
                    label = 'sort_by_lastUpdateTime'.getString(context);
                  case BookSourceSort.respond:
                    label = 'sort_by_respondTime'.getString(context);
                  case BookSourceSort.enable:
                    label = 'enabled_status_sort'.getString(context);
                }
                return AccentCheckedPopupMenuItem<String>(
                  value: 'sort_${sortType.name}',
                  checked: state.sortType == sortType,
                  label: label,
                );
              }),
            ],
          ),
          // 分组按钮（对应原项目 ic_groups showAsAction="always"）
          PopupMenuButton<String>(
            icon: const Icon(Icons.group),
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'group'.getString(context),
            onSelected: (value) {
              _handleGroupAction(context, value, ref);
            },
            itemBuilder: (context) => [
              // 分组管理（对应原项目 menu_group_manage）
              PopupMenuItem(
                value: 'group_manage',
                child: Text('group_manage'.getString(context)),
              ),
              const PopupMenuDivider(),
              // 固定分组过滤（对应原项目菜单中的分组子菜单）
              PopupMenuItem(
                value: 'filter_enabled',
                child: Text('enabled'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_disabled',
                child: Text('disabled'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_need_login',
                child: Text('need_login'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_no_group',
                child: Text('no_group_label'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_enabled_explore',
                child: Text('enabled_explore'.getString(context)),
              ),
              PopupMenuItem(
                value: 'filter_disabled_explore',
                child: Text('disabled_explore'.getString(context)),
              ),
              // 动态分组列表（对应原项目 source_group）
              if (state.groups.isNotEmpty) const PopupMenuDivider(),
              ...state.groups.map(
                (group) => PopupMenuItem(
                  value: 'filter_group:$group',
                  child: Text(group),
                ),
              ),
            ],
          ),
          // 更多操作菜单（对应原项目 book_source.xml showAsAction="never"）
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            onSelected: (value) {
              unawaited(_handleMenuAction(context, value, ref));
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'add_source',
                child: Text('add_book_source'.getString(context)),
              ),
              // 新建 JS 书源（对应上游 menu_add_js_source）
              PopupMenuItem(
                value: 'add_js_source',
                child: Text('js_source_new'.getString(context)),
              ),
              PopupMenuItem(
                value: 'importLocal',
                child: Text('import_local'.getString(context)),
              ),
              PopupMenuItem(
                value: 'import',
                child: Text('import_on_line'.getString(context)),
              ),
              PopupMenuItem(
                value: 'importQr',
                child: Text('import_by_qr_code'.getString(context)),
              ),
              // 按域名分组（对应原项目 menu_group_sources_by_domain checkable）
              AccentCheckedPopupMenuItem(
                value: 'group_by_domain',
                checked: state.showSourceHost,
                label: 'group_by_domain'.getString(context),
              ),
              // 显示检验状态（对应上游 menu_show_source_check_status，默认关闭）
              AccentCheckedPopupMenuItem(
                value: 'show_check_status',
                checked: AppConfig.instance.showSourceCheckStatus,
                label: 'show_source_check_status'.getString(context),
              ),
              // 显示书架使用数量（对应上游 menu_show_source_bookshelf_count，默认关闭）
              AccentCheckedPopupMenuItem(
                value: 'show_bookshelf_count',
                checked: AppConfig.instance.showSourceBookshelfCount,
                label: 'show_source_bookshelf_count'.getString(context),
              ),
              // 禁止网页跳转（对应上游 menu_block_source_navigation，默认关闭）
              AccentCheckedPopupMenuItem(
                value: 'block_source_navigation',
                checked: AppConfig.instance.blockSourceNavigation,
                label: 'block_source_navigation'.getString(context),
              ),
              // 详细校验信息（本端增强，默认关闭，对齐原项目的「无堆栈」）
              // 打开后校验详情里会显示完整异常调用链
              AccentCheckedPopupMenuItem(
                value: 'check_detail_full',
                checked: AppConfig.instance.checkDetailFullMessage,
                label: '详细校验信息',
              ),
              PopupMenuItem(
                value: 'help',
                child: Text('help'.getString(context)),
              ),
            ],
          ),
        ],
      );
    }
  }

  /// 打开书源编辑器：JS 单文件书源走 JS 编辑页，其余走普通编辑页
  ///
  /// 对应上游点击书源按 mainJs 分流到 JsSourceEditActivity / BookSourceEditActivity。
  Future<void> _openSourceEditor(
    BuildContext context,
    String bookSourceUrl,
  ) async {
    final full = await appDb.bookSourceDao.getBookSource(bookSourceUrl);
    if (!context.mounted) return;
    final isJs = full?.isJsSource ?? false;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => isJs
            ? JsSourceEditPage(sourceUrl: bookSourceUrl)
            : BookSourceEditActivity(bookSourceUrl: bookSourceUrl),
      ),
    );
  }

  /// 构建主体内容
  Widget _buildBody(
    BuildContext context,
    BookSourceManageState state,
    BookSourceManageNotifier notifier,
  ) {
    if (state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 空状态：搜索无结果时保持空白（由搜索框上下文表达），
    // 真正一条书源都没有时才给出提示，否则新用户首次进入会看到完全空白的页面。
    if (state.sources.isEmpty) {
      if (state.searchKey.isNotEmpty) {
        // 搜索/筛选无结果：给明确空态 + 退出入口。
        // 之前返回 SizedBox.shrink() 是彻底空白，看着像页面加载失败，
        // 尤其在「校验完成后自动筛选失效源、但一个失效源都没有」时。
        final theme = Theme.of(context);
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off,
                size: 64,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                '没有匹配的书源',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: () {
                  _searchController.clear();
                  notifier.setSearchKey('');
                  setState(() {
                    _showSearchBar = false;
                    _isInvalidFilter = false;
                  });
                },
                child: const Text('退出筛选'),
              ),
            ],
          ),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.source_outlined,
                size: 64,
                color: Theme.of(context).colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                'no_book_source_msg'.getString(context),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // 使用 DragSelectReorderableListView（方案 A）实现拖拽多选 + 拖拽排序协作
    // 对应原项目 RecyclerView + DragSelectTouchHelper + ItemTouchHelper 三组件协作
    // - DragSelectMode.toggleAndReverse 对齐原项目 Mode.ToggleAndReverse（DragSelectConfig 默认值）
    // - slideSelect=true 对齐原项目 activeSlideSelect()：页面打开即处于 SLIDE 选择模式
    // - reorderEnabled 对齐原项目 itemTouchCallback.isCanDrag：
    //   仅在 sort == Default 且 !groupSourcesByDomain 时为 true
    //
    // 区域分离设计（useExternalDragHandle=true）：
    // - 长按 dragHandle 区域（文字前方矩形，高度撑满 item）→ 触发拖拽排序
    // - 长按其余区域（书名 + 右侧控件）→ 进入多选模式
    // 对齐原项目 ItemTouchHelper + DragSelectTouchHelper 协作
    final isManualSort = state.isDragEnabled && !state.showSourceHost;
    return DragSelectReorderableListView(
      itemCount: state.sources.length,
      reorderEnabled: isManualSort,
      useExternalDragHandle: true,
      // 对齐 project_memory: slideAreaLeft=16，缩小滑动选择区域
      // 默认 0 会导致整个左半屏都成为 slideArea，过大范围容易误触发卡死路径
      config: const DragSelectConfig(slideAreaLeft: 16),
      callback: _BookSourceDragSelectCallback(
        sources: state.sources,
        onSelectChange: (index, selected) {
          if (index < 0 || index >= state.sources.length) return;
          final source = state.sources[index];
          // 使用"设置语义"而非"切换语义"：DragSelectReorderableListView 的
          // _notifySelectRangeChange 增量算法依赖"设置为指定状态"的契约，
          // toggle 语义会导致已选项被错误取消，触发更多 onSelectChange 调用，
          // 加剧 setState 风暴。对齐 txt_toc_rule_activity.dart 的 selectRule 实现。
          if (selected && !state.isMultiSelectMode) {
            notifier.enterMultiSelectMode(source);
          } else {
            notifier.setSourceSelection(source, selected);
          }
        },
      ),
      selectedIndices: _getSelectedIndices(state),
      onReorder: (oldIndex, newIndex) {
        if (isManualSort) {
          _handleReorder(oldIndex, newIndex, notifier, state);
        }
      },
      keyBuilder: (index) => ValueKey(state.sources[index].bookSourceUrl),
      itemBuilder: (context, index) {
        final source = state.sources[index];

        bool isHeader = false;
        if (state.showSourceHost) {
          if (index == 0) {
            isHeader = true;
          } else {
            final lastHost = _getSourceHost(
              state.sources[index - 1].bookSourceUrl,
            );
            final curHost = _getSourceHost(source.bookSourceUrl);
            isHeader = lastHost != curHost;
          }
        }

        // 使用 RepaintBoundary 隔离每个 item 的绘制层
        // 拖拽时仅重绘被拖拽项，避免整个列表重绘导致卡顿
        return RepaintBoundary(
          child: BookSourceItem(
            key: ValueKey(source.bookSourceUrl),
            source: source,
            isSelected: state.selectedSources.contains(source),
            showSourceHost: state.showSourceHost,
            isHeader: isHeader,
            isDragEnabled: isManualSort,
            // 多选模式下显示 CheckBox（替代 dragHandle），对齐原项目
            // "长按进入多选模式再显示多选框"的设计
            isMultiSelectMode: state.isMultiSelectMode,
            // 传入 item 在 SliverReorderableList 中的索引，
            // 供 dragHandle 区域的 ReorderableDelayedDragStartListener 使用
            index: index,
            // 书架使用数量与检验状态（对应上游 bookshelfCounts / showSourceCheckStatus）
            bookshelfCount: state.bookshelfCounts[source.bookSourceUrl] ?? 0,
            checkStatus: state.checkStatuses[source.bookSourceUrl],
            // 只有本批校验里还没跑完的书源才显示进度条
            isPendingCheck: checkSourceService.pendingUrls.contains(
              source.bookSourceUrl,
            ),
            // 点状态小字看完整错误：列表里只能显示一行，真实原因常被截断
            onStatusTap: () async {
              // 优先用内存里的实时消息；重启后内存为空，
              // 回落到持久化的 detail（否则只剩「失败」两个字）
              var error = Debug.debugMessageMap[source.bookSourceUrl] ?? '';
              if (error.isEmpty) {
                error =
                    await CheckSourceService.getCheckDetail(
                      source.bookSourceUrl,
                    ) ??
                    '';
              }
              // 上次校验时间（对应上游 checkedAt）
              final checkedAt = await CheckSourceService.getCheckStatusAt(
                source.bookSourceUrl,
              );
              if (!context.mounted) return;
              _showSingleCheckDetail(context, {
                'name': source.bookSourceName,
                'url': source.bookSourceUrl,
                'status': state.checkStatuses[source.bookSourceUrl] ?? '',
                'error': error,
                'checkedAt': checkedAt == null
                    ? ''
                    : _formatCheckTime(checkedAt),
                // 重启后从书源分组反推命中的失效项
                'groups': _invalidGroupsOf(source.bookSourceGroup),
              });
            },
            onEnabledChanged: (value) {
              unawaited(notifier.enableSources(value, [source]));
            },
            onSelectionChanged: (selected) {
              // 点击 CheckBox 切换选中状态（对齐原项目 cbBookSource 点击）
              if (selected && !state.isMultiSelectMode) {
                notifier.enterMultiSelectMode(source);
              } else {
                notifier.setSourceSelection(source, selected);
              }
            },
            onTap: () {
              if (state.isMultiSelectMode) {
                // 多选模式下，点击切换选择状态
                notifier.toggleSourceSelection(source);
              } else {
                // 正常模式下，跳转到书源编辑页面
                // JS 单文件书源进入 JS 编辑页（对应上游点击分流）
                unawaited(_openSourceEditor(context, source.bookSourceUrl));
              }
            },
            onLongPress: () {
              // 长按其余区域（非 dragHandle）进入多选模式
              // useExternalDragHandle=true 时，dragHandle 区域的
              // ReorderableDelayedDragStartListener 独立处理拖拽，
              // InkWell 只包裹其余区域，两者手势不冲突
              if (!state.isMultiSelectMode) {
                notifier.enterMultiSelectMode(source);
              }
            },
            onEdit: () {
              unawaited(_openSourceEditor(context, source.bookSourceUrl));
            },
            onMoreActions: () {
              _showSourceActions(context, source, notifier, state);
            },
          ),
        );
      },
    );
  }

  /// 获取已选中项的索引集合（将 `Set<BookSourcePart>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices(BookSourceManageState state) {
    final indices = <int>{};
    for (var i = 0; i < state.sources.length; i++) {
      if (state.selectedSources.contains(state.sources[i])) {
        indices.add(i);
      }
    }
    return indices;
  }

  /// 处理拖拽排序（对应原项目 BookSourceAdapter.swap + onClearView）
  void _handleReorder(
    int oldIndex,
    int newIndex,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) {
    // Flutter SliverReorderableList 约定：当 oldIndex < newIndex 时，newIndex 需减 1
    // 因为 removeAt(oldIndex) 后，后续索引会前移
    final adjustedNewIndex = oldIndex < newIndex ? newIndex - 1 : newIndex;

    // 创建新的排序列表
    final newSources = List<BookSourcePart>.from(state.sources);
    final item = newSources.removeAt(oldIndex);
    newSources.insert(adjustedNewIndex, item);

    // 更新 customOrder（对应原项目 onClearView）
    unawaited(notifier.upOrder(newSources));
  }

  /// 获取书源主机名
  String _getSourceHost(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return url;
    }
  }

  /// 处理排序菜单操作（对应原项目 action_sort 子菜单）
  void _handleSortAction(String action, WidgetRef ref) {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    if (action == 'sort_desc') {
      // 切换降序（对应原项目 menu_sort_desc）
      notifier.toggleSortAscending();
    } else if (action.startsWith('sort_')) {
      final sortName = action.substring(5);
      final sortType = BookSourceSort.values.firstWhere(
        (e) => e.name == sortName,
        orElse: () => BookSourceSort.defaultSort,
      );
      notifier.setSortType(sortType);
    }
  }

  /// 处理分组菜单操作（对应原项目 menu_group 子菜单）
  void _handleGroupAction(BuildContext context, String action, WidgetRef ref) {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    switch (action) {
      case 'group_manage':
        // 分组管理（对应原项目 menu_group_manage）
        unawaited(_showGroupManageDialog(context, ref));
        break;
      case 'filter_enabled':
        _searchController.text = BookSourceSearchKey.enabled;
        notifier.setSearchKey(BookSourceSearchKey.enabled);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_disabled':
        _searchController.text = BookSourceSearchKey.disabled;
        notifier.setSearchKey(BookSourceSearchKey.disabled);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_need_login':
        _searchController.text = BookSourceSearchKey.needLogin;
        notifier.setSearchKey(BookSourceSearchKey.needLogin);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_no_group':
        _searchController.text = BookSourceSearchKey.noGroup;
        notifier.setSearchKey(BookSourceSearchKey.noGroup);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_enabled_explore':
        _searchController.text = BookSourceSearchKey.enabledExplore;
        notifier.setSearchKey(BookSourceSearchKey.enabledExplore);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_disabled_explore':
        _searchController.text = BookSourceSearchKey.disabledExplore;
        notifier.setSearchKey(BookSourceSearchKey.disabledExplore);
        setState(() {
          _showSearchBar = true;
        });
        break;
      default:
        // 动态分组过滤（对应原项目 groupId == R.id.source_group）
        if (action.startsWith('filter_group:')) {
          final groupName = action.substring('filter_group:'.length);
          final searchKey = '${BookSourceSearchKey.groupPrefix}$groupName';
          _searchController.text = searchKey;
          notifier.setSearchKey(searchKey);
          setState(() {
            _showSearchBar = true;
          });
        }
        break;
    }
  }

  /// 处理菜单操作（对应原项目 book_source.xml showAsAction="never"）
  Future<void> _handleMenuAction(
    BuildContext context,
    String action,
    WidgetRef ref,
  ) async {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    switch (action) {
      case 'add_source':
        // 添加书源（对应原项目 menu_add_book_source）
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => const BookSourceEditActivity(),
          ),
        );
        break;
      case 'add_js_source':
        // 新建 JS 单文件书源（对应上游 menu_add_js_source）
        Navigator.push(
          context,
          MaterialPageRoute(builder: (context) => const JsSourceEditPage()),
        );
        break;
      case 'import':
        // 显示导入对话框（从剪贴板或 URL）
        unawaited(_showImportDialog(context));
        break;
      case 'importLocal':
        // 本地文件导入（对应原项目 importDoc Line 111-115）
        await _importFromLocalFile(context);
        break;
      case 'importQr':
        // 二维码导入（对应原项目 qrResult.launch Line 107-110）
        await _importFromQrCode(context);
        break;
      case 'group_by_domain':
        // 切换按域名分组（对应原项目 menu_group_sources_by_domain Line 257-262）
        notifier.setShowSourceHost(
          !ref.read(bookSourceManageProvider).showSourceHost,
        );
        break;
      case 'show_check_status':
        // 切换显示检验状态（对应上游 menu_show_source_check_status）
        AppConfig.instance.showSourceCheckStatus =
            !AppConfig.instance.showSourceCheckStatus;
        unawaited(notifier.loadCheckStatuses());
        break;
      case 'show_bookshelf_count':
        // 切换显示书架使用数量（对应上游 menu_show_source_bookshelf_count）
        AppConfig.instance.showSourceBookshelfCount =
            !AppConfig.instance.showSourceBookshelfCount;
        unawaited(notifier.loadBookshelfCounts());
        break;
      case 'block_source_navigation':
        // 切换禁止网页跳转（对应上游 menu_block_source_navigation）
        AppConfig.instance.blockSourceNavigation =
            !AppConfig.instance.blockSourceNavigation;
        setState(() {});
        break;
      case 'check_detail_full':
        // 切换「详细校验信息」：详情里是否显示完整异常堆栈
        AppConfig.instance.checkDetailFullMessage =
            !AppConfig.instance.checkDetailFullMessage;
        setState(() {});
        break;
      case 'help':
        // 帮助（对应原项目 menu_help → showHelp("SourceMBookHelp")）
        unawaited(_showHelp());
        break;
    }
  }

  /// 本地文件导入（对应原项目 importDoc Line 111-115）
  ///
  /// `.js` 文件为单文件 JS 书源（对应上游 js 文件进入导入流程），
  /// 读取后直接走 JsSourceUpsert 保存；其余走声明式导入对话框。
  Future<void> _importFromLocalFile(BuildContext context) async {
    try {
      // 使用 file_selector 选择文件（对应原项目 HandleFileContract）
      final typeGroup = XTypeGroup(
        label: 'book_source_file'.getString(context),
        extensions: ['txt', 'json', 'js'],
      );
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file == null) return;

      if (!context.mounted) return;

      // JS 单文件书源：直接保存（对应上游 js 导入流程）
      if (file.path.toLowerCase().endsWith('.js')) {
        await _importJsSourceFile(file.path);
        return;
      }

      // 显示导入对话框（对应原项目 showDialogFragment(ImportBookSourceDialog(uri.toString()))）
      unawaited(
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => ImportBookSourceDialog(source: file.path),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('select_file_failed_arg', [e]))),
      );
    }
  }

  /// 导入本地 JS 单文件书源文件（对应上游 js 文件导入）
  Future<void> _importJsSourceFile(String path) async {
    try {
      final text = await File(path).readAsString();
      final source = await JsSourceUpsert.save(text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.t('import_success'))),
      );
      // 导入后进入 JS 编辑页（对应上游导入后直接编辑）
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => JsSourceEditPage(sourceUrl: source.bookSourceUrl),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  /// 二维码导入（对应原项目 qrResult.launch Line 107-110）
  Future<void> _importFromQrCode(BuildContext context) async {
    try {
      final result = await QrCodeResult.launch(context);
      if (result == null || result.isEmpty) return;

      if (!context.mounted) return;

      // 显示导入对话框（对应原项目 showDialogFragment(ImportBookSourceDialog(it))）
      unawaited(
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => ImportBookSourceDialog(source: result),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('scan_qr_failed_arg', [e]))),
      );
    }
  }

  /// 显示书源操作菜单（对应原项目 BookSourceAdapter.showMenu Line 164-206）
  /// 显示书源操作菜单（对应原项目 BookSourceAdapter.showMenu Line 164-206）
  void _showSourceActions(
    BuildContext context,
    BookSourcePart source,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) => _showSourceActionsImpl(
    context: context,
    source: source,
    notifier: notifier,
    vmState: state,
  );

  /// 显示导入书源对话框（对应原项目 showImportDialog Line 587-615）
  Future<void> _showImportDialog(BuildContext context) async {
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => ImportUrlDialog(
        title: AppI18n.t('import_book_source'),
        hintText: AppI18n.t('input_book_source_url_json'),
        cacheKey: 'bookSourceRecordKey',
      ),
    );

    if (url != null && url.isNotEmpty && context.mounted) {
      // 显示导入对话框
      unawaited(
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => ImportBookSourceDialog(source: url),
        ),
      );
    }
  }

  /// 显示分组管理对话框（对应原项目 GroupManageDialog Line 32-138）
  Future<void> _showGroupManageDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final notifier = ref.read(bookSourceManageProvider.notifier);

    // 获取所有分组（从数据库查询）
    final groups = await appDb.bookSourceDao.allGroups();

    if (!context.mounted) return;

    // 显示分组管理对话框
    await showDialog(
      context: context,
      builder: (context) => GroupManageDialog(
        groups: groups,
        onAddGroup: (groupName) async {
          await notifier.addGroup(groupName);
        },
        onDeleteGroup: (groupName) async {
          await notifier.delGroup(groupName);
        },
        onRenameGroup: (oldName, newName) async {
          await notifier.upGroup(oldName, newName);
        },
      ),
    );
  }

  /// 导出选中书源到文件（对应原项目 menu_export_selection Line 468-483）
  Future<void> _exportSelectionToFile(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    if (state.selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('export_failed'.getString(context))),
          );
        }
        return;
      }

      // 读取 JSON 内容
      final file = File(filePath);
      final jsonContent = await file.readAsString();

      // 使用 file_selector 保存文件（对应原项目 exportDir.launch）
      final saveLocation = await getSaveLocation(
        suggestedName: 'bookSource.json',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (saveLocation == null) return; // 用户取消

      // 写入文件
      final saveFile = File.fromUri(Uri.file(saveLocation.path));
      await saveFile.writeAsString(jsonContent);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('exported_count_sources', [
              state.selectedSources.length,
            ]),
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('export_failed_arg', [e]))),
      );
    }
  }

  /// 分享选中书源（对应原项目 menu_share_source Line 484-491）
  Future<void> _shareSelection(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    if (state.selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) return;

      // 使用 share_plus 分享文件（对应原项目 share(it)）
      final result = SharePlus.instance.share(
        ShareParams(
          files: [XFile(filePath)],
          text: 'book_source_share'.getString(context),
        ),
      );

      // share_plus 返回 ShareResult
      await result;
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('share_failed_arg', [e]))),
      );
    }
  }

  /// 导出选中书源为分享口令并复制到剪贴板（B#6 分享口令体系）
  ///
  /// 对每个选中的书源，使用 [SourceSharePassphrase.encode] 将其 URL 编码为口令，
  /// 多个口令以换行符分隔后复制到剪贴板。
  ///
  /// 有效期由用户选择（对应上游 sourceSharePassphraseButton 的有效期选择），
  /// 0 表示永久有效；文案走 i18n（曾硬编码中文）。
  Future<void> _exportPassphraseSelection(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    // 有效期选择（对应上游有效期选择对话框）
    final expiryDays = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('share_passphrase'.getString(dialogContext)),
        children: [
          for (final days in const [1, 7, 30, 365, 0])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, days),
              child: Text(
                days == 0
                    ? 'share_passphrase_forever'.getString(dialogContext)
                    : AppI18n.tFormat('share_passphrase_days_arg', [days]),
              ),
            ),
        ],
      ),
    );
    if (expiryDays == null || !context.mounted) return;

    final passphrases = <String>[];
    var hasUnsafe = false;

    for (final source in selectedSources) {
      final url = source.bookSourceUrl;
      if (url.isEmpty) continue;
      try {
        final passphrase = SourceSharePassphrase.encode(
          url,
          SharePassphraseType.bookSource,
          expiryDays,
        );
        passphrases.add(passphrase);
      } catch (_) {
        hasUnsafe = true;
      }
    }

    if (passphrases.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('share_passphrase_unsafe'.getString(context))),
      );
      return;
    }

    await Clipboard.setData(ClipboardData(text: passphrases.join('\n')));

    if (!context.mounted) return;
    final message = hasUnsafe
        ? AppI18n.t('share_passphrase_partial_copied')
        : AppI18n.t('share_passphrase_copied');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  /// 显示校验书源对话框（对应原项目 checkSource Line 499-528）
  Future<void> _showCheckSourceDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentState = ref.read(bookSourceManageProvider);

    // 1. 获取选中的书源
    final selectedSources = currentState.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'please_select_book_source_to_check'.getString(context),
          ),
        ),
      );
      return;
    }

    // 2. 显示输入对话框获取校验关键词（对应原项目 Line 500-523）
    final controller = TextEditingController(text: CheckSource.keyword);

    try {
      final keyword = await _showCheckKeywordDialogImpl(
        context: context,
        controller: controller,
        state: this,
      );
      if (keyword == null || !context.mounted) return;

      // 3. 绑定进度 / 完成回调（亮屏由 CheckSourceService 自行管理）
      _bindCheckCallbacks();

      // 5. 启动校验服务（对应原项目 Line 514）
      checkSourceService.start(selectedSources);

      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppI18n.tFormat('check_start_count_sources', [
              selectedSources.length,
            ]),
          ),
          action: SnackBarAction(
            label: 'stop'.getString(context),
            onPressed: () => checkSourceService.stop(),
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 校验结果明细对话框
  ///
  /// 原项目完成后只给一条 toast，看不出「哪个源失败、失败原因是什么」。
  /// 这里按书源列出状态与错误，完整的错误文本可长按复制。
  void _showCheckResultDialog(
    BuildContext context, {
    String? missingReport,
  }) {
    final results = checkSourceService.results;
    final theme = Theme.of(context);
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('check_complete'.getString(context)),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '共 ${results.length} 个 · '
                  '${AppI18n.t('source_check_passed')} '
                  '${checkSourceService.passedCount} · '
                  '${AppI18n.t('source_check_failed')} '
                  '${checkSourceService.failedCount}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: results.length,
                    itemBuilder: (_, i) {
                      final r = results[i];
                      final passed = r['status'] == 'passed';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          passed
                              ? Icons.check_circle_outline
                              : Icons.error_outline,
                          size: 20,
                          color: passed
                              ? Colors.green
                              : theme.colorScheme.error,
                        ),
                        title: Text(
                          r['name'] ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // 优先显示「哪些检查项失效」——比一条长异常直观；
                        // 完整异常在详情里看
                        subtitle: () {
                          final groups = (r['groups'] ?? '').replaceAll(
                            '\n',
                            '、',
                          );
                          final text = groups.isNotEmpty
                              ? groups
                              : (r['error'] ?? '');
                          if (text.isEmpty) return null;
                          return Text(
                            text,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          );
                        }(),
                        trailing: const Icon(Icons.chevron_right, size: 18),
                        // 错误文本在列表里只能截断，点开看完整内容
                        onTap: () => _showSingleCheckDetail(context, r),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          actions: [
            if (missingReport != null)
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showMissingPackagesDialog(context, missingReport);
                },
                child: const Text('查看兼容缺口'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('close'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 从书源分组里挑出「失效类」标签（重启后详情弹窗靠它还原失效项）
  ///
  /// 与 `BookSource.getInvalidGroupNames()` 同一判据：含「失效」或等于「校验超时」。
  String _invalidGroupsOf(String? group) {
    if (group == null || group.isEmpty) return '';
    return group
        .split(RegExp(r'[,;，；]'))
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && (e.contains('失效') || e == '校验超时'))
        .join('\n');
  }

  /// 安全地清空当前页面上的 SnackBar
  ///
  /// 校验完成时页面可能已经销毁（用户离开了书源管理页），此时
  /// `ScaffoldMessenger.maybeOf(context)` 会抛异常。用 try/catch 吞掉，
  /// 宁可不清也不能让收尾流程崩掉。
  void _clearCheckSnackBars() {
    try {
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
    } catch (_) {
      // context 已失效，忽略
    }
  }

  /// 单个书源的校验详情
  ///
  /// 列表里的错误只能显示两行，完整异常（含堆栈、上游返回片段）往往很长，
  /// 这里给全文，且可选中复制——排查书源问题时最需要的就是这段原文。
  /// 格式化校验时间（毫秒时间戳 → `yyyy-MM-dd HH:mm`）
  String _formatCheckTime(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    String p(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${p(dt.month)}-${p(dt.day)} '
        '${p(dt.hour)}:${p(dt.minute)}';
  }

  void _showSingleCheckDetail(
    BuildContext context,
    Map<String, String> result,
  ) {
    final theme = Theme.of(context);
    final passed = result['status'] == 'passed';
    final error = result['error'] ?? '';
    // 该源本批收集到的兼容缺口（可能为空）
    final missing =
        CheckSourceService.missingPackagesBySource[result['url'] ?? ''];

    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Row(
            children: [
              Icon(
                passed ? Icons.check_circle_outline : Icons.error_outline,
                size: 20,
                color: passed ? Colors.green : theme.colorScheme.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result['name'] ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _detailRow(context, '状态', result['status'] ?? ''),
                  // 上次校验时间（对应上游 BookSourceCheckState.checkedAt）；
                  // 老数据没有时间戳时不显示该行
                  if ((result['checkedAt'] ?? '').isNotEmpty)
                    _detailRow(context, '上次校验', result['checkedAt']!),
                  _detailRow(context, '地址', result['url'] ?? ''),
                  // 一次校验可能同时命中多项（搜索失效 + 发现失效 …），
                  // 逐行列出，避免被当成「只有一个错误」
                  if ((result['groups'] ?? '').isNotEmpty)
                    _detailRow(context, '失效项', result['groups']!),

                  // 完整调试日志：本次运行的每一步（请求/响应/解析结果）。
                  // debugMessageMap 只留最后一行，完整过程此前在界面上无处可看。
                  if (Debug.checkLogOf(result['url'] ?? '').isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '完整日志',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      // 日志可能很长，限制高度并允许滚动
                      constraints: const BoxConstraints(maxHeight: 240),
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: theme.colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: SingleChildScrollView(
                        child: SelectableText(
                          Debug.checkLogOf(result['url'] ?? ''),
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 11,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (error.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      // 通过时这条常常就是「校验成功」，标成「错误详情」
                      // 并着红色会自相矛盾
                      passed ? '校验消息' : '错误详情',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: passed
                              ? Colors.green.withValues(alpha: 0.5)
                              : theme.colorScheme.outlineVariant,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: SelectableText(
                        // 默认只显示消息（对齐原项目 NoStackTraceException：
                        // 界面只有一句分组名拼接，不带 #0/#1 调用链）。
                        // 打开「详细校验信息」后才保留完整堆栈。
                        AppConfig.instance.checkDetailFullMessage
                            ? error
                            : error.split('\n').first,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          height: 1.5,
                          color: passed
                              ? (theme.brightness == Brightness.dark
                                    ? Colors.green.shade300
                                    : Colors.green.shade800)
                              : null,
                        ),
                      ),
                    ),
                  ],
                  if (missing != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      '兼容缺口',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      missing,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('close'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 详情弹窗里的「标签 + 值」行
  Widget _detailRow(BuildContext context, String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  /// 展示本批检查收集到的 Packages 兼容缺口
  ///
  /// 书源常把 `Packages.xxx` 调用包在 try/catch 里，缺实现只表现为
  /// 「列表为空」或某个字段取不到；这里把检查期间收集到的真实缺口按
  /// 调用次数列出来，便于判断该优先补哪些 Java 类。
  void _showMissingPackagesDialog(BuildContext context, String report) {
    unawaited(
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Packages 兼容缺口'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '以下 Java 类/方法被书源调用但本端尚未实现，按调用次数排序：',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Theme.of(ctx).colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: SingleChildScrollView(
                      child: SelectableText(
                        report,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('close'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示校验配置对话框（对应原项目 CheckSourceConfig Line 525-527）
  void _showCheckSourceConfigDialog() {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => const CheckSourceConfigDialog(),
      ),
    );
  }

  /// 自动筛选失效源（对应原项目 observeLiveBus CHECK_SOURCE_DONE Line 637-643）
  /// 自动筛选失效源（对应原项目 `searchView.setQuery("失效", true)`）
  ///
  /// 返回是否真的进入了筛选状态：调用方据此把「已筛选」并入完成提示。
  /// 不再单独弹 SnackBar —— 它与完成提示是竞争关系，会被排队挡住
  /// （用户只看到「校验完成」，不知道页面为什么变成了筛选结果）。
  bool _autoFilterInvalidSources(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(bookSourceManageProvider.notifier);
    final state = ref.read(bookSourceManageProvider);

    // 对应原项目：仅在搜索框为空时才自动筛选失效源
    // if (group.contains("失效") && searchView.query.isEmpty())
    if (_searchController.text.isNotEmpty) return false;

    // 检查分组中是否有"失效"关键字
    for (final group in state.groups) {
      if (group.contains('invalid_label'.getString(context))) {
        // 对齐原项目：校验完成后**不退出多选**
        //（BookSourceActivity.checkSource 只启动校验，selection 保持不动）。
        //
        // 因此筛选后会出现「已选 3 项、但列表里只看到 2 个勾选」——
        // 被过滤掉的书源仍在选中集合里，这是原项目的既有行为，不再
        // 额外退出多选去「修复」它。

        final searchKey = AppI18n.t('invalid_label');
        _searchController.text = searchKey;
        notifier.setSearchKey(searchKey);
        setState(() {
          _showSearchBar = true;
          // 标记为「结果视图」：关键词只读，避免点出光标
          _isInvalidFilter = true;
        });
        return true;
      }
    }
    return false;
  }

  /// 处理批量操作（对应原项目 selectActionBar 的批量操作）
  Future<void> _handleBatchAction(
    BuildContext context,
    String action,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;

    switch (action) {
      case 'enable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('please_select_book_source'.getString(context)),
            ),
          );
          return;
        }
        // 批量启用
        await notifier.enableSources(true, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('enabled_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'disable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('please_select_book_source'.getString(context)),
            ),
          );
          return;
        }
        // 批量禁用
        await notifier.enableSources(false, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('disabled_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'top':
        if (selectedSources.isEmpty) return;
        // 批量置顶
        await notifier.topSource(selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('topped_count_sources', [selectedSources.length]),
            ),
          ),
        );
        break;
      case 'bottom':
        if (selectedSources.isEmpty) return;
        // 批量置底
        await notifier.bottomSource(selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('bottomed_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'enableExplore':
        if (selectedSources.isEmpty) return;
        // 批量启用发现
        await notifier.enableExploreSources(true, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('enabled_explore_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'disableExplore':
        if (selectedSources.isEmpty) return;
        // 批量禁用发现
        await notifier.enableExploreSources(false, selectedSources);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppI18n.tFormat('disabled_explore_count_sources', [
                selectedSources.length,
              ]),
            ),
          ),
        );
        break;
      case 'group':
        // 添加到分组（对应原项目 menu_add_group Line 467）
        await selectionAddToGroups(context, notifier, state);
        break;
      case 'removeGroup':
        // 从分组移除（对应原项目 menu_remove_group Line 468）
        await selectionRemoveFromGroups(context, notifier, state);
        break;
      case 'checkSource':
        // 校验选中（对应原项目 menu_check_source Line 463）
        await _showCheckSourceDialog(context, ref);
        break;
      case 'exportSelection':
        // 导出选中到文件（对应原项目 menu_export_selection Line 468-483）
        await _exportSelectionToFile(context, notifier, state);
        break;
      case 'shareSelection':
        // 分享选中（对应原项目 menu_share_source Line 484-491）
        await _shareSelection(context, notifier, state);
        break;
      case 'exportPassphraseSelection':
        // 导出选中书源为分享口令（B#6 分享口令体系）
        await _exportPassphraseSelection(context, notifier, state);
        break;
      case 'checkInterval':
        // 区间选择（对应原项目 menu_check_selected_interval Line 493）
        notifier.checkSelectedInterval();
        break;
      case 'revert':
        // 反选（对应原项目 revertSelection Line 425-427）
        notifier.revertSelection();
        break;
      case 'delete':
        if (selectedSources.isEmpty) return;
        await _confirmBatchDeleteImpl(
          context: context,
          notifier: notifier,
          selectedSources: selectedSources,
        );
        break;
    }
  }

  /// 选中项添加到分组（对应原项目 selectionAddToGroups Line 540-557）
  ///
  /// 显示分组名称输入对话框，将选中书源添加到指定分组
  Future<void> selectionAddToGroups(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionAddToGroups）
    try {
      final groupName = await _showAddToGroupDialogImpl(
        context: context,
        controller: controller,
        vmState: state,
      );
      if (groupName == null || groupName.isEmpty || !context.mounted) return;

      // 执行添加到分组操作
      await notifier.addToGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('added_to_group_arg', [groupName])),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 选中项从分组移除（对应原项目 selectionRemoveFromGroups Line 559-577）
  ///
  /// 显示分组名称输入对话框，将选中书源从指定分组移除
  Future<void> selectionRemoveFromGroups(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.selectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('please_select_book_source'.getString(context))),
      );
      return;
    }

    final controller = TextEditingController();

    // 显示分组名称输入对话框（对应原项目 selectionRemoveFromGroups）
    try {
      final groupName = await _showRemoveFromGroupDialogImpl(
        context: context,
        controller: controller,
        vmState: state,
      );
      if (groupName == null || groupName.isEmpty || !context.mounted) return;

      // 执行从分组移除操作
      await notifier.removeFromGroups(selectedSources, groupName);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('removed_from_group_arg', [groupName])),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示帮助对话框（对应原项目 showHelp("SourceMBookHelp") Line 264）
  Future<void> _showHelp() async {
    try {
      // 从 assets 加载 Markdown 文件（对应原项目 assets.open("web/help/md/SourceMBookHelp.md")）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/SourceMBookHelp.md',
      );

      if (!mounted) return;

      // 显示文本对话框（对应原项目 showDialogFragment(TextDialog(getString(R.string.help), mdText, TextDialog.Mode.MD))）
      unawaited(
        showDialog(
          context: context,
          builder: (context) => TextDialog(
            title: 'help'.getString(context),
            content: mdText,
            mode: TextDialogMode.md,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.tFormat('load_help_failed', [e]))),
      );
    }
  }
}

/// 书源拖拽选择回调（对齐原项目 BookSourceAdapter.dragSelectCallback）
///
/// 使用 DragSelectMode.toggleAndReverse 模式（DragSelectConfig 默认值），
/// 对应原项目 `Mode.ToggleAndReverse`。选中状态由 BookSourceManageNotifier 维护。
class _BookSourceDragSelectCallback extends DragSelectCallback {
  final List<BookSourcePart> sources;
  final void Function(int index, bool selected) _onSelectChange;

  _BookSourceDragSelectCallback({
    required this.sources,
    required this._onSelectChange,
  });

  @override
  bool isIndexSelectable(int index) => index >= 0 && index < sources.length;

  @override
  void onSelectChange(int index, bool selected) =>
      _onSelectChange(index, selected);
}
