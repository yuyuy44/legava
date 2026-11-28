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
import 'package:legava/utils/string_extensions.dart'; // cnCompare（中文拼音排序）
import 'package:legava/utils/java_hash_set.dart'; // javaHashSetOrder（对齐 toHashSet 顺序）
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
  final bool isMultiSelectMode; // 是否处于多选模式
  final List<String> groups; // 动态分组列表（对应原项目 groups）

  /// 书架使用数量（url -> 数量，对应上游 bookshelfCounts）
  final Map<String, int> bookshelfCounts;

  /// 检验状态（url -> 'passed' | 'failed'，对应上游 showSourceCheckStatus）
  final Map<String, String> checkStatuses;

  /// 是否可拖拽（对应原项目 itemTouchCallback.isCanDrag）
  /// 仅在手动排序且非按域名分组时可用
  bool get isDragEnabled =>
      sortType == BookSourceSort.defaultSort && !showSourceHost;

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
    this.isMultiSelectMode = false,
    this.groups = const [],
    this.bookshelfCounts = const {},
    this.checkStatuses = const {},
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
    bool? isMultiSelectMode,
    List<String>? groups,
    Map<String, int>? bookshelfCounts,
    Map<String, String>? checkStatuses,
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
      isMultiSelectMode: isMultiSelectMode ?? this.isMultiSelectMode,
      groups: groups ?? this.groups,
      bookshelfCounts: bookshelfCounts ?? this.bookshelfCounts,
      checkStatuses: checkStatuses ?? this.checkStatuses,
    );
  }
}

/// 特殊搜索关键字常量（对应原项目 strings.xml 中的 R.string.enabled 等）
class BookSourceSearchKey {
  static final String enabled = AppI18n.t('enabled');
  static final String disabled = AppI18n.t('disabled');
  static final String needLogin = AppI18n.t('need_login');
  static final String noGroup = AppI18n.t('no_group');
  static final String enabledExplore = AppI18n.t('enabled_explore');
  static final String disabledExplore = AppI18n.t('disabled_explore');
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

