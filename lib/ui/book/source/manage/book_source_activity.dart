library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_drop/file_selector.dart' hide XFile; // 文件选择器（XFile 用 share_plus 的）
import 'package:share_plus/share_plus.dart'; // 分享
import 'package:legava/ui/widget/dialog/import_url_dialog.dart'; // 导入URL对话框
import 'package:legava/ui/widget/dialog/text_dialog.dart'; // TextDialog
import 'package:legava/ui/widget/popup_action.dart'; // AccentCheckedPopupMenuItem
import 'package:legava/ui/widget/select_action_bar.dart';
import 'package:legava/ui/widget/recycler/drag_select_touch_helper.dart'; // DragSelectReorderableListView
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/storage/export_file.dart'; // 跨平台导出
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
import 'package:legava/services/check_source_service.dart';
import 'package:legava/helpers/notification/check_source_notification.dart'; // checkSourceService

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
import 'package:legava/utils/app_toast.dart';

part 'book_source_activity_parts.dart';

/// 书源管理界面 - 对应原 Android 项目的 BookSourceActivity.kt
class BookSourceManageScreen extends ConsumerStatefulWidget {
  const BookSourceManageScreen({super.key});

  @override
  ConsumerState<BookSourceManageScreen> createState() =>
      _BookSourceManageScreenState();
}

