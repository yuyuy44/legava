import 'package:legava/generated/i18n_keys.dart';

import 'dart:async'; // StreamSubscription
import 'dart:convert'; // JsonEncoder
import 'dart:io'; // File

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/data/entities/book_source_part.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/constants/event_bus.dart'; // EventBus, observeEvent
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/services/check_source_service.dart'; // CheckSourceService
import 'package:legava/utils/network_utils.dart'; // NetworkUtils.getSubDomainOrNull
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/utils/string_extensions.dart'; // cnCompare（中文拼音排序）
import 'package:path_provider/path_provider.dart';
import 'package:legava/utils/app_i18n.dart'; // getTemporaryDirectory

import 'book_source_sort.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
// DAO 类型（阶段 5-A：字段初始化器改 getter 后需要显式类型）
import 'package:legava/data/dao/book_source_dao.dart';
part 'book_source_view_model.g.dart';

/// 书源管理状态
class BookSourceManageState {
  final List<BookSourcePart> sources;
  final List<BookSourcePart> selectedSources;

  /// 选中项 URL 索引。
  ///
  /// 书源数上千时，列表项逐个用 `selectedSources.contains(source)` 判断
  /// 会把拖动选择变成 O(n²)。这里按 URL 建索引，判断降为 O(1)，
  /// 也避免 DB 流刷新出新的 BookSourcePart 实例后选中态丢失。
  final Set<String> selectedSourceUrls;
  final bool isLoading;
  final String? error;
  final String searchKey; // 搜索关键字（对应原项目 searchView.query）
  final BookSourceSort sortType; // 排序方式（对应原项目 sort）
  final bool sortAscending; // 排序方向（对应原项目 sortAscending）
  final bool showSourceHost; // 是否显示主机名（对应原项目 showSourceHost）
  final List<String> groups; // 动态分组列表（对应原项目 groups）

  /// 书架使用数量（url -> 数量，对应上游 bookshelfCounts）
  final Map<String, int> bookshelfCounts;

  /// 检验状态（url -> 'passed' | 'failed'，对应上游 showSourceCheckStatus）
  final Map<String, String> checkStatuses;

  /// 检验状态筛选（'' / needs / passed / failed / uncheckable）
  final String checkStatusFilter;

  /// 是否可拖拽（对应原项目 itemTouchCallback.isCanDrag）
  /// 仅在手动排序且非按域名分组时可用
  bool get isDragEnabled =>
      sortType == BookSourceSort.defaultSort && !showSourceHost;

  /// 当前列表内可见的选中项。
  ///
  /// 上游 BookSourceAdapter.selection 就是 `getItems().filter{selected}`，
  /// 批量操作/导出不能使用跨筛选保留的 selectedSources。
  List<BookSourcePart> get visibleSelectedSources => sources
      .where((source) => selectedSourceUrls.contains(source.bookSourceUrl))
      .toList();

  const BookSourceManageState({
    this.sources = const [],
    this.selectedSources = const [],
    this.selectedSourceUrls = const <String>{},
    this.isLoading = false,
    this.error,
    this.searchKey = '',
    this.sortType = BookSourceSort.defaultSort,
    this.sortAscending = true,
    this.showSourceHost = false,
    this.groups = const [],
    this.bookshelfCounts = const {},
    this.checkStatuses = const {},
    this.checkStatusFilter = '',
  });

  BookSourceManageState copyWith({
    List<BookSourcePart>? sources,
    List<BookSourcePart>? selectedSources,
    bool? isLoading,
    String? error,
    String? searchKey,
    BookSourceSort? sortType,
    bool? sortAscending,
    bool? showSourceHost,
    List<String>? groups,
    Map<String, int>? bookshelfCounts,
    Map<String, String>? checkStatuses,
    String? checkStatusFilter,
  }) {
    final nextSelected = selectedSources ?? this.selectedSources;
    return BookSourceManageState(
      sources: sources ?? this.sources,
      selectedSources: nextSelected,
      selectedSourceUrls: selectedSources != null
          ? nextSelected.map((s) => s.bookSourceUrl).toSet()
          : selectedSourceUrls,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      searchKey: searchKey ?? this.searchKey,
      sortType: sortType ?? this.sortType,
      sortAscending: sortAscending ?? this.sortAscending,
      showSourceHost: showSourceHost ?? this.showSourceHost,
      groups: groups ?? this.groups,
      bookshelfCounts: bookshelfCounts ?? this.bookshelfCounts,
      checkStatuses: checkStatuses ?? this.checkStatuses,
      checkStatusFilter: checkStatusFilter ?? this.checkStatusFilter,
    );
  }
}

/// 特殊搜索关键字常量（对应原项目 strings.xml 中的 R.string.enabled 等）
class BookSourceSearchKey {
  // 必须是 getter：运行期切语言后 AppI18n.t 的结果会变，static final
  // 会在首次访问时固定成旧语言的文案，导致特殊搜索词失效。
  static String get enabled => AppI18n.t('enabled');
  static String get disabled => AppI18n.t('disabled');
  static String get needLogin => AppI18n.t('need_login');
  static String get noGroup => AppI18n.t('no_group');
  static String get enabledExplore => AppI18n.t('enabled_explore');
  static String get disabledExplore => AppI18n.t('disabled_explore');
  static const String groupPrefix = 'group:';
}

