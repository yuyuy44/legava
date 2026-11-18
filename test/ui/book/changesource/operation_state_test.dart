import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/book/changesource/change_source_operation_state.dart';

/// 换源操作状态机（对应上游 ChangeSourceOperationState.kt）
void main() {
  test('新操作使旧操作失效，runIfCurrent 只对新操作生效', () {
    final state = ChangeSourceOperationState();
    final first = state.reserveOperation();
    final second = state.reserveOperation();

    var firstRan = false;
    var secondRan = false;
    expect(state.runIfCurrent(first, () => firstRan = true), isFalse);
    expect(state.runIfCurrent(second, () => secondRan = true), isTrue);
    expect(firstRan, isFalse);
    expect(secondRan, isTrue);
  });

  test('准备阶段与执行阶段互斥，finish 后补跑挂起刷新', () {
    final state = ChangeSourceOperationState();
    final op = state.reserveOperation();
    state.startTaskIfCurrent(op, () {});
    // 上游搜索的 preparing 阶段在 execute 完成时结束，任务体仍在执行
    state.finishPreparation(op);

    // 搜索中触发的刷新被挂起
    expect(
      state.reserveMeasurementRefresh(enabled: true, hasResults: true),
      isNull,
    );
    expect(state.hasPendingMeasurementRefresh(), isTrue);

    // 任务结束后补跑
    final followUp = state.finishTask(op);
    expect(followUp, isNotNull);
    expect(followUp, isNot(op));
    expect(state.hasPendingMeasurementRefresh(), isFalse);
  });

  test('准备阶段结束也会补跑挂起刷新', () {
    final state = ChangeSourceOperationState();
    final op = state.reserveOperation();
    state.reserveMeasurementRefresh(enabled: true, hasResults: true);

    expect(state.finishPreparation(op), isNotNull);
  });

  test('未启用/无结果时不挂起刷新', () {
    final state = ChangeSourceOperationState();
    expect(
      state.reserveMeasurementRefresh(enabled: false, hasResults: true),
      isNull,
    );
    expect(state.hasPendingMeasurementRefresh(), isFalse);
    expect(
      state.reserveMeasurementRefresh(enabled: true, hasResults: false),
      isNull,
    );
    expect(state.hasPendingMeasurementRefresh(), isFalse);
  });

  test('空闲时触发刷新直接拿到新 operation', () {
    final state = ChangeSourceOperationState();
    final op = state.reserveMeasurementRefresh(
      enabled: true,
      hasResults: true,
    );
    expect(op, isNotNull);
  });

  test('cancel 清空全部状态并让所有旧操作失效', () {
    final state = ChangeSourceOperationState();
    final op = state.reserveOperation();
    state.startTaskIfCurrent(op, () {});
    state.reserveMeasurementRefresh(enabled: true, hasResults: true);

    var cancelled = false;
    state.cancel(() => cancelled = true);

    expect(cancelled, isTrue);
    expect(state.isRunning(), isFalse);
    expect(state.hasPendingMeasurementRefresh(), isFalse);
    expect(state.isCurrent(op), isFalse);
  });

  test('startTaskIfCurrent 对过期操作不执行', () {
    final state = ChangeSourceOperationState();
    final old = state.reserveOperation();
    state.reserveOperation();
    var ran = false;
    expect(state.startTaskIfCurrent(old, () => ran = true), isFalse);
    expect(ran, isFalse);
  });
}
