/// 定时任务调度器 - 对应原项目 service/AutoTaskScheduler.kt + AutoTaskJobService
///
/// Flutter 跨平台实现（无 JobScheduler）：应用内 Timer 调度。
/// - 启动/书源数据变化时 refresh 排下一次触发
/// - 到期批量执行（对应上游 JobService 的批处理语义）
/// - lastRunAt 持久化，应用重启后按策略补齐（对应上游 setPersisted）
library;

import 'dart:async';

import 'package:legava/constants/app_log.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/auto_task/cron_schedule.dart';

/// 定时任务调度器（单例）
class AutoTaskScheduler {
  AutoTaskScheduler._();
  static final AutoTaskScheduler instance = AutoTaskScheduler._();

  /// 定时器
  Timer? _timer;

  /// 是否正在执行批处理（对应上游 runningJobIds 语义）
  bool _running = false;

  /// 执行回调（由 AutoTaskRunner 注册；返回执行结果摘要）
  Future<void> Function(List<AutoTaskRule> rules)? onRunBatch;

  /// 启动调度（对应上游 AutoTaskService.onCreate → refresh）
  void start() {
    refresh();
  }

  /// 停止调度（对应上游 cancelAll）
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// 重新计算下次触发并排程（对应上游 AutoTaskScheduler.refresh）
  void refresh() {
    // 对应上游 AutoTaskScheduler.refresh 只在 AutoTaskService 运行时执行：
    // 全局开关关闭时取消定时器，且执行回调里的 refresh 也不会把任务排回来。
    if (!AppConfig.instance.autoTaskServiceEnable) {
      stop();
      return;
    }
    _timer?.cancel();
    _timer = null;
    unawaited(_scheduleNext());
  }

  Future<void> _scheduleNext() async {
    final rules = await appDb.autoTaskDao.all;
    final now = DateTime.now().millisecondsSinceEpoch;
    final nextAt = AutoTaskSchedulePolicy.nextDueAt(
      rules,
      now,
      isEnabled: (r) => r.enable,
      cronOf: (r) => r.cron,
      lastRunAtOf: (r) => r.lastRunAt,
    );
    if (nextAt == null) return;
    final delay = Duration(milliseconds: (nextAt - now).clamp(0, 1 << 31));
    _timer = Timer(delay, () {
      unawaited(_runDueBatch());
    });
  }

  /// 执行到期任务批次（对应上游 JobService onStartJob 的批处理）
  Future<void> _runDueBatch() async {
    if (_running) return;
    _running = true;
    try {
      final rules = await appDb.autoTaskDao.all;
      final now = DateTime.now().millisecondsSinceEpoch;
      final due = AutoTaskSchedulePolicy.dueRules(
        rules,
        now,
        isEnabled: (r) => r.enable,
        cronOf: (r) => r.cron,
        lastRunAtOf: (r) => r.lastRunAt,
      );
      if (due.isNotEmpty) {
        AppLog().put('定时任务: ${due.length} 个任务到期');
        await onRunBatch?.call(due);
      }
    } catch (e) {
      AppLog().put('定时任务执行出错', error: e);
    } finally {
      _running = false;
      // 批处理后重排（对应上游 afterBatch）
      refresh();
    }
  }

  /// 数据变化通知（书源/任务增删改后调用）
  void notifyDataChanged() {
    if (_running) return;
    refresh();
  }
}
