/// 导入订阅源 Notifier - 对应原项目 ImportRssSourceViewModel
///
/// 功能：
/// - 从 JSON/URL 导入订阅源
/// - 对比现有订阅源（新增/更新）
/// - 批量选择/取消选择
/// - 导入到数据库
library;

import 'dart:convert';

import 'package:legava/generated/i18n_keys.dart';
import 'package:legava/constants/app_pattern.dart'; // AppPattern.splitGroupRegex
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/string_extensions.dart'; // splitNotBlankByRegex

import '../../data/app_database.dart';
import '../../data/entities/rss_source.dart';
import '../../helpers/config/app_config.dart';
import '../../utils/json_extensions.dart'; // JsonExtensions
import '../../utils/json_utils.dart'; // JsonUtils
import '../../models/source_import_candidate.dart'
    show applySourceImportReplacement, matchesSourceImport;
import 'association_import_helper.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_rss_source_view_model.g.dart';

/// 订阅源项（包含选择状态）
class RssSourceAdapter {
  final RssSource source;
  final RssSource? existingSource;
  bool isSelected;

  /// 命中的替换规则 id（对应上游 ReplaceRule.matchesSourceImport）
  final List<int> appliedRuleIds;

  /// 替换失败原因；非空时不应导入半成品（对齐书源导入 canImport 语义）
  final String? replacementError;

  RssSourceAdapter({
    required this.source,
    this.existingSource,
    this.isSelected = true,
    this.appliedRuleIds = const [],
    this.replacementError,
  });

  bool get isNew => existingSource == null;
  bool get isUpdate =>
      existingSource != null &&
      (existingSource?.lastUpdateTime ?? 0) < source.lastUpdateTime;

  bool get hasReplacement => appliedRuleIds.isNotEmpty;
}

/// 导入订阅源状态
class ImportRssSourceState {
  final List<RssSourceAdapter> sources;
  final String? error;
  final bool isLoading;
  final int successCount;

  const ImportRssSourceState({
    this.sources = const [],
    this.error,
    this.isLoading = false,
    this.successCount = 0,
  });

  ImportRssSourceState copyWith({
    List<RssSourceAdapter>? sources,
    String? error,
    bool? isLoading,
    int? successCount,
  }) {
    return ImportRssSourceState(
      sources: sources ?? this.sources,
      error: error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
    );
  }

  /// 是否全选
  bool get isSelectAll {
    return sources.every((item) => item.isSelected);
  }

  /// 选中数量
  int get selectCount {
    return sources.where((item) => item.isSelected).length;
  }
}

