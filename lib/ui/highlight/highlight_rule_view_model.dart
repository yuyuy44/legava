/// 高亮规则列表的视图模型
///
/// 对应原项目: ui/highlight/HighlightRuleViewModel.kt
///
/// 手写 Riverpod 而非用 @riverpod 代码生成：本项目跑 build_runner 代价较高，
/// 而这里没有需要生成的样板。
library;

import 'package:legava/generated/i18n_keys.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/data/app_database.dart'; // appDatabaseProvider, AppDb
import 'package:legava/data/dao/highlight_rule_dao.dart'; // HighlightRuleDao
import 'package:legava/data/entities/highlight_rule.dart'; // HighlightRule
import 'package:legava/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legava/helpers/highlight/highlight_rule_loader.dart'; // HighlightRuleLoader

// AppI18n

/// 高亮规则列表
final highlightRuleListProvider =
    AsyncNotifierProvider<HighlightRuleListViewModel, List<HighlightRule>>(
      HighlightRuleListViewModel.new,
    );

class HighlightRuleListViewModel extends AsyncNotifier<List<HighlightRule>> {
  @override
  Future<List<HighlightRule>> build() => _dao.all;

  AppDb get _db => ref.read(appDatabaseProvider);
  HighlightRuleDao get _dao => _db.highlightRuleDao;

  /// 重新加载
  ///
  /// 所有写操作都以它收尾，因此缓存失效只需放在这里：排版侧缓存了"某本书
  /// 适用的规则"，不改会让用户在管理页改完规则后**看不到任何变化**。
  Future<void> reload() async {
    HighlightRuleLoader.invalidate();
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _dao.all);

    // 必须触发重新排版：highlightRanges 是排版时写进 TextLine 的，已经排好版
    // 的章节仍带着旧结果。不重新排版的话，删掉的规则会一直显示高亮。
    // upConfig 的 5 = 重新加载内容（与 read_style_dialog / chapter_provider
    // 里通知配置变更用的是同一套 code）。
    postEvent(EventBus.upConfig, [5]);
  }

  /// 已有分组
  Future<List<String>> groups() => _dao.groups();

  /// 保存（新增或更新）
  ///
  /// 返回 null 表示成功，否则返回可直接展示的错误文案。
  /// 规则**必须先校验再落库**：正则写错却存进去，之后每次匹配都会静默跳过，
  /// 用户只会觉得"高亮没生效"，无从排查。
  Future<String?> save(HighlightRule rule) async {
    if (!rule.isValid()) {
      return I18nFmt.highlightRuleInvalid(rule.displayName);
    }
    if (rule.id == 0) {
      await _dao.insertRule(rule);
    } else {
      await _dao.updateRule(rule);
    }
    await reload();
    return null;
  }

  /// 删除
  Future<void> remove(HighlightRule rule) async {
    await _dao.deleteRule(rule);
    await reload();
  }

  /// 启停
  Future<void> setEnabled(HighlightRule rule, bool enabled) async {
    await _dao.updateRule(rule.copyWith(isEnabled: enabled));
    await reload();
  }

  /// 批量启用/禁用（对应上游 viewModel.enableSelection）
  Future<void> setEnabledBatch(Set<String> uuids, bool enabled) async {
    final targets = (await _dao.all).where((r) => uuids.contains(r.uuid));
    for (final rule in targets) {
      await _dao.updateRule(rule.copyWith(isEnabled: enabled));
    }
    await reload();
  }

  /// 批量删除（对应上游 SelectActionBar 主操作 delete）
  Future<void> deleteBatch(Set<String> uuids) async {
    for (final rule in await _dao.all) {
      if (uuids.contains(rule.uuid)) await _dao.deleteRule(rule);
    }
    await reload();
  }

  /// 移到最前 / 最后
  Future<void> move(Set<String> uuids, bool toTop) async {
    await _dao.move(uuids, toTop);
    await reload();
  }

  /// 两条规则互换位置（拖拽排序），按 uuid 定位避免筛选后索引错位
  Future<void> reorder(String sourceUuid, String targetUuid) async {
    final current = await _dao.all;
    final from = current.indexWhere((r) => r.uuid == sourceUuid);
    final to = current.indexWhere((r) => r.uuid == targetUuid);
    if (from < 0 || to < 0 || from == to) return;
    final reordered = List<HighlightRule>.from(current);
    final moved = reordered.removeAt(from);
    reordered.insert(to, moved);
    for (var i = 0; i < reordered.length; i++) {
      if (reordered[i].order != i) {
        await _dao.updateRule(reordered[i].copyWith(order: i));
      }
    }
    await reload();
  }

  /// 分组重命名
  Future<void> renameGroup(String source, String? target) async {
    await _dao.moveGroup(source, target);
    await reload();
  }

  /// 删除分组
  Future<void> deleteGroup(String group) async {
    await _dao.deleteGroup(group);
    await reload();
  }
}