/// 书源管理 Notifier（对应原项目 BookSourceViewModel）
@Riverpod(keepAlive: true)
class BookSourceManageNotifier extends _$BookSourceManageNotifier {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  BookSourceDao get _bookSourceDao => _appDb.bookSourceDao;
  StreamSubscription<List<BookSourcePart>>? _sourceSubscription;
  StreamSubscription<List<String>>? _groupsSubscription;

  /// 域名缓存（对应原项目 BookSourceActivity.hostMap）
  final Map<String, String> _hostMap = {};

  /// 是否正在执行拖拽排序（用于抑制 DB 流触发的全量重载）
  /// 拖拽排序后直接更新 state，避免 DB 流触发的全量重建导致 UI 卡死
  bool _isReordering = false;

  /// 最后一次拖拽的「被移动项 / 相邻目标 / DB 方向的 after」。
  ///
  /// 升序时与可见列表方向一致；降序时由 Activity 翻转，因为 DB 的
  /// custom_order 始终按升序存储，而 state.sources 是可见的降序视图。
  String? _pendingMoveUrl;
  String? _pendingTargetUrl;
  bool _pendingMoveAfter = false;

  void setPendingReorder({
    required String movedUrl,
    required String? targetUrl,
    required bool after,
  }) {
    _pendingMoveUrl = movedUrl;
    _pendingTargetUrl = targetUrl;
    _pendingMoveAfter = after;
  }

  /// 首屏列表是否已就绪；用于把非关键初始化延后到列表出现之后。
  bool _firstListLoaded = false;

  @override
  BookSourceManageState build() {
    // 首屏关键路径只订阅书源列表。分组菜单、统计和一次性数据迁移都不阻塞列表出现。
    // Notifier 在 build() 期间不允许读写 state，因此延迟到 microtask。
    unawaited(Future.microtask(_subscribeToSources));

    ref.onDispose(() {
      unawaited(_sourceSubscription?.cancel());
      unawaited(_groupsSubscription?.cancel());
      _cancelBookshelfCountListener?.call();
    });
    return const BookSourceManageState(isLoading: true);
  }

  /// 书架变化监听取消函数
  void Function()? _cancelBookshelfCountListener;

  /// 加载书架使用数量（对应上游 BookSourceActivity 书架变化刷新）
  Future<void> _loadBookshelfCounts() async {
    // 开关关闭时不统计：这一步要扫一遍书架表，书源多时列表加载会明显变慢
    if (!AppConfig.instance.showSourceBookshelfCount) {
      if (state.bookshelfCounts.isNotEmpty) {
        state = state.copyWith(bookshelfCounts: const {});
      }
      return;
    }
    try {
      final counts = await _appDb.bookDao.getBookCountByOrigin();
      if (!ref.mounted) return;
      state = state.copyWith(bookshelfCounts: counts);
    } catch (e) {
      AppLog().put('BookSourceManage: 加载书架使用数量失败', error: e);
    }
    // 监听书架刷新事件实时更新（对应上游删除书籍或切换书源后实时更新）
    _cancelBookshelfCountListener?.call();
    _cancelBookshelfCountListener = observeEvent(EventBus.bookshelfRefresh, (
      _,
    ) {
      unawaited(_loadBookshelfCounts());
    });
  }

  /// 加载检验状态（对应上游 showSourceCheckStatus 开关）
  Future<void> _loadCheckStatuses() async {
    if (!AppConfig.instance.showSourceCheckStatus) return;
    // 一次批量读，避免逐个 getCheckStatus（书源多时是上千次查询）
    final statuses = await CheckSourceService.getCheckStatuses(
      state.sources.map((s) => s.bookSourceUrl).toList(),
    );
    if (!ref.mounted) return;
    // 合并内存中的最新校验结果（刚校验完尚未持久化读取的条目）
    statuses.addAll(CheckSourceService.lastCheckStatus);
    state = state.copyWith(checkStatuses: statuses);
  }

  /// 重新加载检验状态（开关切换后由 UI 调用）
  Future<void> loadCheckStatuses() async {
    if (!AppConfig.instance.showSourceCheckStatus) {
      if (ref.mounted) state = state.copyWith(checkStatuses: const {});
      return;
    }
    await _loadCheckStatuses();
  }

  /// 重新加载书架使用数量（开关切换后由 UI 调用）
  Future<void> loadBookshelfCounts() async {
    await _loadBookshelfCounts();
  }

  /// 订阅分组变化（对应原项目 initLiveDataGroup Line 395-415）
  void _subscribeToGroups() {
    unawaited(_groupsSubscription?.cancel());
    _groupsSubscription = _bookSourceDao.flowGroups().listen(
      (groups) {
        if (!ref.mounted) return;
        final key = state.searchKey;
        final missingGroup =
            key.startsWith(BookSourceSearchKey.groupPrefix) &&
            !groups.contains(
              key.substring(BookSourceSearchKey.groupPrefix.length),
            );
        state = state.copyWith(
          groups: groups,
          searchKey: missingGroup ? '' : key,
        );
        if (missingGroup) _subscribeToSources();
      },
      onError: (e) {
        AppLog().put('BookSourceManage: 加载分组失败', error: e);
      },
    );
  }

