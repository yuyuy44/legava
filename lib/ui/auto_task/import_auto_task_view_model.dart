/// 定时任务导入视图模型 - 对应原项目 ui/autoTask/ImportAutoTaskViewModel.kt
///
/// 导入来源：JSON 对象 / JSON 数组 / URL / URI（文件）/ 分享口令。
/// 校验：名称非空、Cron 合法、脚本非空（对应上游 validateImportedTask）。
library;

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/helpers/source_share_passphrase.dart';
import 'package:legava/models/auto_task/auto_task.dart';
import 'package:legava/models/auto_task/cron_schedule.dart';
import 'package:legava/ui/association/association_import_helper.dart';
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl

/// 定时任务导入状态
class ImportAutoTaskState {
  /// 全部待导入任务
  final List<AutoTaskRule> allTasks;

  /// 每项对应的本地任务（null 表示新增；对应上游 checkTasks）
  final List<AutoTaskRule?> localTasks;

  /// 每项勾选状态（对应上游 selectStatus）
  final List<bool> selectStatus;

  final bool isLoading;
  final String? error;
  final int successCount;

  const ImportAutoTaskState({
    this.allTasks = const [],
    this.localTasks = const [],
    this.selectStatus = const [],
    this.isLoading = false,
    this.error,
    this.successCount = 0,
  });

  ImportAutoTaskState copyWith({
    List<AutoTaskRule>? allTasks,
    List<AutoTaskRule?>? localTasks,
    List<bool>? selectStatus,
    bool? isLoading,
    String? error,
    int? successCount,
  }) {
    return ImportAutoTaskState(
      allTasks: allTasks ?? this.allTasks,
      localTasks: localTasks ?? this.localTasks,
      selectStatus: selectStatus ?? this.selectStatus,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      successCount: successCount ?? this.successCount,
    );
  }

  bool get isSelectAll =>
      selectStatus.isNotEmpty && selectStatus.every((s) => s);

  int get selectCount => selectStatus.where((s) => s).length;
}

/// 定时任务导入 Provider
final importAutoTaskProvider =
    NotifierProvider<ImportAutoTaskViewModel, ImportAutoTaskState>(
      ImportAutoTaskViewModel.new,
    );

class ImportAutoTaskViewModel extends Notifier<ImportAutoTaskState> {
  @override
  ImportAutoTaskState build() => const ImportAutoTaskState();

  /// 导入来源文本（对应上游 importSource）
  Future<void> importSource(String? text) async {
    final sourceText = text?.trim() ?? '';
    if (sourceText.isEmpty) {
      state = state.copyWith(error: 'wrong_format');
      return;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      final tasks = await _importSourceAwait(sourceText);
      if (tasks.isEmpty) {
        state = state.copyWith(isLoading: false, error: 'wrong_format');
        return;
      }
      // 与本地比对，决定默认勾选（对应上游 comparisonSource）
      final localMap = {for (final t in await AutoTask.all()) t.id: t};
      final localTasks = <AutoTaskRule?>[];
      final selectStatus = <bool>[];
      for (final task in tasks) {
        final local = localMap[task.id];
        localTasks.add(local);
        selectStatus.add(local == null || !_sameForImport(task, local));
      }
      state = state.copyWith(
        isLoading: false,
        allTasks: tasks,
        localTasks: localTasks,
        selectStatus: selectStatus,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<List<AutoTaskRule>> _importSourceAwait(String text) async {
    // 分享口令优先（含口令前缀）
    if (text.contains('复制口令到阅读导入')) {
      final result = SourceSharePassphrase.decode(text);
      if (result is PassphraseSuccess) {
        return _importSourceUrl(result.url);
      }
      if (result is PassphraseExpired) {
        throw Exception('口令已过期');
      }
      throw Exception('wrong_format');
    }
    final trimmedLeft = text.trimLeft();
    if (trimmedLeft.startsWith('{')) {
      return [validateImportedTask(_decodeOne(text))];
    }
    if (trimmedLeft.startsWith('[')) {
      final decoded = jsonDecode(text);
      if (decoded is! List) throw Exception('wrong_format');
      return decoded
          .whereType<Map>()
          .map(
            (item) => validateImportedTask(
              AutoTaskRule.fromJson(Map<String, dynamic>.from(item)),
            ),
          )
          .toList();
    }
    if (text.isAbsUrl()) {
      return _importSourceUrl(text);
    }
    // URI / 文件路径
    return _importSourceAwait(
      await AssociationImportHelper.importFromUri(text),
    );
  }

  Future<List<AutoTaskRule>> _importSourceUrl(String url) async {
    final text = await AssociationImportHelper.importFromUrl(url);
    return _importSourceAwait(text);
  }

  /// 校验并规范化导入任务（对应上游 validateImportedTask）
  static AutoTaskRule validateImportedTask(AutoTaskRule task) {
    final normalized = task.copyWith(
      name: task.name.trim(),
      cron: (task.cron?.trim().isNotEmpty == true)
          ? task.cron!.trim()
          : AutoTask.defaultCron,
      script: task.script,
    );
    if (normalized.name.isEmpty) {
      throw Exception('auto_task_name_required');
    }
    if (CronSchedule.parse(normalized.cron ?? '') == null) {
      throw Exception('auto_task_cron_invalid');
    }
    if (AutoTask.normalizeScript(normalized.script).isEmpty) {
      throw Exception('auto_task_script_empty');
    }
    return normalized;
  }

  static AutoTaskRule _decodeOne(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map) throw Exception('wrong_format');
    return AutoTaskRule.fromJson(Map<String, dynamic>.from(decoded));
  }

  /// 编辑单条（CodeDialog 保存回调，对应上游 updateTaskAt）
  void updateTaskAt(int index, AutoTaskRule task) {
    if (index < 0 || index >= state.allTasks.length) return;
    try {
      final validated = validateImportedTask(task);
      final allTasks = List<AutoTaskRule>.of(state.allTasks);
      allTasks[index] = validated;
      final local = state.localTasks[index];
      final selectStatus = List<bool>.of(state.selectStatus);
      selectStatus[index] = local == null || !_sameForImport(validated, local);
      state = state.copyWith(
        allTasks: allTasks,
        selectStatus: selectStatus,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  /// 切换勾选
  void toggleSelect(int index) {
    if (index < 0 || index >= state.selectStatus.length) return;
    final selectStatus = List<bool>.of(state.selectStatus);
    selectStatus[index] = !selectStatus[index];
    state = state.copyWith(selectStatus: selectStatus);
  }

  /// 全选/取消全选
  void toggleSelectAll() {
    final selectAll = state.isSelectAll;
    state = state.copyWith(
      selectStatus: state.selectStatus.map((_) => !selectAll).toList(),
    );
  }

  /// 导入所选（对应上游 importSelect）
  Future<void> importSelected() async {
    final selected = <AutoTaskRule>[];
    for (var i = 0; i < state.allTasks.length; i++) {
      if (i < state.selectStatus.length && state.selectStatus[i]) {
        selected.add(state.allTasks[i]);
      }
    }
    if (selected.isEmpty) return;
    await AutoTask.importRules(selected);
    state = state.copyWith(successCount: selected.length);
  }

  /// 导入配置是否与本地一致（对应上游 sameAutoTaskForImport）
  static bool isSameForImport(AutoTaskRule left, AutoTaskRule right) {
    return left
        .copyWith(customOrder: 0, lastRunAt: 0)
        .equal(right.copyWith(customOrder: 0, lastRunAt: 0));
  }

  static bool _sameForImport(AutoTaskRule left, AutoTaskRule right) =>
      isSameForImport(left, right);
}