  @override
  BookSourceManageState build() {
    // 初始化逻辑原本在构造函数里；Notifier 在 build() 期间不允许读写 state，
    // 因此延迟到下一个 microtask 执行（时序上仍在首帧之前）
    unawaited(Future.microtask(() {
      _subscribeToSources();
      _subscribeToGroups();
      unawaited(_loadBookshelfCounts());
      unawaited(_loadCheckStatuses());
      // 修复历史脏数据：文案补齐前校验把 i18n key 写进了分组名，
      // 导致「从分组移除」按文案匹配不到。改完由 stream 自动刷新列表。
      unawaited(CheckSourceService.migrateLegacyCheckGroups());
    }));

    ref.onDispose(() {
      unawaited(_sourceSubscription?.cancel());
      unawaited(_groupsSubscription?.cancel());
      _cancelBookshelfCountListener?.call();
    });
    return const BookSourceManageState();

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
        state = state.copyWith(groups: groups);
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

    _sourceSubscription = stream.map((data) {
      _hostMap.clear(); // 对应原项目 hostMap.clear()
      return _sortSources(data, state.sortType, state.sortAscending);
    }).listen(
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
        // 检验状态随列表就绪后加载（对应上游 showSourceCheckStatus）
        unawaited(_loadCheckStatuses());
      },
      onError: (e) {
        if (!ref.mounted) return;
        state = state.copyWith(isLoading: false, error: I18nFmt.loadBookSourceFailedArg(e));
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

    return _bookSourceDao.flowSearch(searchKey);
  }

  /// 获取书源主机名（对应原项目 BookSourceActivity.getSourceHost Line 692-696）
  /// 使用缓存避免重复解析
  String _getSourceHost(String url) {
    return _hostMap.putIfAbsent(url, () {
      return NetworkUtils.getSubDomainOrNull(url) ?? '#';
    });
  }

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
          return data
            ..sort((a, b) => a.respondTime.compareTo(b.respondTime));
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
          return data
            ..sort((a, b) => b.respondTime.compareTo(a.respondTime));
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

  /// 重新加载书源列表（公共方法，用于外部调用）
  void reloadSources() {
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
      final current = await _bookSourceDao.getBookSource(
        source.bookSourceUrl,
      );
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

  /// 启用选中的书源
  Future<void> enableSelection(List<BookSourcePart> sources) async {
    await enableSources(true, sources);
  }

  /// 禁用选中的书源
  Future<void> disableSelection(List<BookSourcePart> sources) async {
    await enableSources(false, sources);
  }

  /// 启用/禁用发现（对应原项目 enableExplore Line 86-90）
  ///
  /// 支持单个书源操作：
  /// - 单个启用：enableExplore(true, source)
  /// - 单个禁用：enableExplore(false, source)
  Future<void> enableExplore(bool enable, BookSourcePart source) async {
    try {
      await _bookSourceDao.enableExplore(
        bookSourceUrl: source.bookSourceUrl,
        enable: enable,
      );
    } catch (e) {
      AppLog().put('BookSourceManage: 启用/禁用发现失败', error: e);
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
        bookSources.add(BookSource(
          bookSourceUrl: copy.bookSourceUrl,
          bookSourceGroup: copy.bookSourceGroup,
        ));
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
        bookSources.add(BookSource(
          bookSourceUrl: copy.bookSourceUrl,
          bookSourceGroup: copy.bookSourceGroup,
        ));
      }
      await _bookSourceDao.upGroup(bookSourcesList: bookSources);
    } catch (e) {
      AppLog().put('BookSourceManage: 从分组移除失败', error: e);
    }
  }

  /// 导出书源到文件（对应原项目 saveToFile）
  Future<String?> exportToFile(List<BookSource> sources) async {
    try {
      final jsonList = sources.map((source) => source.toJson()).toList();
      final jsonString = const JsonEncoder.withIndent('  ').convert(jsonList);
      return jsonString;
    } catch (e) {
      AppLog().put('BookSourceManage: 导出书源失败', error: e);
      return null;
    }
  }

  /// 选择/取消选择书源
  void toggleSourceSelection(BookSourcePart source) {
    final selectedSources = List<BookSourcePart>.from(state.selectedSources);
    final url = source.bookSourceUrl;

    if (state.selectedSourceUrls.contains(url)) {
      selectedSources.removeWhere((s) => s.bookSourceUrl == url);
    } else {
      selectedSources.add(source);
    }

    state = state.copyWith(selectedSources: selectedSources);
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

  /// 全选/取消全选
  void selectAllSources() {
    final visibleSelected = state.sources
        .where((s) => state.selectedSourceUrls.contains(s.bookSourceUrl))
        .length;
    if (visibleSelected == state.sources.length && visibleSelected > 0) {
      state = state.copyWith(selectedSources: []);
    } else {
      state = state.copyWith(selectedSources: List.from(state.sources));
    }
  }

  /// 进入多选模式（对应原项目 DragSelectTouchHelper.activeSlideSelect）
  void enterMultiSelectMode(BookSourcePart source) {
    final selectedSources = [source];
    state = state.copyWith(
      selectedSources: selectedSources,
      isMultiSelectMode: true,
    );
  }

  /// 退出多选模式
  void exitMultiSelectMode() {
    state = state.copyWith(selectedSources: [], isMultiSelectMode: false);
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

  /// 删除分组（对应原项目 viewModel.delGroup Line 276-286）
  /// 只查询该分组书源（对应原项目 appDb.bookSourceDao.getByGroup(group)）
  Future<void> delGroup(String groupName) async {
    try {
      // 只获取该分组的书源（对应原项目 val sources = appDb.bookSourceDao.getByGroup(group)）
      final groupSources = await _bookSourceDao.getByGroup(groupName);

      for (final source in groupSources) {
        source.removeGroup(groupName);
        await _bookSourceDao.upGroup(
          bookSourceUrl: source.bookSourceUrl,
          bookSourceGroup: source.bookSourceGroup,
        );
      }
    } catch (e) {
      AppLog().put('BookSourceManage: 删除分组失败', error: e);
    }
  }

  /// 重命名分组（对应原项目 viewModel.upGroup Line 261-273）
  /// 只查询该分组书源（对应原项目 appDb.bookSourceDao.getByGroup(oldGroup)）
  ///
  /// 原项目：
  /// ```kotlin
  /// source.bookSourceGroup?.splitNotBlank(",")?.toHashSet()?.let {
  ///     it.remove(oldGroup)
  ///     if (!newGroup.isNullOrEmpty())
  ///         it.add(newGroup)
  ///     source.bookSourceGroup = TextUtils.join(",", it)
  /// }
  /// ```
  /// 四点要对齐：① 分隔符是**单个逗号** `splitNotBlank(",")`，不是实体的
  /// `AppPattern.splitGroupRegex`（原项目这两处本来就不一致）；
  /// ② `splitNotBlank` 会 trim（改前的 `where(trim().isNotEmpty)` 只判空不留 trim）；
  /// ③ 顺序是 `toHashSet()` 的桶序（改前 `.toSet()` 是插入序），会写回字段；
  /// ④ 整块在 `?.let {}` 内——`bookSourceGroup` 为 null 时**不动**
  /// （改前 `?? {}` 会把 null 变成新分组名），且 `newGroup` 为空时**仍然移除**
  /// （改前直接 return，重命名成空串时变成无操作）。
  Future<void> upGroup(String oldGroupName, String? newGroupName) async {
    try {
      // 只获取该分组的书源（对应原项目 val sources = appDb.bookSourceDao.getByGroup(oldGroup)）
      final groupSources = await _bookSourceDao.getByGroup(oldGroupName);

      for (final source in groupSources) {
        final current = source.bookSourceGroup;
        if (current == null) continue;
        final parts = current.splitNotBlank(',');
        // 原项目：splitNotBlank(",").toHashSet() 之后才 remove / add
        final set = JavaHashSet(javaMapCapacity(parts.length));
        set.addAll(parts);
        set.remove(oldGroupName);
        if (newGroupName != null && newGroupName.isNotEmpty) {
          set.add(newGroupName);
        }
        // TextUtils.join 对空集返回空串，不是 null
        source.bookSourceGroup = set.toList().join(',');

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

  /// 松手后一次写入 customOrder（对应原项目 onClearView）。
  Future<void> persistOrder() async {
    if (!_isReordering) return;
    try {
      final orderedItems = <BookSourcePart>[];
      for (var i = 0; i < state.sources.length; i++) {
        orderedItems.add(state.sources[i].copyWith(customOrder: i));
      }
      state = state.copyWith(sources: orderedItems);
      await _bookSourceDao.upOrder(bookSourcePartsList: orderedItems);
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

  /// 反选（对应原项目 adapter.revertSelection Line 264-274）
  void revertSelection() {
    final newSelected = <BookSourcePart>[];
    for (final source in state.sources) {
      if (!state.selectedSourceUrls.contains(source.bookSourceUrl)) {
        newSelected.add(source);
      }
    }
    state = state.copyWith(selectedSources: newSelected);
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

  /// 保存选中书源到临时文件（对应原项目 saveToFile Line 126-165）
  ///
  /// 返回保存的文件路径，失败返回 null
  Future<String?> saveSelectedToFile() async {
    try {
      final selectedSources = state.selectedSources;
      if (selectedSources.isEmpty) return null;

      // 计算选中比例（对应原项目 selectedRate）
      final selectedRate =
          selectedSources.length / state.sources.length;

      List<BookSource> sourcesToExport;
      if (selectedRate == 1.0) {
        // 全选时导出当前搜索结果对应的全部书源
        sourcesToExport = await _getBookSourcesForExport();
      } else if (selectedRate < 0.3) {
        // 选中较少时，逐个获取完整书源
        sourcesToExport = [];
        for (final part in selectedSources) {
          final full = await _bookSourceDao.getBookSource(
            part.bookSourceUrl,
          );
          if (full != null) sourcesToExport.add(full);
        }
      } else {
        // 选中较多时，从全部书源中过滤
        final keys = selectedSources
            .map((s) => s.bookSourceUrl)
            .toSet();
        final allSources = await _getBookSourcesForExport();
        sourcesToExport =
            allSources.where((s) => keys.contains(s.bookSourceUrl)).toList();
      }

      // 写入临时文件（对应原项目 saveToFile Line 127-138）
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/shareBookSource.json');
      if (await file.exists()) {
        await file.delete();
      }
      final jsonList =
          sourcesToExport.map((source) => source.toJson()).toList();
      final jsonString =
          const JsonEncoder.withIndent('  ').convert(jsonList);
      await file.writeAsString(jsonString);

      return file.path;
    } catch (e) {
      AppLog().put('BookSourceManage: 保存书源到文件失败', error: e);
      return null;
    }
  }

  /// 获取当前搜索/排序条件下的全部书源（对应原项目 getBookSources Line 167-249）
  Future<List<BookSource>> _getBookSourcesForExport() async {
    final searchKey = state.searchKey;
    List<BookSource> data;

    if (searchKey.isEmpty) {
      data = await _bookSourceDao.all;
    } else if (searchKey == BookSourceSearchKey.enabled) {
      data = await _bookSourceDao.allEnabled;
    } else if (searchKey == BookSourceSearchKey.disabled) {
      data = await _bookSourceDao.allDisabled;
    } else if (searchKey == BookSourceSearchKey.needLogin) {
      data = await _bookSourceDao.allLogin;
    } else if (searchKey == BookSourceSearchKey.noGroup) {
      data = await _bookSourceDao.allNoGroup;
    } else if (searchKey == BookSourceSearchKey.enabledExplore) {
      data = await _bookSourceDao.allEnabledExplore;
    } else if (searchKey == BookSourceSearchKey.disabledExplore) {
      data = await _bookSourceDao.allDisabledExplore;
    } else if (searchKey.startsWith(BookSourceSearchKey.groupPrefix)) {
      final key =
          searchKey.substring(BookSourceSearchKey.groupPrefix.length);
      data = await _bookSourceDao.groupSearch(key);
    } else {
      data = await _bookSourceDao.search(searchKey);
    }

    // 排序（对应原项目排序逻辑）
    return _sortBookSources(data, state.sortType, state.sortAscending);
  }

  /// 排序完整书源列表（用于导出）
  List<BookSource> _sortBookSources(
    List<BookSource> data,
    BookSourceSort sort,
    bool sortAscending,
  ) {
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
          return data
            ..sort((a, b) => a.respondTime.compareTo(b.respondTime));
        case BookSourceSort.enable:
          return data..sort((a, b) {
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
          return data
            ..sort((a, b) => b.respondTime.compareTo(a.respondTime));
        case BookSourceSort.enable:
          return data..sort((a, b) {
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

  /// 导出书源 JSON 字符串（用于分享/导出到文件）
  Future<String?> exportSelectedAsJson() async {
    try {
      final filePath = await saveSelectedToFile();
      if (filePath == null) return null;
      final file = File(filePath);
      return await file.readAsString();
    } catch (e) {
      AppLog().put('BookSourceManage: 导出书源JSON失败', error: e);
      return null;
    }
  }
}


