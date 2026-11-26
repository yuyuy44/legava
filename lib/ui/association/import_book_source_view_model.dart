/// 导入书源 Notifier - 对应原项目 ImportBookSourceViewModel
///
/// 功能：
/// - 从 JSON/URL 导入书源
/// - 对比现有书源（新增/更新）
/// - 批量选择/取消选择
/// - 导入到数据库
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:legava/constants/app_pattern.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/string_extensions.dart';
import 'package:legava/view_models/read_book.dart'; // readBookProvider

import '../../data/app_database.dart';
import '../../constants/app_log.dart'; // AppLog
import '../../data/entities/book_source.dart';
import '../../data/entities/book_source_part.dart';
import '../../data/entities/replace_rule.dart';
import '../../helpers/config/app_config.dart';
import '../../models/source_import_candidate.dart';
import '../../services/check_source_service.dart'; // 清掉被覆盖书源的校验状态
import '../../utils/json_extensions.dart'; // JsonExtensions
import 'association_import_helper.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_book_source_view_model.g.dart';

/// 书源状态
enum SourceStatus {
  newSource, // 新书源
  updateSource, // 需要更新
  unchanged, // 无变化
}

/// 书源项（包含选择状态）
class BookSourceAdapter {
  /// 原始书源（未经替换规则处理）
  final BookSource source;
  final BookSourcePart? existingSource;
  final SourceStatus status;
  bool isSelected;

  /// 替换候选（含原始/替换后 JSON 与错误）
  ///
  /// 对应原项目 `BookSourceImportCandidate`。关闭「使用替换」时仍保留，
  /// 以便对话框随时切换并展示差异。
  final BookSourceImportCandidate candidate;

  BookSourceAdapter({
    required this.source,
    this.existingSource,
    required this.status,
    this.isSelected = true,
    BookSourceImportCandidate? candidate,
  }) : candidate =
           candidate ??
           BookSourceImportCandidate(
             original: source,
             originalJson: '',
             replaced: source,
           );

  bool get isNew => status == SourceStatus.newSource;
  bool get isUpdate => status == SourceStatus.updateSource;

  /// 按开关取最终要导入的书源
  BookSource sourceFor({required bool useReplacement}) =>
      candidate.source(useReplacement: useReplacement);

  /// 该源是否允许导入（替换失败时禁止）
  bool canImport({required bool useReplacement}) =>
      candidate.canImport(useReplacement: useReplacement);

  String? get replacedJson => candidate.replacedJson;

  /// 原始 JSON（`candidate.originalJson` 本身非空，这里保持非空类型）
  String get originalJson => candidate.originalJson;
  String? get replacementError => candidate.replacementError;
  List<int> get effectiveRuleIds => candidate.effectiveRuleIds;
}

/// 导入书源状态
class ImportBookSourceState {
  final List<BookSourceAdapter> sources;
  final String? error;
  final bool isLoading;
  final int successCount;

  /// 预览搜索关键字（对应上游导入预览按名称/地址/分组/注释筛选）
  final String searchKey;

  /// 是否对导入的书源应用替换规则（对应原项目 importReplaceSource）
  final bool useSourceReplacement;

  const ImportBookSourceState({
    this.sources = const [],
    this.error,
    this.isLoading = false,
    this.successCount = 0,
    this.searchKey = '',
    this.useSourceReplacement = false,
  });

  ImportBookSourceState copyWith({
    List<BookSourceAdapter>? sources,
    String? error,
    bool? isLoading,
    int? successCount,
    String? searchKey,
    bool? useSourceReplacement,
  }) {
    return ImportBookSourceState(
      sources: sources ?? this.sources,
      error: error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
      searchKey: searchKey ?? this.searchKey,
      useSourceReplacement: useSourceReplacement ?? this.useSourceReplacement,
    );
  }

  /// 是否全选
  bool get isSelectAll {
    return sources.every((item) => item.isSelected);
  }

  /// 是否全选新书源
  bool get isSelectAllNew {
    return sources.where((item) => item.isNew).every((item) => item.isSelected);
  }

  /// 是否全选需更新的书源
  bool get isSelectAllUpdate {
    return sources
        .where((item) => item.isUpdate)
        .every((item) => item.isSelected);
  }

  /// 选中数量
  int get selectCount {
    return sources.where((item) => item.isSelected).length;
  }

