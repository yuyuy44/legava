/// 换源操作状态机（对应上游 `ChangeSourceOperationState.kt`）
///
/// 解决本端此前只用 `_isStopped` 布尔无法表达的三个问题：
/// 1. 旧任务不会因新任务启动而失效（generation 隔离）；
/// 2. 准备阶段（读缓存/清列表）与执行阶段交织，取消后仍可能写 state；
/// 3. 搜索中触发的字数刷新会直接丢失（pendingMeasurementRefresh）。
///
/// 所有方法都在 Dart 单 isolate 上同步执行，不存在真正的并发竞争；
/// 保留与上游一致的方法名与返回语义，便于逐行核对。
class ChangeSourceOperationState {
  int _generation = 0;
  final Set<int> _preparing = <int>{};
  int? _activeTask;
  bool _pendingMeasurementRefresh = false;

  /// 预留一次新操作（搜索/刷新），返回其 generation id
  int reserveOperation() {
    final operation = ++_generation;
    _preparing.add(operation);
    return operation;
  }

  /// 结果选项变化触发的字数刷新
  ///
  /// 有准备中/执行中任务时挂起，等其结束后补跑；无结果时直接丢弃。
  int? reserveMeasurementRefresh({
    required bool enabled,
    required bool hasResults,
  }) {
    if (!enabled) {
      _pendingMeasurementRefresh = false;
      return null;
    }
    if (_preparing.isNotEmpty || _activeTask != null) {
      _pendingMeasurementRefresh = true;
      return null;
    }
    if (!hasResults) {
      _pendingMeasurementRefresh = false;
      return null;
    }
    _pendingMeasurementRefresh = false;
    return reserveOperation();
  }

  /// 仅当 [operation] 仍是当前操作时执行 [block]
  bool runIfCurrent(int operation, void Function() block) {
    if (operation != _generation) return false;
    block();
    return true;
  }

  /// 仅当仍是当前操作时启动任务；执行异常时清空 activeTask
  bool startTaskIfCurrent(int operation, void Function() block) {
    if (operation != _generation) return false;
    _activeTask = operation;
    try {
      block();
    } catch (_) {
      _activeTask = null;
      rethrow;
    }
    return true;
  }

  /// 准备阶段结束；返回需要补跑的挂起刷新 operation（若有）
  int? finishPreparation(int operation) {
    if (!_preparing.remove(operation)) return null;
    return _takePendingRefresh();
  }

  /// 任务执行结束；返回需要补跑的挂起刷新 operation（若有）
  int? finishTask(int operation) {
    if (_activeTask != operation) return null;
    _activeTask = null;
    return _takePendingRefresh();
  }

  /// 取消全部操作（对应上游 cancel）
  void cancel(void Function() block) {
    _generation++;
    _preparing.clear();
    _activeTask = null;
    _pendingMeasurementRefresh = false;
    block();
  }

  bool isRunning() => _preparing.isNotEmpty || _activeTask != null;

  bool hasPendingMeasurementRefresh() => _pendingMeasurementRefresh;

  bool isCurrent(int operation) => operation == _generation;

  int? _takePendingRefresh() {
    if (_preparing.isNotEmpty ||
        _activeTask != null ||
        !_pendingMeasurementRefresh) {
      return null;
    }
    _pendingMeasurementRefresh = false;
    return reserveOperation();
  }
}