/// 导入订阅源 Notifier
@Riverpod(keepAlive: true)
class ImportRssSourceViewModel extends _$ImportRssSourceViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  ImportRssSourceState build() => const ImportRssSourceState();

  /// 自定义分组名：开启「记住上次分组」时沿用上次的值
  /// （对应上游 `groupName = importLastGroup.takeIf { importRememberGroup }`）
  String? groupName = AppConfig.instance.importRememberGroup
      ? AppConfig.instance.importLastGroup
      : null;

  /// 是否把导入的订阅源加入分组
  ///
  /// 初值取「记住上次分组」开启时的上次勾选状态（对应上游
  /// `isAddGroup = importRememberGroup && importLastGroupAdd`）。
  bool isAddGroup =
      AppConfig.instance.importRememberGroup &&
      AppConfig.instance.importLastGroupAdd;

  /// 记住本次分组选择（对应上游 importLastGroup / importLastGroupAdd）
  void saveLastGroup() {
    if (!AppConfig.instance.importRememberGroup) return;
    AppConfig.instance.importLastGroup = groupName?.trim() ?? '';
    AppConfig.instance.importLastGroupAdd = isAddGroup;
  }

  /// 导入订阅源（从文本/URL/URI）
  ///
  /// 对应原项目: ImportRssSourceViewModel.importSource() L106-115
  Future<void> importSource(String text) async {
    state = state.copyWith(isLoading: true);

    try {
      final trimmedText = AssociationImportHelper.normalizeInput(text);

      // 判断输入类型并处理
      String jsonText;
      if (AssociationImportHelper.isAbsUrl(trimmedText)) {
        // URL 导入
        jsonText = await AssociationImportHelper.importFromUrl(trimmedText);
      } else if (AssociationImportHelper.isUri(trimmedText)) {
        // URI/文件导入
        jsonText = await AssociationImportHelper.importFromUri(trimmedText);
      } else {
        // 直接 JSON 字符串
        jsonText = trimmedText;
      }

      // 解析 JSON
      final sources = await _parseJsonToSources(jsonText);

      if (sources.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_valid_rss_source'),
        );
        return;
      }

      // 对比现有订阅源
      await _comparisonSource(sources);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 解析 JSON 为订阅源列表
  ///
  /// 对应原项目: ImportRssSourceViewModel.importSourceAwait() L117-158
  Future<List<RssSource>> _parseJsonToSources(String jsonText) async {
    try {
      // 批量导入场景在 isolate 中解码大 JSON，对齐原项目 Dispatchers.IO，避免阻塞 UI
      final decoded = await JsonExtensions.decodeInIsolate(jsonText);
      if (decoded == null) {
        throw Exception('不是订阅源');
      }

      // 对应原项目 Line 120-128: 检查 sourceUrls 字段
      if (decoded is Map<String, dynamic>) {
        final sourceUrls = decoded['sourceUrls'];
        if (sourceUrls is List && sourceUrls.isNotEmpty) {
          // sourceUrls 格式: {"sourceUrls": ["url1", "url2", ...]}
          final allSources = <RssSource>[];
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
        final source = RssSource.fromJson(decoded);
        if (source.sourceUrl.isNotEmpty) {
          return [source];
        }
        throw Exception('不是订阅源');
      }

      // JSON 数组格式
      if (decoded is List) {
        final sources = <RssSource>[];
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final source = RssSource.fromJson(item);
            if (source.sourceUrl.isNotEmpty) {
              sources.add(source);
            }
          }
        }
        if (sources.isNotEmpty) return sources;
        throw Exception('不是订阅源');
      }

      throw Exception('不是订阅源');
    } catch (e) {
      // 避免异常嵌套包装
      if (e.toString().contains('不是订阅源')) {
        rethrow;
      }
      throw Exception('解析失败: $e');
    }
  }

  /// 对比现有订阅源
  ///
  /// 对应原项目: ImportRssSourceViewModel.comparisonSource() L182-191
  Future<void> _comparisonSource(List<RssSource> newSources) async {
    final items = <RssSourceAdapter>[];

    // 上游 RssSourceImport.kt:63-134 在对比前按 ReplaceRule.matchesSourceImport
    // 应用替换。本端书源导入已有同一套底层能力，这里复用（此前 RSS 侧没接）。
    final useReplacement = AppConfig.instance.importReplaceSource;
    final rules = useReplacement
        ? await _appDb.replaceRuleDao.allEnabled
        : <dynamic>[];

    // 一次批量查询取代逐条 getByKey（对齐上游 RssSourceImportComparison 的分块查库）
    final existingSources = await _appDb.rssSourceDao.getRssSources(
      newSources.map((s) => s.sourceUrl).toList(),
    );
    final existingByUrl = {
      for (final source in existingSources) source.sourceUrl: source,
    };

    for (final source in newSources) {
      final existing = existingByUrl[source.sourceUrl];

      final shouldSelect =
          existing == null || existing.lastUpdateTime < source.lastUpdateTime;

      final appliedRuleIds = <int>[];
      String? replacementError;
      var candidate = source;
      if (useReplacement) {
        try {
          var jsonText = jsonEncode(source.toJson());
          final matching =
              rules
                  .where(
                    (r) =>
                        r.pattern.isNotEmpty &&
                        matchesSourceImport(
                          r,
                          source.sourceName,
                          source.sourceUrl,
                        ),
                  )
                  .toList()
                ..sort((a, b) => a.order.compareTo(b.order));
          for (final rule in matching) {
            final next = applySourceImportReplacement(jsonText, rule);
            if (next != jsonText) appliedRuleIds.add(rule.id);
            jsonText = next;
          }
          if (appliedRuleIds.isNotEmpty) {
            candidate = RssSource.fromJson(
              JsonUtils.camelToSnakeKeys(
                jsonDecode(jsonText) as Map<String, dynamic>,
              ),
            );
          }
        } catch (e) {
          replacementError = e.toString();
        }
      }

      items.add(
        RssSourceAdapter(
          source: candidate,
          existingSource: existing,
          // 替换失败不选中，避免导入半成品（对齐书源导入 canImport）
          isSelected: shouldSelect && replacementError == null,
          appliedRuleIds: appliedRuleIds,
          replacementError: replacementError,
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

    final sources = List<RssSourceAdapter>.from(state.sources);
    sources[index] = RssSourceAdapter(
      source: sources[index].source,
      existingSource: sources[index].existingSource,
      isSelected: !sources[index].isSelected,
    );

    state = state.copyWith(sources: sources);
  }

  /// 全选/取消全选
  void toggleSelectAll() {
    final selectAll = !state.isSelectAll;

    final sources = state.sources.map((item) {
      return RssSourceAdapter(
        source: item.source,
        existingSource: item.existingSource,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(sources: sources);
  }

  /// 更新指定索引的订阅源（用于编辑功能）
  ///
  /// 对应原项目: ImportRssSourceDialog.onCodeSave() L207-213
  void updateSource(int index, RssSource newSource) {
    if (index < 0 || index >= state.sources.length) return;

    final sources = List<RssSourceAdapter>.from(state.sources);
    final oldAdapter = sources[index];

    // 创建新的 RssSourceAdapter，保持选择状态和现有源信息
    sources[index] = RssSourceAdapter(
      source: newSource,
      existingSource: oldAdapter.existingSource,
      isSelected: oldAdapter.isSelected,
    );

    state = state.copyWith(sources: sources);
  }

  /// 导入选中的订阅源
  ///
  /// 对应原项目: ImportRssSourceViewModel.importSelect() L63-104
  Future<void> importSelected() async {
    state = state.copyWith(isLoading: true);

    try {
      final selectedSources = <RssSource>[];
      // 对应原项目 `val group = groupName?.trim()`
      final group = groupName?.trim();

      for (final item in state.sources) {
        if (item.isSelected) {
          // 复制订阅源以避免修改原始数据
          final source = item.source.copyWith();

          // 应用保持选项配置（从 AppConfig 读取）
          if (item.existingSource != null) {
            final existing = item.existingSource!;

            final keepName = AppConfig.instance.importKeepName;
            final keepGroup = AppConfig.instance.importKeepGroup;
            final keepEnable = AppConfig.instance.importKeepEnable;

            if (keepName) {
              source.sourceName = existing.sourceName;
            }
            if (keepGroup) {
              source.sourceGroup = existing.sourceGroup;
            }
            if (keepEnable) {
              source.enabled = existing.enabled;
            }
          }

          // 应用分组配置
          //
          // 对应原项目 `ImportRssSourceViewModel.kt:85-96`：
          // ```kotlin
          // if (!group.isNullOrEmpty()) {
          //     if (isAddGroup) {
          //         val groups = linkedSetOf<String>()      // 插入序，Dart 的 {} 一致
          //         source.sourceGroup
          //             ?.splitNotBlank(AppPattern.splitGroupRegex)
          //             ?.let { groups.addAll(it) }
          //         groups.add(group)
          //         source.sourceGroup = groups.joinToString(",")
          //     } else {
          //         source.sourceGroup = group
          //     }
          // }
          // ```
          if (group != null && group.isNotEmpty) {
            if (isAddGroup) {
              // 添加到现有分组
              final groups = <String>{};
              final current = source.sourceGroup;
              if (current != null) {
                groups.addAll(
                  current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
                );
              }
              groups.add(group);
              source.sourceGroup = groups.join(',');
            } else {
              // 替换为新的分组
              source.sourceGroup = group;
            }
          }

          selectedSources.add(source);
        }
      }

      if (selectedSources.isEmpty) {
        state = state.copyWith(
          isLoading: false,
          error: AppI18n.t('no_rss_selected'),
        );
        return;
      }

      // 批量插入数据库（单事务，避免逐条 await 的 N 次事务开销）
      await _appDb.rssSourceDao.insertRssSource(
        rssSourcesList: selectedSources,
      );

      state = state.copyWith(
        isLoading: false,
        successCount: selectedSources.length,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: I18nFmt.importFailedFormat(e),
      );
    }
  }

  /// 清除状态
  void clear() {
    state = const ImportRssSourceState();
  }
}