  /// 当前显示的书源项（按搜索关键字过滤，选择状态保留）
  List<BookSourceAdapter> get visibleSources {
    final key = searchKey.trim().toLowerCase();
    if (key.isEmpty) return sources;

    // 上游 SourceImportFilter.matchesSourceImportSearch：group: 前缀精确
    // 匹配某个分组名（按 ,;，； 拆分），不是整串包含。
    if (key.startsWith('group:')) {
      final wanted = key.substring(6).trim();
      return sources.where((item) {
        final group = item.source.bookSourceGroup ?? '';
        return group
            .splitNotBlankRegex(AppPattern.splitGroupRegex.pattern)
            .any((g) => g.trim().toLowerCase() == wanted);
      }).toList();
    }

    return sources.where((item) {
      final source = item.source;
      return source.bookSourceName.toLowerCase().contains(key) ||
          source.bookSourceUrl.toLowerCase().contains(key) ||
          (source.bookSourceGroup ?? '').toLowerCase().contains(key) ||
          (source.bookSourceComment ?? '').toLowerCase().contains(key);
    }).toList();
  }
}

/// 导入书源 Notifier
@Riverpod(keepAlive: true)
class ImportBookSourceViewModel extends _$ImportBookSourceViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ImportBookSourceState build() => const ImportBookSourceState();

  String? groupName;

  /// 是否把导入的书源加入分组
  ///
  /// 初值取「记住上次分组」开启时的上次勾选状态（对应上游
  /// `isAddGroup = importRememberGroup && importLastGroupAdd`）。
  bool isAddGroup =
      AppConfig.instance.importRememberGroup &&
      AppConfig.instance.importLastGroupAdd;

  /// 设置预览搜索关键字（对应上游导入预览筛选）
  void setSearchKey(String key) {
    state = state.copyWith(searchKey: key);
  }

  /// 恢复上次自定义分组（对应上游"记住上次分组"，默认关闭）
  ///
  /// 开启时恢复上次分组名；关闭时清空（对应上游关闭后清空上次自定义分组）。
  void restoreLastGroup() {
    if (AppConfig.instance.importRememberGroup) {
      final last = AppConfig.instance.importLastGroup;
      groupName = last.isEmpty ? null : last;
    } else {
      groupName = null;
    }
    isAddGroup = false;
  }

  /// 保存当前自定义分组（开启"记住上次分组"时）
  void saveLastGroup() {
    if (!AppConfig.instance.importRememberGroup) return;
    final name = groupName?.trim() ?? '';
    AppConfig.instance.importLastGroup = name;
    // 「加入分组」的勾选状态一并记住（对应上游 importLastGroupAdd）
    AppConfig.instance.importLastGroupAdd = isAddGroup;
  }

  /// 导入书源（从 JSON 字符串/URL/URI）
  ///
  /// 对应原项目: ImportBookSourceViewModel.importSource() L131-187
  /// 重新导入本书书源的书源 URL（对应上游 reimportSourceUrl）
  String? _reimportBookUrl;
  String? _reimportSourceUrl;

  Future<void> importSource(
    String text, {
    String? reimportBookUrl,
    String? reimportSourceUrl,
  }) async {
    _reimportBookUrl = reimportBookUrl;
    _reimportSourceUrl = reimportSourceUrl;
    // 恢复/清空上次自定义分组（对应上游"记住上次分组"）
    restoreLastGroup();
    state = state.copyWith(
      isLoading: true,
      // 沿用上次的「使用替换」选择（对应原项目 AppConfig.importReplaceSource）
      useSourceReplacement: AppConfig.instance.importReplaceSource,
    );

    try {
      final trimmedText = AssociationImportHelper.normalizeInput(text);
      final allSources = <BookSource>[];

      // 判断输入类型并处理，顺序与原项目一致：
      // JSON对象 → JSON数组 → URL → URI
      if (_isJsonObject(trimmedText)) {
        // JSON 对象 - 先尝试 sourceUrls，再尝试单个书源
        // 对应原项目 L134-150: 使用 JsonPath $.sourceUrls 提取 URL 列表
        final sourceUrls = await _tryExtractSourceUrls(trimmedText);
        if (sourceUrls != null && sourceUrls.isNotEmpty) {
          // 从 sourceUrls 列表中的每个 URL 导入
          for (final url in sourceUrls) {
            try {
              final jsonText = await AssociationImportHelper.importFromUrl(url);
              allSources.addAll(await _parseJsonToSources(jsonText));
            } catch (_) {
              // 单个 URL 导入失败不影响其他
            }
          }
        } else {
          // 尝试解析为单个书源
          allSources.addAll(await _parseJsonToSources(trimmedText));
        }
      } else if (AssociationImportHelper.isAbsUrl(trimmedText)) {
        // URL 导入
        final jsonText = await AssociationImportHelper.importFromUrl(
          trimmedText,
        );
        allSources.addAll(await _parseJsonToSources(jsonText));
      } else if (AssociationImportHelper.isUri(trimmedText)) {
        // URI/文件导入
        final jsonText = await AssociationImportHelper.importFromUri(
          trimmedText,
        );
        allSources.addAll(await _parseJsonToSources(jsonText));
      } else {
        // 直接 JSON 字符串（数组等）
        allSources.addAll(await _parseJsonToSources(trimmedText));
      }

      if (allSources.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_valid_book_source'),
        );
        return;
      }

      // 对比现有书源
      await _comparisonSource(allSources);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 判断文本是否为 JSON 对象
  ///
  /// 对应原项目: StringUtils.isJsonObject()
  bool _isJsonObject(String text) {
    return text.trimLeft().startsWith('{');
  }

  /// 判断文本是否为 JS 单文件书源内容（对应上游导入内容分流）
  ///
  /// 特征：非 JSON 开头 + 同时含函数声明与顶层 config/source 对象。
  /// 命中后导入流程走 JS 编辑页（[JsSourceEditPage]）。
  static bool isJsSourceContent(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed.startsWith('{') || trimmed.startsWith('[')) return false;
    final hasFunction =
        RegExp(r'\bfunction\s+\w+\s*\(').hasMatch(trimmed) ||
        RegExp(r'\b(?:var|let|const)\s+\w+\s*=\s*function').hasMatch(trimmed) ||
        trimmed.contains('=>');
    final hasConfig = RegExp(r'\b(?:var|let|const)\s+(?:config|source)\s*=')
        .hasMatch(trimmed);
    return hasFunction && hasConfig;
  }

  /// 尝试从 JSON 对象中提取 sourceUrls 列表
  ///
  /// 对应原项目: ImportBookSourceViewModel.importSource() L134-143
  /// 使用 JsonPath $.sourceUrls 提取 URL 列表
  Future<List<String>?> _tryExtractSourceUrls(String jsonText) async {
    try {
      final json = await JsonExtensions.decodeInIsolate(jsonText.trim());
      if (json is Map && json.containsKey('sourceUrls')) {
        final urls = json['sourceUrls'];
        if (urls is List && urls.isNotEmpty) {
          return urls.map((e) => e.toString()).toList();
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// 解析 JSON 为书源列表
  ///
  /// 对应原项目: ImportBookSourceViewModel.importSource() L131-187
  Future<List<BookSource>> _parseJsonToSources(String jsonText) async {
    try {
      // 批量导入场景在 isolate 中解码大 JSON，对齐原项目 Dispatchers.IO，避免阻塞 UI
      final decoded = await JsonExtensions.decodeInIsolate(jsonText.trim());
      if (decoded == null) {
        throw Exception('不是书源');
      }

      // 对应原项目: 检查 sourceUrls 字段
      if (decoded is Map<String, dynamic>) {
        final sourceUrls = decoded['sourceUrls'];
        if (sourceUrls is List && sourceUrls.isNotEmpty) {
          // sourceUrls 格式: {"sourceUrls": ["url1", "url2", ...]}
          final allSources = <BookSource>[];
          for (final url in sourceUrls) {
            if (url is String && url.isNotEmpty) {
              try {
                final urlJson = await AssociationImportHelper.importFromUrl(
                  url,
                );
                final urlSources = await _parseJsonToSources(urlJson);
                allSources.addAll(urlSources);
              } catch (_) {
                // 单个 URL 失败不影响其他
              }
            }
          }
          if (allSources.isNotEmpty) return allSources;
        }

        // 单个 JSON 对象格式
        final source = BookSource.fromJson(decoded);
        if (source.bookSourceUrl.isNotEmpty) {
          return [source];
        }
        throw Exception('不是书源');
      }

      // JSON 数组格式
      if (decoded is List) {
        final sources = <BookSource>[];
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final source = BookSource.fromJson(item);
            if (source.bookSourceUrl.isNotEmpty) {
              sources.add(source);
            }
          }
        }
        if (sources.isNotEmpty) return sources;
        throw Exception('不是书源');
      }

      throw Exception('不是书源');
    } catch (e) {
      // 避免异常嵌套包装
      if (e.toString().contains('不是书源')) {
        rethrow;
      }
      throw Exception('解析失败: $e');
    }
  }

  /// 对比现有书源
  ///
  /// 对应原项目: ImportBookSourceViewModel.comparisonSource() L208-219
  Future<void> _comparisonSource(List<BookSource> newSources) async {
    final items = <BookSourceAdapter>[];

    // 一次性取出已有书源做比对。
    //
    // 此前是逐个 `getBookSourcePart(url)` —— 导入 N 个书源就是 N 次
    // 串行 DB 往返，导入 800 个源时会明显卡住（这是「导入加载慢」的主因）。
    // 改成一次全量查询 + 内存比对，与书源数量无关。
    final existingParts = await _appDb.bookSourceDao.flowAll().first;
    final existingMap = <String, BookSourcePart>{
      for (final p in existingParts) p.bookSourceUrl: p,
    };

    // 只有开启「使用替换」才去查规则，避免无谓开销
    //（对应原项目 refreshBookSourceImportCandidates 的 automatic 分支）
    final allRules = state.useSourceReplacement
        ? await _appDb.replaceRuleDao.allEnabled
        : const <ReplaceRule>[];

    for (var i = 0; i < newSources.length; i++) {
      final source = newSources[i];
      final existing = existingMap[source.bookSourceUrl];

      // 手动选过规则的源只用选中的那几条（对应原项目
      // `if (manualRuleIds == null) rules else rules.filter { it.id in ... }`）
      final manualIds = _manualRuleIds[i];
      final rules = manualIds == null
          ? allRules
          : allRules.where((r) => manualIds.contains(r.id)).toList();

      SourceStatus status;
      if (existing == null) {
        status = SourceStatus.newSource;
      } else if (existing.lastUpdateTime < source.lastUpdateTime) {
        status = SourceStatus.updateSource;
      } else {
        status = SourceStatus.unchanged;
      }

      // 准备替换候选（无匹配规则时等价于原文）
      final candidate = prepareBookSourceImportCandidate(source, rules);
      items.add(
        BookSourceAdapter(
          source: source,
          existingSource: existing,
          status: status,
          // 默认选中新增和更新的；替换失败的源不选中，避免导入半成品
          isSelected:
              status != SourceStatus.unchanged &&
              candidate.canImport(useReplacement: state.useSourceReplacement),
          candidate: candidate,
        ),
      );
    }

    state = state.copyWith(
      isLoading: false,
      sources: items,
      successCount: items.length,
    );
  }

  /// 切换选择状态
  void toggleSelect(int index) {
    if (index < 0 || index >= state.sources.length) return;

    final sources = List<BookSourceAdapter>.from(state.sources);
    sources[index] = BookSourceAdapter(
      source: sources[index].source,
      existingSource: sources[index].existingSource,
      status: sources[index].status,
      isSelected: !sources[index].isSelected,
    );

    state = state.copyWith(sources: sources);
  }

  /// 全选/取消全选
  void toggleSelectAll() {
    final selectAll = !state.isSelectAll;

    final sources = state.sources.map((item) {
      return BookSourceAdapter(
        source: item.source,
        existingSource: item.existingSource,
        status: item.status,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(sources: sources);
  }

  /// 全选/取消全选新书源
  void toggleSelectAllNew() {
    final selectAll = !state.isSelectAllNew;

    final sources = state.sources.map((item) {
      if (item.isNew) {
        return BookSourceAdapter(
          source: item.source,
          existingSource: item.existingSource,
          status: item.status,
          isSelected: selectAll,
        );
      }
      return item;
    }).toList();

    state = state.copyWith(sources: sources);
  }

  /// 全选/取消全选需更新的书源
  void toggleSelectAllUpdate() {
    final selectAll = !state.isSelectAllUpdate;

    final sources = state.sources.map((item) {
      if (item.isUpdate) {
        return BookSourceAdapter(
          source: item.source,
          existingSource: item.existingSource,
          status: item.status,
          isSelected: selectAll,
        );
      }
      return item;
    }).toList();

    state = state.copyWith(sources: sources);
  }

  /// 更新指定索引的书源（用于编辑功能）
  ///
  /// 对应原项目: ImportBookSourceDialog.onCodeSave() L184-190
  void updateSource(int index, BookSource newSource) {
    if (index < 0 || index >= state.sources.length) return;

    final sources = List<BookSourceAdapter>.from(state.sources);
    final oldAdapter = sources[index];

    // 创建新的 BookSourceAdapter，保持选择状态和现有源信息
    sources[index] = BookSourceAdapter(
      source: newSource,
      existingSource: oldAdapter.existingSource,
      status: oldAdapter.status,
      isSelected: oldAdapter.isSelected,
    );

    state = state.copyWith(sources: sources);
  }

  /// 导入选中的书源到数据库
  ///
  /// 切换「导入时应用替换规则」
  ///
  /// 对应原项目 `setUseSourceReplacement` → `refreshSourceReplacements`：
  /// 重新准备每个源的候选（应用规则、算差异、记录错误），再重建列表。
  /// 开关值写回 `AppConfig.importReplaceSource` 供下次导入沿用。
  Future<void> setUseSourceReplacement(bool enabled) async {
    if (enabled == state.useSourceReplacement) return;
    AppConfig.instance.importReplaceSource = enabled;
    state = state.copyWith(useSourceReplacement: enabled, isLoading: true);
    // 用当前列表里的原始书源重跑候选准备（不动用户已导入的数据）
    final sources = state.sources.map((e) => e.source).toList();
    await _comparisonSource(sources);
  }

  /// 每个源手动选择的替换规则 ID（index → ids）
  ///
  /// 对应原项目 `manualRuleIds`：有记录就只应用这些规则，
  /// 没有记录（null）表示自动模式（应用全部匹配规则）。
  final Map<int, Set<int>> _manualRuleIds = {};

  /// 取某源手动选择的规则 ID（空表示自动模式）
  ///
  /// 对应原项目 `selectedManualRuleIds(index)`。
  List<int> selectedManualRuleIds(int index) =>
      (_manualRuleIds[index] ?? const <int>{}).toList(growable: false);

  /// 该源当前是否处于手动选规则状态
  bool isManualReplacement(int index) => _manualRuleIds.containsKey(index);

  /// 用指定规则重建候选（对应原项目 `refreshSourceReplacements`）
  ///
  /// [index] 为 -1 表示应用到全部源；[ids] 为空表示清空该源的手动选择
  /// （回到自动模式）。
  ///
  /// 失败时**回滚**到调用前的状态（对应原项目 `restorePreviousState`）：
  /// 否则规则准备或比对出错后，`manualRuleIds` 已被改掉、列表停在半成品，
  /// 用户只能关掉对话框重来。
  Future<void> refreshSourceReplacements({
    int index = -1,
    List<int>? ids,
  }) async {
    // 快照（对应原项目 previousCandidates / previousIds / previousMode）
    final previousSources = List<BookSourceAdapter>.from(state.sources);
    final previousManualIds = Map<int, Set<int>>.from(_manualRuleIds);
    final previousError = state.error;

    void restorePreviousState(String message) {
      _manualRuleIds
        ..clear()
        ..addAll(previousManualIds);
      state = state.copyWith(
        sources: previousSources,
        isLoading: false,
        error: message,
      );
    }

    if (ids != null) {
      if (index == -1) {
        _manualRuleIds.clear();
        if (ids.isNotEmpty) {
          for (var i = 0; i < state.sources.length; i++) {
            _manualRuleIds[i] = ids.toSet();
          }
        }
      } else if (ids.isEmpty) {
        // 空选择 = 取消手动，回到自动
        _manualRuleIds.remove(index);
      } else {
        _manualRuleIds[index] = ids.toSet();
      }
    }

    final sources = state.sources.map((e) => e.source).toList();
    try {
      await _comparisonSource(sources);
    } catch (e) {
      AppLog().put('ImportError:$e', error: e);
      restorePreviousState('ImportError:$e');
    } finally {
      if (state.error == previousError && state.isLoading) {
        // 正常结束但状态栏还是 loading（极端情况），收一下
        state = state.copyWith(isLoading: false);
      }
    }
  }

  /// 对应原项目: ImportBookSourceViewModel.importSelect() L85-129
  Future<void> importSelected() async {
    final selectedSources = <BookSource>[];
    // 对应原项目 `val group = groupName?.trim()`——原项目在这里 trim，
    // 之后一律用 trim 过的值（含 `isNullOrEmpty` 判断）。
    final group = groupName?.trim();

    for (final item in state.sources) {
      if (item.isSelected) {
        // 替换失败（且开启替换）的源不能导入，避免写入半成品
        if (!item.canImport(useReplacement: state.useSourceReplacement)) {
          continue;
        }

        // 复制书源以避免修改原始数据。
        // 开启「使用替换」时取应用规则后的版本（对应原项目
        // `candidate.source(useSourceReplacement)`）。
        final source = item
            .sourceFor(useReplacement: state.useSourceReplacement)
            .copyWith();

        // 应用保持选项（如果存在现有书源）
        if (item.existingSource != null) {
          final existing = item.existingSource!;

          // 从 AppConfig 读取保持选项配置
          final keepName = AppConfig.instance.importKeepName;
          final keepGroup = AppConfig.instance.importKeepGroup;
          final keepEnable = AppConfig.instance.importKeepEnable;

          if (keepName) {
            source.bookSourceName = existing.bookSourceName;
          }
          if (keepGroup) {
            source.bookSourceGroup = existing.bookSourceGroup;
          }
          if (keepEnable) {
            source.enabled = existing.enabled;
            source.enabledExplore = existing.enabledExplore;
          }
          source.customOrder = existing.customOrder;
        }

        // 应用分组配置
        //
        // 对应原项目 `ImportBookSourceViewModel.kt:109-119`：
        // ```kotlin
        // if (!group.isNullOrEmpty()) {
        //     if (isAddGroup) {
        //         val groups = linkedSetOf<String>()      // 插入序，Dart 的 {} 一致
        //         source.bookSourceGroup
        //             ?.splitNotBlank(AppPattern.splitGroupRegex)
        //             ?.let { groups.addAll(it) }
        //         groups.add(group)
        //         source.bookSourceGroup = groups.joinToString(",")
        //     } else {
        //         source.bookSourceGroup = group
        //     }
        // }
        // ```
        // 分隔符是 `AppPattern.splitGroupRegex`（`[,;，；]`）且**会 trim**，
        // 改前的 `split(',')` 切不开中文分号、也留下未 trim 的串。
        if (group != null && group.isNotEmpty) {
          if (isAddGroup) {
            // 添加到现有分组
            final groups = <String>{};
            final current = source.bookSourceGroup;
            if (current != null) {
              groups.addAll(
                current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
              );
            }
            groups.add(group);
            source.bookSourceGroup = groups.join(',');
          } else {
            // 替换为新的分组
            source.bookSourceGroup = group;
          }
        }

        selectedSources.add(source);
      }
    }

    if (selectedSources.isEmpty) {
      state = state.copyWith(error: AppI18n.t('no_selected_book_source'));
      return;
    }

    try {
      // 批量插入数据库（单事务，避免逐条 await 的 N 次事务开销）
      await _appDb.bookSourceDao.insertBookSource(
        bookSourcesList: selectedSources,
      );

      // 导入会覆盖书源定义 → 被覆盖的源，其旧校验结果不再可信。
      // 只清「确实有更新」的那些（新增的本来就没有状态），避免 800 条
      // 全量删除把导入拖慢。
      for (final item in state.sources) {
        if (item.isSelected && item.isUpdate) {
          await CheckSourceService.clearCheckStatus(item.source.bookSourceUrl);
        }
      }

      state = state.copyWith(successCount: selectedSources.length);

      // 重新导入本书书源：刷新阅读页书源（对应上游 importSelect 尾部逻辑）
      // 确认后下一次未缓存请求即使用更新规则；取消则不走到此处，保留原书源。
      final reimportUrl = _reimportSourceUrl;
      if (reimportUrl != null &&
          selectedSources.any((s) => s.bookSourceUrl == reimportUrl)) {
        final source = await _appDb.bookSourceDao.getBookSource(reimportUrl);
        final readState = ref.read(readBookProvider);
        final book = readState.book;
        if (source != null &&
            book != null &&
            book.bookUrl == _reimportBookUrl &&
            book.origin == reimportUrl) {
          unawaited(ref.read(readBookProvider.notifier).upBookSource(null));
        }
      }
    } catch (e) {
      state = state.copyWith(error: I18nFmt.importFailedFormat(e));
    }
  }
}