  /// 订阅数据库变化（对应原项目 upBookSource 中的 flow 方法）
  void _subscribeToSources() {
    unawaited(_sourceSubscription?.cancel());

    final stream = _getSearchStream(state.searchKey);

    _sourceSubscription = stream
        .map((data) {
          _hostMap.clear(); // 对应原项目 hostMap.clear()
          final filter = state.checkStatusFilter;
          // UI 使用上游常量（NEEDS_CHECK/PASSED/FAILED/UNCHECKABLE），
          // 本端 cache 历史上存的是小写 passed/failed/uncheckable。
          final storedFilter = switch (filter) {
            'PASSED' => 'passed',
            'FAILED' => 'failed',
            'UNCHECKABLE' => 'uncheckable',
            _ => filter,
          };
          final filtered = filter.isEmpty
              ? data
              : data.where((source) {
                  // 上游 BookSourcePart.checkStatus 默认 NEEDS_CHECK，
                  // 未写入 cache 的新源也应落入「需要检验」。
                  final status =
                      state.checkStatuses[source.bookSourceUrl] ??
                      'NEEDS_CHECK';
                  return status == storedFilter;
                }).toList();
          return _sortSources(filtered, state.sortType, state.sortAscending);
        })
        .listen(
          (sortedData) {
            if (!ref.mounted) return;
            // 拖拽排序期间跳过 DB 流触发的全量重载，避免 UI 卡死
            // upOrder 已直接更新 state.sources，无需 DB 流再次刷新
            if (_isReordering) return;
            // 跳过与当前 state.sources 顺序一致的冗余更新
            // upOrder 完成后 DB 流会触发，但 sortedData 与 state.sources 顺序一致，
            // 此时 state.copyWith 会触发 UI 重建导致拖拽动画中断卡死
            if (_sourcesEqualByOrder(sortedData, state.sources)) {
              // 但 loading 必须清掉：首次加载拿到**空列表**时（数据库还没就绪、
              // 或搜索「失效」后确实没有失效源），两侧都是空数组会命中这个
              // 分支直接返回，isLoading 就永远停在 true——页面一片空白加转圈。
              if (state.isLoading) {
                state = state.copyWith(isLoading: false);
              }
              return;
            }
            state = state.copyWith(sources: sortedData, isLoading: false);
            if (!_firstListLoaded) {
              _firstListLoaded = true;
              // 首帧之后再启动非关键查询，避免与列表首屏抢 IO / CPU。
              unawaited(Future<void>.delayed(const Duration(milliseconds: 120), () {
                if (!ref.mounted) return;
                _subscribeToGroups();
                unawaited(_loadBookshelfCounts());
                // 修复历史脏数据：旧版本把 i18n key 写进了分组名。
                unawaited(CheckSourceService.migrateLegacyCheckGroups());
              }));
            }
            // 检验状态随列表就绪后加载（对应上游 showSourceCheckStatus）
            unawaited(_loadCheckStatuses());
          },
          onError: (e) {
            if (!ref.mounted) return;
            state = state.copyWith(
              isLoading: false,
              error: I18nFmt.loadBookSourceFailedArg(e),
            );
            AppLog().put('BookSourceManage: 加载书源失败', error: e);
          },
        );
  }