class _BookSourceManageScreenState extends ConsumerState<BookSourceManageScreen>
    with RestorationMixin {
  /// 搜索控制器
  final _searchController = TextEditingController();

  /// 对应上游 onSaveInstanceState/onActivityCreated 保存的两个字段。
  /// Route 级别的 restoration bucket 会在页面被系统回收/重建时恢复它们。
  final RestorableString _restoredSearchKey = RestorableString('');
  final RestorableInt _restoredCheckStatusFilter = RestorableInt(0);

  /// 当前进度 Snackbar 已切换到最终 N/N 短提示。
  bool _checkSnackBarIsFinal = false;

  /// 进度 Snackbar 单实例：上游复用同一个 SnackBar.setText，
  /// 本端用 ValueNotifier 更新文本，避免 hide/show 造成切换标签时重新弹出。
  final ValueNotifier<String> _checkProgressMessage = ValueNotifier<String>('');
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>?
  _checkSnackBarController;

  /// 校验中切换筛选标签会打开浮层；Flutter 可能因此关闭 Snackbar。
  /// 上游复用同一个 Snackbar，不会因浮层重发而重新弹出，这里做同等抑制。
  bool _checkSnackBarSuspended = false;

  /// 切换筛选标签后的短时抑制定时器。
  Timer? _checkSnackBarResumeTimer;

  /// 是否显示搜索栏
  bool _showSearchBar = false;

  /// 检验状态筛选索引，对应上游 checkStatusFilter：
  /// 0 全部 / 1 需要检验 / 2 检验成功 / 3 检验失败 / 4 无法校验。
  int _checkStatusFilter = 0;

  @override
  String? get restorationId => 'book_source_manage';

  @override
  void restoreState(RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_restoredSearchKey, 'sourceSearch');
    registerForRestoration(_restoredCheckStatusFilter, 'checkStatusFilter');
  }

  /// 统一设置搜索词，顺手写入可恢复状态（对应上游 SearchView 的 query）。
  void _setSearchKey(BookSourceManageNotifier notifier, String key) {
    _restoredSearchKey.value = key;
    notifier.setSearchKey(key);
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !checkSourceService.isRunning) {
      return false;
    }
    if (checkSourceService.isPaused) {
      checkSourceService.stop();
    } else {
      checkSourceService.pause();
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
    // 当前已经在书源管理页时，通知点击无需额外跳转；
    // 离开页面时 helper 会跳过跳转，避免反向依赖 UI。
    CheckSourceNotification.onOpenPage = () {};
    // 恢复校验（对应原项目 resumeCheckSource Line 530-537）
    _resumeCheckSource();
    // 对应上游 onActivityCreated 恢复 sourceSearch / checkStatusFilter。
    // notifier 是 keepAlive 的，但页面被系统回收重建时仍要按保存值复位。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final searchKey = _restoredSearchKey.value;
      final rawFilter = _restoredCheckStatusFilter.value;
      // 对齐上游：隐藏检验状态时强制使用“全部”，不能保留旧筛选。
      final filter = AppConfig.instance.showSourceCheckStatus
          ? rawFilter.clamp(0, _checkStatusFilterValues.length - 1)
          : 0;
      if (searchKey.isEmpty && filter == 0) return;
      final current = ref.read(bookSourceManageProvider);
      setState(() {
        _searchController.text = searchKey;
        _checkStatusFilter = filter;
      });
      final notifier = ref.read(bookSourceManageProvider.notifier);
      if (filter != 0 &&
          _checkStatusFilterValues[filter] != current.checkStatusFilter) {
        notifier.setCheckStatusFilter(_checkStatusFilterValues[filter]);
      }
      if (searchKey.isNotEmpty && searchKey != current.searchKey) {
        _setSearchKey(notifier, searchKey);
      }
    });
    // 【有意偏离上游】原项目 Line 154-156 首次进入会弹 SourceMBookHelp；
    // 本端按产品要求删除所有界面的首次弹窗，帮助改由菜单手动打开。
  }

  @override
  void dispose() {
    // 离开页面前清掉进度 SnackBar：它的时长是分钟级，
    // 不清就会跟着用户跑到下一个页面底部（校验完成与否都碍事）。
    _clearCheckSnackBars();
    _checkProgressMessage.dispose();

    // CheckSourceService 是 App 级单例，而 onProgress/onComplete 是 static 字段。
    // 若不在页面销毁时解绑，闭包会一直持有本页的 BuildContext / State / WidgetRef，
    // 造成整棵页面子树无法被 GC。校验任务本身由服务继续持有，不受解绑影响。
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    CheckSourceService.removeListener(this);
    if (CheckSourceNotification.onOpenPage != null) {
      CheckSourceNotification.onOpenPage = null;
    }
    _searchController.dispose();
    _restoredSearchKey.dispose();
    _restoredCheckStatusFilter.dispose();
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
      // resume() 内部已重播当前进度，避免连弹两条。
      checkSourceService.resume();
    });
  }

  /// 绑定校验的进度 / 完成回调
  ///
  /// 抽成方法供「开始校验」和「重进页面恢复」共用，避免两处逻辑漂移。
  void _bindCheckCallbacks() {
    CheckSourceService.addListener(
      this,
      onProgress: (message, current, total) {
        if (!mounted) return;
        if (!checkSourceService.isRunning) return;
        _checkProgressMessage.value = message;
        if (_checkSnackBarSuspended) return;

        // 最终 N/N 用短 duration 自动消失，避免依赖完成回调的定时器
        // （页面 rebuild / 筛选切换会让完成回调里的 context 失效）。
        final isFinal = total > 0 && current >= total;
        if (isFinal && !_checkSnackBarIsFinal) {
          _checkSnackBarController?.close();
          _checkSnackBarController = null;
          _checkSnackBarIsFinal = true;
          _showCheckProgressSnackBar(const Duration(milliseconds: 1200));
          return;
        }
        if (_checkSnackBarController != null) return;
        _checkSnackBarIsFinal = false;
        _showCheckProgressSnackBar(const Duration(minutes: 5));
      },
      onComplete: () {
        if (!mounted) return;
        setState(() {});

        final manualStop = checkSourceService.stoppedManually;
        // 上游完成即 dismiss；本端的最终进度短提示由自身 duration 收尾。
        // 没有走最终进度分支（异常/跳过）时仍立即清理。
        if (manualStop || !_checkSnackBarIsFinal) {
          _clearCheckSnackBars();
        }

        // 校验结果已写库，但数据库流不保证在本回调前已刷新状态；
        // 显式重载一次，避免必须关闭再打开「显示校验状态」才看到结果。
        unawaited(
          ref.read(bookSourceManageProvider.notifier).loadCheckStatuses(),
        );
      },
    );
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
          _setSearchKey(notifier, '');
          setState(() => _showSearchBar = false);
        }
      },
      child: Scaffold(
        appBar: _buildAppBar(context, state, notifier, ref),
        body: Column(
          children: [
            // 筛选结果视图的常驻标识：否则用户只看到列表变短，
            // 分不清「这是筛选后的结果」还是「书源丢了」
            if (AppConfig.instance.showSourceCheckStatus ||
                (!checkSourceService.isRunning &&
                    (checkSourceService.tasks.isNotEmpty ||
                        CheckSourceService.lastCheckStatus.isNotEmpty)))
              _buildCheckStatusFilter(context),
            Expanded(child: _buildBody(context, state, notifier)),
            _buildSelectActionBar(context, state, notifier),
          ],
        ),
        // 原项目无 FAB，添加书源仅通过菜单项 menu_add_book_source
      ),
    );
  }

  static const List<String> _checkStatusFilterValues = [
    '',
    'NEEDS_CHECK',
    'PASSED',
    'FAILED',
    'UNCHECKABLE',
    // 本端增强：筛出 Packages 兼容缺口书源。
    'NOT_COMPATIBLE',
  ];

  Widget _buildResultButton(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.fact_check_outlined),
      tooltip: 'recent_check_result'.getString(context),
      onPressed: () => _showCheckResultDialog(context, missingReport: null),
    );
  }

  Widget _buildCheckStatusFilter(BuildContext context) {
    final labels = [
      'source_check_all'.getString(context),
      'source_check_needed'.getString(context),
      'source_check_passed'.getString(context),
      'source_check_failed'.getString(context),
      'source_check_uncheckable'.getString(context),
      'source_check_not_compatible'.getString(context),
    ];
    // 校验结果可能在当前进程刚跑完，也可能是从持久化状态恢复出来的。
    // 两种情况下都要能看到结果入口，且校验运行中不强弹。
    final hasResult = !checkSourceService.isRunning &&
        (checkSourceService.tasks.isNotEmpty ||
            CheckSourceService.lastCheckStatus.isNotEmpty);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          if (AppConfig.instance.showSourceCheckStatus)
            SizedBox(
              width: 180,
              child: DropdownButton<int>(
                value: _checkStatusFilter,
                isDense: true,
                isExpanded: true,
                items: [
                  for (var i = 0; i < labels.length; i++)
                    DropdownMenuItem<int>(value: i, child: Text(labels[i])),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  _restoredCheckStatusFilter.value = value;
                  setState(() => _checkStatusFilter = value);
                  if (checkSourceService.isRunning) {
                    // 浮层关闭后短时抑制重弹；之后的进度仍复用同一个 Snackbar。
                    _checkSnackBarSuspended = true;
                    _checkSnackBarResumeTimer?.cancel();
                    _checkSnackBarResumeTimer = Timer(
                      const Duration(milliseconds: 600),
                      () {
                        if (!mounted) return;
                        _checkSnackBarResumeTimer = null;
                        _checkSnackBarSuspended = false;
                      },
                    );
                  }
                  ref
                      .read(bookSourceManageProvider.notifier)
                      .setCheckStatusFilter(_checkStatusFilterValues[value]);
                },
              ),
            ),
          const Spacer(),
          // 本端增强按钮：状态筛选开启时同行最右；关闭时也保留右侧入口。
          if (hasResult) _buildResultButton(context),
        ],
      ),
    );
  }

  List<Widget> _buildCheckControlActions(BuildContext context) {
    final actions = <Widget>[];
    if (checkSourceService.isRunning) {
      actions.addAll([
        IconButton(
          icon: Icon(
            checkSourceService.isPaused ? Icons.play_arrow : Icons.pause,
          ),
          tooltip: (checkSourceService.isPaused ? 'resume' : 'pause').getString(
            context,
          ),
          onPressed: () {
            setState(() {
              if (checkSourceService.isPaused) {
                checkSourceService.resume();
              } else {
                checkSourceService.pause();
              }
            });
          },
        ),
        IconButton(
          icon: const Icon(Icons.stop_circle_outlined),
          tooltip: 'stop'.getString(context),
          onPressed: () => setState(() => checkSourceService.stop()),
        ),
      ]);
    }
    return actions;
  }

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

    if (_showSearchBar) {
      // 搜索模式 AppBar（对应原项目 SearchView）
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            _searchController.clear();
            _setSearchKey(notifier, '');
            setState(() => _showSearchBar = false);
          },
        ),
        title: TextField(
          controller: _searchController,
          // 筛选结果视图**不自动聚焦**（避免一进来就冒光标、弹键盘），
          // 但仍可编辑：用户要能把它改成别的筛选词，
          // 否则筛选视图就被锁死在「失效」这一条上了。
          autofocus: true,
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
                    _setSearchKey(notifier, '');
                  },
                );
              },
            ),
          ),
          // 实时搜索（对应原项目 onQueryTextChange）
          onChanged: (value) {
            _setSearchKey(notifier, value);
          },
          onSubmitted: (value) {
            // 对应原项目 onQueryTextSubmit 返回 false（不做额外操作）
          },
        ),
        // 清除按钮放在 TextField 内部；其余书源管理按钮与上游一致仍保留。
        actions: [
          ..._buildCheckControlActions(context),
          ...buildManageActions(context, state, ref),
        ],
      );
    } else {
      // 正常模式 AppBar
      return AppBar(
        title: Text('book_source_manage'.getString(context)),
        actions: [
          ..._buildCheckControlActions(context),
          // 搜索按钮
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              setState(() {
                _showSearchBar = true;
              });
            },
          ),
          ...buildManageActions(context, state, ref),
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
                  _setSearchKey(notifier, '');
                  setState(() {
                    _showSearchBar = false;
                  });
                },
                child: Text('exit_filter'.getString(context)),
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
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: Theme.of(context).colorScheme.outline),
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
    // 与上游一致：标题复选框常显、整行长按排序，编辑/更多走独立按钮。
    final isManualSort = state.isDragEnabled && !state.showSourceHost;
    return DragSelectReorderableListView(
      itemCount: state.sources.length,
      reorderEnabled: isManualSort,
      // 对齐 project_memory: slideAreaLeft=16，缩小滑动选择区域
      // 默认 0 会导致整个左半屏都成为 slideArea，过大范围容易误触发卡死路径
      config: const DragSelectConfig(slideAreaLeft: 16, slideAreaRight: 50),
      callback: _BookSourceDragSelectCallback(
        sources: state.sources,
        onSelectChange: (index, selected) {
          if (index < 0 || index >= state.sources.length) return;
          final source = state.sources[index];
          // 使用"设置语义"而非"切换语义"：DragSelectReorderableListView 的
          // _notifySelectRangeChange 增量算法依赖"设置为指定状态"的契约，
          // toggle 语义会导致已选项被错误取消，触发更多 onSelectChange 调用，
          // 加剧 setState 风暴。对齐 txt_toc_rule_activity.dart 的 selectRule 实现。
          notifier.setSourceSelection(source, selected);
        },
      ),
      selectedIndices: _getSelectedIndices(state),
      onReorder: (oldIndex, newIndex) {
        if (isManualSort) {
          // Flutter 的 newIndex 已按“先移除再插入”调整过；newIndex > oldIndex
          // 表示在可见列表里向下移动。DB 的 custom_order 是升序，降序视图里
          // 视觉方向要翻转，和上游 `if (sortAscending) after else !after` 一致。
          final displayAfter = newIndex > oldIndex;
          final dbAfter = state.sortAscending ? displayAfter : !displayAfter;
          _handleReorder(oldIndex, newIndex, notifier, state, dbAfter);
        }
      },
      onReorderCommit: isManualSort
          ? () => unawaited(notifier.persistOrder())
          : null,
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
            isSelected: state.selectedSourceUrls.contains(source.bookSourceUrl),
            showSourceHost: state.showSourceHost,
            isHeader: isHeader,
            // 书架使用数量与检验状态（对应上游 bookshelfCounts / showSourceCheckStatus）
            bookshelfCount: state.bookshelfCounts[source.bookSourceUrl] ?? 0,
            checkStatus: state.checkStatuses[source.bookSourceUrl] ?? 'NEEDS_CHECK',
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
              // 点击标题复选框切换选中状态（对齐原项目 cbBookSource）
              notifier.setSourceSelection(source, selected);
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

  Widget _buildSelectActionBar(
    BuildContext context,
    BookSourceManageState state,
    BookSourceManageNotifier notifier,
  ) {
    return SelectActionBar(
      selectCount: state.visibleSelectedSources.length,
      allCount: state.sources.length,
      mainActionText: 'delete'.getString(context),
      actions: [
        PopupMenuItem(
          value: 'enable',
          child: Text('enable_selection'.getString(context)),
        ),
        PopupMenuItem(
          value: 'disable',
          child: Text('disable_selection'.getString(context)),
        ),
        PopupMenuItem(
          value: 'group',
          child: Text('add_group'.getString(context)),
        ),
        PopupMenuItem(
          value: 'removeGroup',
          child: Text('remove_group'.getString(context)),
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
          value: 'top',
          child: Text('selection_to_top'.getString(context)),
        ),
        PopupMenuItem(
          value: 'bottom',
          child: Text('selection_to_bottom'.getString(context)),
        ),
        PopupMenuItem(
          value: 'exportSelection',
          child: Text('export_selection'.getString(context)),
        ),
        PopupMenuItem(
          value: 'shareSelection',
          child: Text('share_selected_source'.getString(context)),
        ),
        PopupMenuItem(
          value: 'checkSource',
          child: Text('check_select_source'.getString(context)),
        ),
        PopupMenuItem(
          value: 'checkInterval',
          child: Text('check_selected_interval'.getString(context)),
        ),
        // 本端增强，放在上游项之后
        PopupMenuItem(
          value: 'exportPassphraseSelection',
          child: Text('export_passphrase'.getString(context)),
        ),
      ],
      onActionSelected: (value) {
        unawaited(_handleBatchAction(context, value, notifier, state));
      },
      callback: SelectActionBarCallback(
        onSelectAll: (all) {
          // 上游 selectAll(false) 走 adapter.revertSelection，只切当前可见项。
          if (all) {
            notifier.selectAllSources();
          } else {
            notifier.revertSelection();
          }
        },
        onRevertSelection: notifier.revertSelection,
        onClickSelectBarMainAction: () {
          unawaited(_handleBatchAction(context, 'delete', notifier, state));
        },
      ),
    );
  }

  /// 获取已选中项的索引集合（将 `Set<BookSourcePart>` 转换为 `Set<int>`）
  Set<int> _getSelectedIndices(BookSourceManageState state) {
    final indices = <int>{};
    for (var i = 0; i < state.sources.length; i++) {
      if (state.selectedSourceUrls.contains(state.sources[i].bookSourceUrl)) {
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
    bool dbAfter,
  ) {
    // onReorderItem 已按 Flutter 约定调整过 newIndex（向下移动时减一），
    // 这里不能再减一次，否则轻量排序和原生排序都会错位一格。
    final newSources = List<BookSourcePart>.from(state.sources);
    final item = newSources.removeAt(oldIndex);
    newSources.insert(newIndex, item);

    // 上游 onClearView 取的是最终可见列表里的相邻项作为 target：
    // 向下移动取前一项，向上移动取后一项。after 则由调用方按升降序翻转。
    final displayAfter = newIndex > oldIndex;
    final targetIndex = displayAfter ? newIndex - 1 : newIndex + 1;
    final targetUrl = (targetIndex >= 0 && targetIndex < newSources.length)
        ? newSources[targetIndex].bookSourceUrl
        : null;
    notifier.setPendingReorder(
      movedUrl: item.bookSourceUrl,
      targetUrl: targetUrl,
      after: dbAfter,
    );

    // 拖动中只更新内存顺序，保证跟手；customOrder 在松手时统一落库。
    notifier.previewOrder(newSources);
  }

  /// 获取书源主机名
  String _getSourceHost(String url) =>
      BookSourceManageNotifier.getSourceHostKey(url);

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
        _setSearchKey(notifier, BookSourceSearchKey.enabled);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_disabled':
        _searchController.text = BookSourceSearchKey.disabled;
        _setSearchKey(notifier, BookSourceSearchKey.disabled);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_need_login':
        _searchController.text = BookSourceSearchKey.needLogin;
        _setSearchKey(notifier, BookSourceSearchKey.needLogin);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_no_group':
        _searchController.text = BookSourceSearchKey.noGroup;
        _setSearchKey(notifier, BookSourceSearchKey.noGroup);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_enabled_explore':
        _searchController.text = BookSourceSearchKey.enabledExplore;
        _setSearchKey(notifier, BookSourceSearchKey.enabledExplore);
        setState(() {
          _showSearchBar = true;
        });
        break;
      case 'filter_disabled_explore':
        _searchController.text = BookSourceSearchKey.disabledExplore;
        _setSearchKey(notifier, BookSourceSearchKey.disabledExplore);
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
          _setSearchKey(notifier, searchKey);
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
        if (!AppConfig.instance.showSourceCheckStatus) {
          _restoredCheckStatusFilter.value = 0;
          setState(() => _checkStatusFilter = 0);
          notifier.setCheckStatusFilter('');
        }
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(I18nFmt.selectFileFailedArg(e))));
    }
  }

  /// 导入本地 JS 单文件书源文件（对应上游 js 文件导入）
  Future<void> _importJsSourceFile(String path) async {
    try {
      final text = await File(path).readAsString();
      final source = await JsSourceUpsert.save(text);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(AppI18n.t('import_success'))));
      // 导入后进入 JS 编辑页（对应上游导入后直接编辑）
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => JsSourceEditPage(sourceUrl: source.bookSourceUrl),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.scanQrFailedArg(e))));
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
    if (state.visibleSelectedSources.isEmpty) {
      if (!context.mounted) return;
      AppToast.showMessage('please_select_book_source'.getString(context));
      return;
    }

    try {
      // 保存到临时文件
      final filePath = await notifier.saveSelectedToFile();
      if (filePath == null || !context.mounted) {
        if (context.mounted) {
          AppToast.showMessage('export_failed'.getString(context));
        }
        return;
      }

      // 读取 JSON 内容
      final file = File(filePath);
      final jsonContent = await file.readAsString();

      // 桌面弹保存对话框；移动端写入导出目录（与「分享选中」语义区分）。
      final savedPath = await saveExportText(
        content: jsonContent,
        suggestedName: 'bookSource.json',
        acceptedTypeGroups: const [
          XTypeGroup(label: 'JSON', extensions: ['json']),
        ],
      );
      if (savedPath == null || !context.mounted) return; // 用户取消
      if (Platform.isAndroid || Platform.isIOS) {
        // 移动端没有保存对话框，必须把落盘路径告诉用户
        AppToast.showMessage(I18nFmt.exportSuccessPathArg(savedPath));
      } else {
        AppToast.showMessage(
          I18nFmt.exportedCountSources(state.visibleSelectedSources.length),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.exportFailedArg(e))));
    }
  }

  /// 分享选中书源（对应原项目 menu_share_source Line 484-491）
  Future<void> _shareSelection(
    BuildContext context,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    if (state.visibleSelectedSources.isEmpty) {
      if (!context.mounted) return;
      AppToast.showMessage('please_select_book_source'.getString(context));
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.shareFailedArg(e))));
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
    final selectedSources = state.visibleSelectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      AppToast.showMessage('please_select_book_source'.getString(context));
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
                    : I18nFmt.sharePassphraseDaysArg(days),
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
      AppToast.showMessage('share_passphrase_unsafe'.getString(context));
      return;
    }

    await Clipboard.setData(ClipboardData(text: passphrases.join('\n')));

    if (!context.mounted) return;
    final message = hasUnsafe
        ? AppI18n.t('share_passphrase_partial_copied')
        : AppI18n.t('share_passphrase_copied');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// 显示校验书源对话框（对应原项目 checkSource Line 499-528）
  Future<void> _showCheckSourceDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final currentState = ref.read(bookSourceManageProvider);

    // 1. 获取当前可见且选中的书源（对齐上游 adapter.selection）
    final selectedSources = currentState.visibleSelectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      AppToast.showMessage(
        'please_select_book_source_to_check'.getString(context),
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
      _clearCheckSnackBars();
      _checkProgressMessage.value = '';
      final started = checkSourceService.start(selectedSources);
      if (mounted) setState(() {});
      if (!started) {
        if (context.mounted) {
          AppToast.showMessage('check_source_busy'.getString(context));
        }
        return;
      }

      if (!context.mounted) return;
    } finally {
      controller.dispose();
    }
  }

  /// 校验结果明细对话框
  ///
  /// 原项目完成后只给一条 toast，看不出「哪个源失败、失败原因是什么」。
  /// 这里按书源列出状态与错误，完整的错误文本可长按复制。
  Future<void> _showCheckResultDialog(
    BuildContext context, {
    String? missingReport,
  }) async {
    // 上游 Debug 保留最近 4 个已完成会话；本端结果入口按会话查看，
    // 默认显示最新一次。无内存快照（冷启动）时才回退持久化状态。
    final sessions = Debug.recentFinishedCheckSnapshots.reversed.toList();
    int? selectedSession = sessions.isEmpty ? null : sessions.first.sessionId;
    List<Map<String, String>> results;
    if (sessions.isNotEmpty) {
      results = await CheckSourceService.resultsFromSnapshot(
        sessions.first.snapshot,
      );
    } else if (checkSourceService.results.isNotEmpty) {
      results = checkSourceService.results;
    } else {
      results = await CheckSourceService.getPersistedResults();
    }
    if (!context.mounted) return;

    final theme = Theme.of(context);
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          String statusOf(String raw) => raw.toUpperCase();
          int countOf(List<Map<String, String>> rows, String status) {
            return rows
                .where((row) => statusOf(row['status'] ?? '') == status)
                .length;
          }
          final passed = countOf(results, 'PASSED');
          final failed = countOf(results, 'FAILED');
          final uncheckable = countOf(results, 'UNCHECKABLE');
          final notCompleted = countOf(results, 'NOT_COMPLETED');

          Future<void> selectSession(int sessionId) async {
            final entry = sessions.where((e) => e.sessionId == sessionId);
            if (entry.isEmpty) return;
            final rows = await CheckSourceService.resultsFromSnapshot(
              entry.first.snapshot,
            );
            if (!ctx.mounted) return;
            setDialogState(() {
              selectedSession = sessionId;
              results = rows;
            });
          }

          return AlertDialog(
            title: Text('recent_check_result'.getString(context)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sessions.length > 1)
                    DropdownButton<int>(
                      value: selectedSession,
                      isDense: true,
                      isExpanded: true,
                      items: [
                        for (var i = 0; i < sessions.length; i++)
                          DropdownMenuItem<int>(
                            value: sessions[i].sessionId,
                            child: Text(
                              i == 0
                                  ? '${AppI18n.t('latest_check')} · #${sessions[i].sessionId}'
                                  : '#${sessions[i].sessionId}',
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value != null) unawaited(selectSession(value));
                      },
                    ),
                  Text(
                    <String>[
                      '共 ${results.length} 个',
                      '${AppI18n.t('source_check_passed')} $passed',
                      '${AppI18n.t('source_check_failed')} $failed',
                      if (uncheckable > 0)
                        '${AppI18n.t('source_check_uncheckable')} $uncheckable',
                      if (notCompleted > 0) '未写回 $notCompleted',
                    ].join(' · '),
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
                        final status = statusOf(r['status'] ?? '');
                        final passed = status == 'PASSED';
                        final neutral =
                            status == 'UNCHECKABLE' || status == 'NOT_COMPLETED';
                        final iconColor = passed
                            ? Colors.green
                            : neutral
                            ? theme.colorScheme.onSurfaceVariant
                            : theme.colorScheme.error;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            passed
                                ? Icons.check_circle_outline
                                : neutral
                                ? Icons.help_outline
                                : Icons.error_outline,
                            size: 20,
                            color: iconColor,
                          ),
                          title: Text(
                            r['name'] ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: () {
                            final groups = (r['groups'] ?? '').replaceAll(
                              '\n',
                              '、',
                            );
                            final error = r['error'] ?? '';
                            final text = <String>[
                              if (groups.isNotEmpty) groups,
                              if (error.isNotEmpty) error,
                            ].join(' · ');
                            if (text.isEmpty) return null;
                            return Text(
                              text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            );
                          }(),
                          trailing: const Icon(Icons.chevron_right, size: 18),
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
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (context.mounted) {
                        _showMissingPackagesDialog(context, missingReport);
                      }
                    });
                  },
                  child: Text('view_compat_gap'.getString(context)),
                ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('close'.getString(context)),
              ),
            ],
          );
        },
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

  /// 显示校验进度 Snackbar。
  void _showCheckProgressSnackBar(Duration duration) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final controller = messenger.showSnackBar(
      SnackBar(
        content: ValueListenableBuilder<String>(
          valueListenable: _checkProgressMessage,
          builder: (context, text, _) =>
              Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        duration: duration,
        action: duration == const Duration(milliseconds: 1200)
            ? null
            : SnackBarAction(
                label: 'cancel'.getString(context),
                onPressed: () => checkSourceService.stop(),
              ),
      ),
    );
    _checkSnackBarController = controller;
    unawaited(
      controller.closed.whenComplete(() {
        if (identical(_checkSnackBarController, controller)) {
          _checkSnackBarController = null;
          _checkSnackBarIsFinal = false;
        }
      }),
    );
  }

  /// 安全地清空当前页面上的 SnackBar
  ///
  /// 校验完成时页面可能已经销毁（用户离开了书源管理页），此时
  /// `ScaffoldMessenger.maybeOf(context)` 会抛异常。用 try/catch 吞掉，
  /// 宁可不清也不能让收尾流程崩掉。
  void _clearCheckSnackBars() {
    final controller = _checkSnackBarController;
    _checkSnackBarController = null;
    _checkSnackBarIsFinal = false;
    _checkSnackBarSuspended = false;
    _checkSnackBarResumeTimer?.cancel();
    _checkSnackBarResumeTimer = null;
    try {
      controller?.close();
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
    final passed = result['status']?.toUpperCase() == 'PASSED';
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
            child: SelectableText(value, style: theme.textTheme.bodySmall),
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

  /// 处理批量操作（对应原项目 selectActionBar 的批量操作）
  Future<void> _handleBatchAction(
    BuildContext context,
    String action,
    BookSourceManageNotifier notifier,
    BookSourceManageState state,
  ) async {
    final selectedSources = state.visibleSelectedSources;

    switch (action) {
      case 'enable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          AppToast.showMessage('please_select_book_source'.getString(context));
          return;
        }
        // 批量启用
        await notifier.enableSources(true, selectedSources);
        if (!context.mounted) return;
        AppToast.showMessage(
          I18nFmt.enabledCountSources(selectedSources.length),
        );
        break;
      case 'disable':
        if (selectedSources.isEmpty) {
          if (!context.mounted) return;
          AppToast.showMessage('please_select_book_source'.getString(context));
          return;
        }
        // 批量禁用
        await notifier.enableSources(false, selectedSources);
        if (!context.mounted) return;
        AppToast.showMessage(
          I18nFmt.disabledCountSources(selectedSources.length),
        );
        break;
      case 'top':
        if (selectedSources.isEmpty) return;
        // 批量置顶
        await notifier.topSource(selectedSources);
        if (!context.mounted) return;
        AppToast.showMessage(
          I18nFmt.toppedCountSources(selectedSources.length),
        );
        break;
      case 'bottom':
        if (selectedSources.isEmpty) return;
        // 批量置底
        await notifier.bottomSource(selectedSources);
        if (!context.mounted) return;
        AppToast.showMessage(
          I18nFmt.bottomedCountSources(selectedSources.length),
        );
        break;
      case 'enableExplore':
        if (selectedSources.isEmpty) return;
        // 批量启用发现
        await notifier.enableExploreSources(true, selectedSources);
        if (!context.mounted) return;
        AppToast.showMessage(
          I18nFmt.enabledExploreCountSources(selectedSources.length),
        );
        break;
      case 'disableExplore':
        if (selectedSources.isEmpty) return;
        // 批量禁用发现
        await notifier.enableExploreSources(false, selectedSources);
        if (!context.mounted) return;
        AppToast.showMessage(
          I18nFmt.disabledExploreCountSources(selectedSources.length),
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
    final selectedSources = state.visibleSelectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      AppToast.showMessage('please_select_book_source'.getString(context));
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
      AppToast.showMessage(I18nFmt.addedToGroupArg(groupName));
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
    final selectedSources = state.visibleSelectedSources;
    if (selectedSources.isEmpty) {
      if (!context.mounted) return;
      AppToast.showMessage('please_select_book_source'.getString(context));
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
      AppToast.showMessage(I18nFmt.removedFromGroupArg(groupName));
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
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(I18nFmt.loadHelpFailed(e))));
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

extension _CheckSourceAppBarActions on _BookSourceManageScreenState {
  /// 书源管理公共操作按钮：上游 sort/group 为 showAsAction="always"，
  /// 其余收在 overflow；搜索/筛选态仍保留这些按钮。
  List<Widget> buildManageActions(
    BuildContext context,
    BookSourceManageState state,
    WidgetRef ref,
  ) {
    return [
      // 排序按钮（对应原项目 ic_sort showAsAction="always"）
      PopupMenuButton<String>(
        icon: const Icon(Icons.sort),
        iconColor: Theme.of(context).appBarTheme.foregroundColor,
        tooltip: 'sort'.getString(context),
        onSelected: (value) => _handleSortAction(value, ref),
        itemBuilder: (context) => [
          AccentCheckedPopupMenuItem<String>(
            value: 'sort_desc',
            checked: !state.sortAscending,
            label: 'sort_desc'.getString(context),
          ),
          const PopupMenuDivider(),
          ...<({BookSourceSort sort, String labelKey})>[
            (sort: BookSourceSort.defaultSort, labelKey: 'sort_manual'),
            (sort: BookSourceSort.weight, labelKey: 'sort_auto'),
            (sort: BookSourceSort.name, labelKey: 'sort_by_name'),
            (sort: BookSourceSort.url, labelKey: 'sort_by_url'),
            (sort: BookSourceSort.update, labelKey: 'sort_by_lastUpdateTime'),
            (sort: BookSourceSort.respond, labelKey: 'sort_by_respondTime'),
            (sort: BookSourceSort.enable, labelKey: 'is_enabled'),
          ].map(
            (item) => AccentCheckedPopupMenuItem<String>(
              value: 'sort_${item.sort.name}',
              checked: state.sortType == item.sort,
              label: item.labelKey.getString(context),
            ),
          ),
        ],
      ),
      // 分组按钮（对应原项目 ic_groups showAsAction="always"）
      PopupMenuButton<String>(
        icon: const Icon(Icons.group),
        iconColor: Theme.of(context).appBarTheme.foregroundColor,
        tooltip: 'group'.getString(context),
        onSelected: (value) => _handleGroupAction(context, value, ref),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'group_manage',
            child: Text('group_manage'.getString(context)),
          ),
          const PopupMenuDivider(),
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
            child: Text('no_group'.getString(context)),
          ),
          PopupMenuItem(
            value: 'filter_enabled_explore',
            child: Text('enabled_explore'.getString(context)),
          ),
          PopupMenuItem(
            value: 'filter_disabled_explore',
            child: Text('disabled_explore'.getString(context)),
          ),
          if (state.groups.isNotEmpty) const PopupMenuDivider(),
          ...state.groups.map(
            (group) =>
                PopupMenuItem(value: 'filter_group:$group', child: Text(group)),
          ),
        ],
      ),
      // 更多操作菜单（对应原项目 book_source.xml showAsAction="never"）
      PopupMenuButton<String>(
        iconColor: Theme.of(context).appBarTheme.foregroundColor,
        tooltip: 'more_options'.getString(context),
        onSelected: (value) =>
            unawaited(_handleMenuAction(context, value, ref)),
        itemBuilder: (context) => [
          PopupMenuItem(
            value: 'add_source',
            child: Text('add_book_source'.getString(context)),
          ),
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
          AccentCheckedPopupMenuItem(
            value: 'group_by_domain',
            checked: state.showSourceHost,
            label: 'group_sources_by_domain'.getString(context),
          ),
          AccentCheckedPopupMenuItem(
            value: 'show_check_status',
            checked: AppConfig.instance.showSourceCheckStatus,
            label: 'show_source_check_status'.getString(context),
          ),
          AccentCheckedPopupMenuItem(
            value: 'show_bookshelf_count',
            checked: AppConfig.instance.showSourceBookshelfCount,
            label: 'show_source_bookshelf_count'.getString(context),
          ),
          AccentCheckedPopupMenuItem(
            value: 'block_source_navigation',
            checked: AppConfig.instance.blockSourceNavigation,
            label: 'block_source_navigation'.getString(context),
          ),
          AccentCheckedPopupMenuItem(
            value: 'check_detail_full',
            checked: AppConfig.instance.checkDetailFullMessage,
            label: 'check_detail_full'.getString(context),
          ),
          PopupMenuItem(value: 'help', child: Text('help'.getString(context))),
        ],
      ),
    ];
  }
}