  /// 比较两个 BookSourcePart 列表的顺序是否一致（按 bookSourceUrl 比较）
  ///
  /// 用于跳过 upOrder 后 DB 流触发的冗余重建：
  /// upOrder 已直接更新 state.sources，DB 流返回的 sortedData 顺序一致时无需再触发 UI 重建
  static bool _sourcesEqualByOrder(
    List<BookSourcePart> a,
    List<BookSourcePart> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i].bookSourceUrl != b[i].bookSourceUrl) return false;
    }
    return true;
  }

  /// 根据搜索关键字获取对应的流（对应原项目 upBookSource Line 293-332）
  Stream<List<BookSourcePart>> _getSearchStream(String searchKey) {
    if (searchKey.isEmpty) {
      return _bookSourceDao.flowAll();
    }

    if (searchKey == BookSourceSearchKey.enabled) {
      return _bookSourceDao.flowEnabled();
    }

    if (searchKey == BookSourceSearchKey.disabled) {
      return _bookSourceDao.flowDisabled();
    }

    if (searchKey == BookSourceSearchKey.needLogin) {
      return _bookSourceDao.flowLogin();
    }

    if (searchKey == BookSourceSearchKey.noGroup) {
      return _bookSourceDao.flowNoGroup();
    }

    if (searchKey == BookSourceSearchKey.enabledExplore) {
      return _bookSourceDao.flowEnabledExplore();
    }

    if (searchKey == BookSourceSearchKey.disabledExplore) {
      return _bookSourceDao.flowDisabledExplore();
    }

    if (searchKey.startsWith(BookSourceSearchKey.groupPrefix)) {
      final key = searchKey.substring(BookSourceSearchKey.groupPrefix.length);
      return _bookSourceDao.flowGroupSearch(key);
    }

    return _bookSourceDao.flowSearchWithCheckDetail(searchKey);
  }

  /// 获取书源主机名（对应原项目 BookSourceActivity.getSourceHost Line 692-696）
  /// 使用缓存避免重复解析
  static String getSourceHostKey(String url) =>
      NetworkUtils.getSubDomainOrNull(url) ?? '#';

  String _getSourceHost(String url) =>
      _hostMap.putIfAbsent(url, () => getSourceHostKey(url));

  /// 排序书源列表（对应原项目 getBookSources Line 210-248）
  List<BookSourcePart> _sortSources(
    List<BookSourcePart> data,
    BookSourceSort sort,
    bool sortAscending,
  ) {
    // 按域名分组排序（对应原项目 groupSourcesByDomain 逻辑 Line 335-339）
    if (state.showSourceHost) {
      return data..sort((a, b) {
        final hostA = _getSourceHost(a.bookSourceUrl);
        final hostB = _getSourceHost(b.bookSourceUrl);
        // "#" 排在最后（对应原项目 compareBy { getSourceHost(it.bookSourceUrl) == "#" }）
        final isHashA = hostA == '#' ? 1 : 0;
        final isHashB = hostB == '#' ? 1 : 0;
        final hashCompare = isHashA.compareTo(isHashB);
        if (hashCompare != 0) return hashCompare;
        // 按域名排序（对应原项目 .thenBy { getSourceHost(it.bookSourceUrl) }）
        final hostCompare = hostA.compareTo(hostB);
        if (hostCompare != 0) return hostCompare;
        // 同一域名内按 lastUpdateTime 降序（对应原项目 .thenByDescending { it.lastUpdateTime }）
        return b.lastUpdateTime.compareTo(a.lastUpdateTime);
      });
    }

    if (sortAscending) {
      switch (sort) {
        case BookSourceSort.weight:
          return data..sort((a, b) => a.weight.compareTo(b.weight));
        case BookSourceSort.name:
          return data
            ..sort((a, b) => a.bookSourceName.cnCompare(b.bookSourceName));
        case BookSourceSort.url:
          return data
            ..sort((a, b) => a.bookSourceUrl.compareTo(b.bookSourceUrl));
        case BookSourceSort.update:
          return data
            ..sort((a, b) => b.lastUpdateTime.compareTo(a.lastUpdateTime));
        case BookSourceSort.respond:
          return data..sort((a, b) => a.respondTime.compareTo(b.respondTime));
        case BookSourceSort.enable:
          return data..sort((a, b) {
            // enabled 为 true 时排在前面（对应原项目 -o1.enabled.compareTo(o2.enabled)）
            var sortNum = -(a.enabled ? 1 : 0).compareTo(b.enabled ? 1 : 0);
            if (sortNum == 0) {
              sortNum = a.bookSourceName.cnCompare(b.bookSourceName);
            }
            return sortNum;
          });
        case BookSourceSort.defaultSort:
          return data;
      }
    } else {
      switch (sort) {
        case BookSourceSort.weight:
          return data..sort((a, b) => b.weight.compareTo(a.weight));
        case BookSourceSort.name:
          return data
            ..sort((a, b) => b.bookSourceName.cnCompare(a.bookSourceName));
        case BookSourceSort.url:
          return data
            ..sort((a, b) => b.bookSourceUrl.compareTo(a.bookSourceUrl));
        case BookSourceSort.update:
          return data
            ..sort((a, b) => a.lastUpdateTime.compareTo(b.lastUpdateTime));
        case BookSourceSort.respond:
          return data..sort((a, b) => b.respondTime.compareTo(a.respondTime));
        case BookSourceSort.enable:
          return data..sort((a, b) {
            // enabled 为 false 时排在前面（对应原项目 o1.enabled.compareTo(o2.enabled)）
            var sortNum = (a.enabled ? 1 : 0).compareTo(b.enabled ? 1 : 0);
            if (sortNum == 0) {
              sortNum = a.bookSourceName.cnCompare(b.bookSourceName);
            }
            return sortNum;
          });
        case BookSourceSort.defaultSort:
          return data.reversed.toList();
      }
    }
  }

  /// 设置搜索关键字并重新订阅（对应原项目 onQueryTextChange Line 698-703）
  void setSearchKey(String key) {
    // 不要置 isLoading：搜索/筛选是**本地 DB 查询**，新数据毫秒级到达。
    // 置 true 会让整页立刻变成全屏转圈——校验完成后自动筛选「失效」时，
    // 用户看到的就是「校验完成 → 页面空白转圈几秒 → 才出结果」。
    // 保持旧列表直到新数据到达，视觉上更接近原项目的即时过滤。
    state = state.copyWith(searchKey: key);
    _subscribeToSources();
  }

  /// 设置检验状态筛选并重新订阅（对应上游 checkStatusFilter）
  void setCheckStatusFilter(String value) {
    state = state.copyWith(checkStatusFilter: value);
    _subscribeToSources();
  }

  /// 置顶书源（对应原项目 topSource）
  Future<void> topSource(List<BookSourcePart> sources) async {
    try {
      // 按 customOrder 排序（对应原项目 sources.sortBy { it.customOrder }）
      final sortedSources = List<BookSourcePart>.from(sources)
        ..sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取当前最小排序号
      final minOrder = await _bookSourceDao.minOrder;

      // 为每个书源分配新的排序号（递减，对应原项目 mapIndexed）。
      // 用批量 upOrder（单事务）而非循环单条更新：
      // 多选置顶几百个源时，逐条是几百次独立事务。
      final ordered = <BookSourcePart>[];
      for (int i = 0; i < sortedSources.length; i++) {
        ordered.add(sortedSources[i].copyWith(customOrder: minOrder - i - 1));
      }
      await _bookSourceDao.upOrder(bookSourcePartsList: ordered);
    } catch (e) {
      AppLog().put('BookSourceManage: 置顶书源失败', error: e);
    }
  }

  /// 置底书源（对应原项目 bottomSource）
  Future<void> bottomSource(List<BookSourcePart> sources) async {
    try {
      // 按 customOrder 排序（对应原项目 sources.sortBy { it.customOrder }）
      final sortedSources = List<BookSourcePart>.from(sources)
        ..sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取当前最大排序号
      final maxOrder = await _bookSourceDao.maxOrder;

      // 为每个书源分配新的排序号（递增，对应原项目 mapIndexed）。
      // 同 topSource：批量单事务，避免逐条造成几百次事务。
      final ordered = <BookSourcePart>[];
      for (int i = 0; i < sortedSources.length; i++) {
        ordered.add(sortedSources[i].copyWith(customOrder: maxOrder + i + 1));
      }
      await _bookSourceDao.upOrder(bookSourcePartsList: ordered);
    } catch (e) {
      AppLog().put('BookSourceManage: 置底书源失败', error: e);
    }
  }

  /// 删除书源（对应原项目 del）
  Future<void> deleteSources(List<BookSourcePart> sources) async {
    try {
      await _bookSourceDao.deleteBookSources(sources);
    } catch (e) {
      AppLog().put('BookSourceManage: 删除书源失败', error: e);
    }
  }

  /// 更新书源（对应原项目 update）
  Future<void> updateSource(BookSource source) async {
    try {
      // 保存前取旧值：影响抓取的规则改动后，上次的校验结果不再可信
      //（对应上游 BookSourceDao.update 里的 checkContent 比对）
      final current = await _bookSourceDao.getBookSource(source.bookSourceUrl);
      await _bookSourceDao.updateBookSource(source);
      if (current != null &&
          !CheckSourceService.isSameCheckContent(current, source)) {
        await CheckSourceService.clearCheckStatus(source.bookSourceUrl);
      }
    } catch (e) {
      AppLog().put('BookSourceManage: 更新书源失败', error: e);
    }
  }

  /// 启用/禁用书源（对应原项目 enable）
  Future<void> enableSources(bool enable, List<BookSourcePart> sources) async {
    try {
      // 批量更新（单事务，避免逐条 await 的 N 次事务开销）
      await _bookSourceDao.enable(
        enable: enable,
        bookSourcesList: sources
            .map((s) => BookSource(bookSourceUrl: s.bookSourceUrl))
            .toList(),
      );
    } catch (e) {
      AppLog().put('BookSourceManage: 启用/禁用书源失败', error: e);
    }
  }

  /// 启用/禁用发现（批量，对应原项目 enableExplore Line 86-90）
  ///
  /// [enable] - true 启用，false 禁用
  /// [sources] - 待操作的书源列表
  Future<void> enableExploreSources(
    bool enable,
    List<BookSourcePart> sources,
  ) async {
    try {
      // 批量更新（单事务，避免逐条 await 的 N 次事务开销）
      await _bookSourceDao.enableExplore(
        enable: enable,
        bookSourcesList: sources
            .map((s) => BookSource(bookSourceUrl: s.bookSourceUrl))
            .toList(),
      );
    } catch (e) {
      AppLog().put('BookSourceManage: 启用/禁用发现失败', error: e);
    }
  }

  /// 批量启用选中书源的发现功能（对应原项目 enableSelectExplore Line 92-96）
  Future<void> enableSelectExplore(List<BookSourcePart> sources) async {
    await enableExploreSources(true, sources);
  }

  /// 批量禁用选中书源的发现功能（对应原项目 disableSelectExplore Line 98-102）
  Future<void> disableSelectExplore(List<BookSourcePart> sources) async {
    await enableExploreSources(false, sources);
  }

  /// 添加到分组（对应原项目 selectionAddToGroups）
  Future<void> addToGroups(List<BookSourcePart> sources, String groups) async {
    try {
      // 先在内存中修改所有源，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      final bookSources = <BookSource>[];
      for (final source in sources) {
        final copy = source.copyWith();
        copy.addGroup(groups);
        bookSources.add(
          BookSource(
            bookSourceUrl: copy.bookSourceUrl,
            bookSourceGroup: copy.bookSourceGroup,
          ),
        );
      }
      await _bookSourceDao.upGroup(bookSourcesList: bookSources);
    } catch (e) {
      AppLog().put('BookSourceManage: 添加到分组失败', error: e);
    }
  }

  /// 从分组移除（对应原项目 selectionRemoveFromGroups）
  Future<void> removeFromGroups(
    List<BookSourcePart> sources,
    String groups,
  ) async {
    try {
      // 先在内存中修改所有源，再批量更新（单事务，避免逐条 await 的 N 次事务开销）
      final bookSources = <BookSource>[];
      for (final source in sources) {
        final copy = source.copyWith();
        copy.removeGroup(groups);
        bookSources.add(
          BookSource(
            bookSourceUrl: copy.bookSourceUrl,
            bookSourceGroup: copy.bookSourceGroup,
          ),
        );
      }
      await _bookSourceDao.upGroup(bookSourcesList: bookSources);
    } catch (e) {
      AppLog().put('BookSourceManage: 从分组移除失败', error: e);
    }
  }

  /// 设置书源选择状态（设置语义，非 toggle）
  ///
  /// 用于 DragSelectReorderableListView 的区间多选回调：
  /// `_notifySelectRangeChange` 的增量算法依赖"设置为指定状态"的契约，
  /// 而非"切换"。使用 toggle 语义会导致已选项被错误取消，进而触发
  /// 更多次的 onSelectChange 调用，加剧 setState 风暴。
  ///
  /// 对齐 txt_toc_rule_view_model.dart 的 `selectRule(rule, selected)` 实现。
  void setSourceSelection(BookSourcePart source, bool selected) {
    final url = source.bookSourceUrl;
    final contains = state.selectedSourceUrls.contains(url);
    // 拖拽经过已选源时最常见；这里先返回，避免每次都复制 3923 项列表。
    if (contains == selected) return;

    final selectedSources = List<BookSourcePart>.from(state.selectedSources);
    if (selected) {
      selectedSources.add(source);
    } else {
      selectedSources.removeWhere((s) => s.bookSourceUrl == url);
    }
    state = state.copyWith(selectedSources: selectedSources);
  }

  /// 全选当前可见列表（对应上游 adapter.selectAll）。
  ///
  /// 上游只在 getItems()（当前筛选下的可见项）上追加选择，跨筛选隐藏的
  /// 已选项必须保留；不能直接把 selectedSources 重建为 state.sources。
  void selectAllSources() {
    final next = List<BookSourcePart>.from(state.selectedSources);
    final known = next.map((s) => s.bookSourceUrl).toSet();
    for (final source in state.sources) {
      if (known.add(source.bookSourceUrl)) {
        next.add(source);
      }
    }
    state = state.copyWith(selectedSources: next);
  }

  /// 反选当前可见列表（对应上游 adapter.revertSelection）。
  ///
  /// 只切换可见项：可见已选移除，可见未选加入，隐藏项保持原状态。
  void revertSelection() {
    final visibleUrls = state.sources.map((s) => s.bookSourceUrl).toSet();
    final visibleSelectedUrls = state.sources
        .where((s) => state.selectedSourceUrls.contains(s.bookSourceUrl))
        .map((s) => s.bookSourceUrl)
        .toSet();
    final next = state.selectedSources
        .where((s) => !visibleUrls.contains(s.bookSourceUrl))
        .toList();
    for (final source in state.sources) {
      if (!visibleSelectedUrls.contains(source.bookSourceUrl)) {
        next.add(source);
      }
    }
    state = state.copyWith(selectedSources: next);
  }

  /// 仅移除被删除书源的选择，保留其它跨筛选隐藏项（对应上游删后刷新 selection）。
  void removeSourcesFromSelection(List<BookSourcePart> sources) {
    if (sources.isEmpty) return;
    final removed = sources.map((s) => s.bookSourceUrl).toSet();
    state = state.copyWith(
      selectedSources: state.selectedSources
          .where((s) => !removed.contains(s.bookSourceUrl))
          .toList(),
    );
  }

  /// 清空全部选择（仅用于明确的“清空选择”入口）
  void clearSourceSelection() {
    state = state.copyWith(selectedSources: []);
  }

  // ==================== 分组管理方法（对应原项目 GroupManageDialog）====================

  /// 添加分组（对应原项目 viewModel.addGroup Line 251-258）
  /// 只为无分组书源添加分组（对应原项目 appDb.bookSourceDao.noGroup）
  Future<void> addGroup(String groupName) async {
    try {
      // 获取无分组的书源（对应原项目 val sources = appDb.bookSourceDao.noGroup）
      final noGroupSources = await _bookSourceDao.noGroup;

      for (final source in noGroupSources) {
        source.bookSourceGroup = groupName;
        await _bookSourceDao.upGroup(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: source.bookSourceGroup,
        );
      }
    } catch (e) {
      AppLog().put('BookSourceManage: 添加分组失败', error: e);
    }
  }

  /// 删除分组（对应上游 delGroup）
  ///
  /// DAO 的 `getByGroup(group)` 是 LIKE 粗筛，仍须用 renameGroupExact
  /// 精确校验每个成员，避免误改「科幻小说」等非完整匹配项。
  Future<void> delGroup(String groupName) async {
    try {
      final groupSources = await _bookSourceDao.getByGroup(groupName);
      for (final source in groupSources) {
        final updated = renameGroupExact(
          source.bookSourceGroup,
          groupName,
          null,
          AppPattern.splitGroupRegex,
        );
        if (updated == source.bookSourceGroup) continue;
        source.bookSourceGroup = updated;
        await _bookSourceDao.upGroup(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: source.bookSourceGroup,
        );
      }
    } catch (e) {
      AppLog().put('BookSourceManage: 删除分组失败', error: e);
    }
  }

  /// 重命名分组（对应上游 upGroup / renameGroupExact）
  Future<void> upGroup(String oldGroupName, String? newGroupName) async {
    try {
      final groupSources = await _bookSourceDao.getByGroup(oldGroupName);
      for (final source in groupSources) {
        final updated = renameGroupExact(
          source.bookSourceGroup,
          oldGroupName,
          newGroupName,
          AppPattern.splitGroupRegex,
        );
        if (updated == null || updated == source.bookSourceGroup) continue;
        source.bookSourceGroup = updated;
        await _bookSourceDao.upGroup(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: source.bookSourceGroup,
        );
      }
    } catch (e) {
      AppLog().put('BookSourceManage: 重命名分组失败', error: e);
    }
  }

  // ==================== 排序方法（对应原项目 BookSourceActivity sort）====================

  /// 设置排序方式（对应原项目 Line 191-231）
  void setSortType(BookSourceSort sortType) {
    state = state.copyWith(sortType: sortType);
    // 重新订阅以应用排序
    _subscribeToSources();
  }

  /// 切换排序方向（对应原项目 Line 185-189）
  void toggleSortAscending() {
    state = state.copyWith(sortAscending: !state.sortAscending);
    // 重新订阅以应用排序
    _subscribeToSources();
  }

  /// 设置是否显示主机名（对应原项目 groupSourcesByDomain）
  void setShowSourceHost(bool showSourceHost) {
    state = state.copyWith(showSourceHost: showSourceHost);
    // 重新订阅以应用域名分组排序
    _subscribeToSources();
  }

  /// 拖动中只做内存换位（对应原项目 adapter.swapItem）。
  ///
  /// 不写库、不做 4000 行的批量 UPDATE，保证排序跟手。
  void previewOrder(List<BookSourcePart> items) {
    if (items.isEmpty || items.length != state.sources.length) return;
    var same = true;
    for (var i = 0; i < items.length; i++) {
      if (items[i].bookSourceUrl != state.sources[i].bookSourceUrl) {
        same = false;
        break;
      }
    }
    if (same) return;
    _isReordering = true;
    state = state.copyWith(sources: List<BookSourcePart>.from(items));
  }

  /// 松手后一次写入 customOrder（对应上游 ViewModel.move）。
  ///
  /// 不能把 state.sources（可能经过搜索/筛选/降序反转）直接写成 customOrder：
  /// 那会把隐藏项挤掉或把降序写进 DB。这里在 DB 顺序的 allPart 上做一次
  /// moveRelativeTo 等价操作，再整体写回 0..n-1。
  Future<void> persistOrder() async {
    if (!_isReordering) return;
    final movedUrl = _pendingMoveUrl;
    final targetUrl = _pendingTargetUrl;
    final after = _pendingMoveAfter;
    _pendingMoveUrl = null;
    _pendingTargetUrl = null;
    try {
      final dbOrder = List<BookSourcePart>.from(await _bookSourceDao.allPart);
      if (movedUrl != null && targetUrl != null && movedUrl != targetUrl) {
        final fromIndex = dbOrder.indexWhere(
          (s) => s.bookSourceUrl == movedUrl,
        );
        if (fromIndex >= 0) {
          final moved = dbOrder.removeAt(fromIndex);
          var insertAt = dbOrder.indexWhere(
            (s) => s.bookSourceUrl == targetUrl,
          );
          if (insertAt < 0) {
            // 目标不在库里（极端并发删除）：按原样插回，不破坏其它顺序。
            insertAt = fromIndex;
          } else if (after) {
            insertAt++;
          }
          dbOrder.insert(insertAt, moved);
        }
      }
      final orderedItems = <BookSourcePart>[];
      for (var i = 0; i < dbOrder.length; i++) {
        orderedItems.add(dbOrder[i].copyWith(customOrder: i));
      }
      await _bookSourceDao.upOrder(bookSourcePartsList: orderedItems);
      // 内存列表按当前可见排序重建，降序仍显示降序，不因落库顺序跳变。
      state = state.copyWith(
        sources: _sortSources(
          List<BookSourcePart>.from(orderedItems),
          state.sortType,
          state.sortAscending,
        ),
      );
    } catch (e) {
      AppLog().put('BookSourceManage: 更新排序失败', error: e);
    } finally {
      _isReordering = false;
    }
  }

  /// 更新拖拽排序后的 customOrder（对应原项目 upOrder Line 61-66）
  ///
  /// [items] 拖拽排序后的完整列表
  Future<void> upOrder(List<BookSourcePart> items) async {
    if (items.isEmpty) return;

    // 顺序没变就不写库（对应原项目 move 里的
    // `if (reordered == current) return@runInTransaction`）：
    // 拖到原位松手会走到这里，避免一次无意义的全量更新
    //（书源多时那是一次几百行的批量写）。
    if (items.length == state.sources.length) {
      var same = true;
      for (var i = 0; i < items.length; i++) {
        if (items[i].bookSourceUrl != state.sources[i].bookSourceUrl) {
          same = false;
          break;
        }
      }
      if (same) return;
    }

    try {
      // 对应原项目 BookSourceAdapter.onClearView 的逻辑
      // 拖拽后更新所有项的 customOrder
      // 优化：直接使用 bookSourcePartsList 批量更新 customOrder 字段
      // （单事务 + 仅 UPDATE customOrder 列，避免 N 次顺序查询加载完整 BookSource 实体）

      // 抑制 DB 流触发的全量重载，避免大量书源时 UI 卡死
      // upOrder 已直接更新 state.sources，DB 流刷新是冗余的
      _isReordering = true;
      try {
        // 更新 customOrder（创建新对象避免原地修改 state 中的对象引用）
        final orderedItems = <BookSourcePart>[];
        for (int i = 0; i < items.length; i++) {
          // customOrder 始终写非负的 index（对齐原项目 move：
          // `reordered.mapIndexed { index, source -> source.copy(customOrder = index) }`）。
          // 此前降序时写 -i，会让 DB 里出现负 customOrder——
          // 其它按 custom_order 排序的查询（分组、搜索）会因此错位。
          // 降序只应在内存排序层处理，不落库。
          final order = i;
          // 创建新 BookSourcePart 副本，避免修改 state.sources 中的原始对象
          orderedItems.add(items[i].copyWith(customOrder: order));
        }

        // 直接更新 state，使 UI 立即反映新顺序（无需等待 DB 流刷新）
        state = state.copyWith(sources: orderedItems);

        // 批量写入 DB（单事务 + 仅 UPDATE customOrder 列）
        await _bookSourceDao.upOrder(bookSourcePartsList: orderedItems);
      } finally {
        // 重置标志，允许后续 DB 流更新
        _isReordering = false;
      }
    } catch (e) {
      AppLog().put('BookSourceManage: 更新排序失败', error: e);
    }
  }

  /// 区间选择（对应原项目 adapter.checkSelectedInterval Line 276-293）
  void checkSelectedInterval() {
    if (state.selectedSources.isEmpty) return;

    // 找到选中项的最小和最大索引
    int minIndex = state.sources.length;
    int maxIndex = -1;

    for (int i = 0; i < state.sources.length; i++) {
      if (state.selectedSourceUrls.contains(state.sources[i].bookSourceUrl)) {
        if (i < minIndex) minIndex = i;
        if (i > maxIndex) maxIndex = i;
      }
    }

    if (minIndex > maxIndex) return;

    // 选中区间内所有项
    final newSelected = List<BookSourcePart>.from(state.selectedSources);
    for (int i = minIndex; i <= maxIndex; i++) {
      final source = state.sources[i];
      if (!newSelected.contains(source)) {
        newSelected.add(source);
      }
    }
    state = state.copyWith(selectedSources: newSelected);
  }

  /// 保存选中书源到临时文件（对应上游 saveToFile）。
  ///
  /// 上游导出的是 `adapter.selection`——当前可见且被选中的项，按可见顺序。
  /// 这里用 `visibleSelectedSources` 对齐；隐藏的跨筛选选中项不导出，
  /// 也不再按“选中比例”回退到导出整个搜索结果。
  ///
  /// 返回保存的文件路径，失败返回 null
  Future<String?> saveSelectedToFile() async {
    try {
      final visibleSelected = state.visibleSelectedSources;
      if (visibleSelected.isEmpty) return null;

      // 一次 IN 查询取回完整实体，再按可见顺序组装，避免 N 次单行查询。
      final byUrl = {
        for (final source
            in await _bookSourceDao.getBookSources(
              visibleSelected.map((s) => s.bookSourceUrl).toList(),
            ))
        source.bookSourceUrl: source,
      };
      final sourcesToExport = <BookSource>[];
      for (final part in visibleSelected) {
        final full = byUrl[part.bookSourceUrl];
        if (full != null) sourcesToExport.add(full);
      }
      if (sourcesToExport.isEmpty) return null;

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/shareBookSource.json');
      if (await file.exists()) {
        await file.delete();
      }
      final jsonString = const JsonEncoder.withIndent('  ')
          .convert(sourcesToExport.map((source) => source.toJson()).toList());
      await file.writeAsString(jsonString);

      return file.path;
    } catch (e) {
      AppLog().put('BookSourceManage: 保存书源到文件失败', error: e);
      return null;
    }
  }
}
