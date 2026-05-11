/// Header 适配器数据观察者 - 对应原项目的 HeaderAdapterDataObserver.kt (34行)
///
/// 功能：
/// - 监听 Adapter 数据变化
/// - 自动调整 position（考虑 header 数量）
/// - 用于支持带 header 的 RecyclerView
library;

import 'package:flutter/foundation.dart';

/// Header 适配器数据观察者（对齐原项目 Line 6-34）
///
/// Flutter 中通过 ChangeNotifier 实现类似功能
class HeaderAdapterDataObserver extends ChangeNotifier {
  /// Header 数量
  final int headerCount;

  /// 原始数据观察者回调
  final VoidCallback? onChangedCallback;
  final ValueChanged<int>? onItemRangeChangedCallback;
  final ValueChanged<int>? onItemRangeInsertedCallback;
  final ValueChanged<int>? onItemRangeRemovedCallback;
  final void Function(int, int)? onItemRangeMovedCallback;

  HeaderAdapterDataObserver({
    required this.headerCount,
    this.onChangedCallback,
    this.onItemRangeChangedCallback,
    this.onItemRangeInsertedCallback,
    this.onItemRangeRemovedCallback,
    this.onItemRangeMovedCallback,
  });

  /// 数据改变（对齐原项目 Line 10-12）
  void onChanged() {
    onChangedCallback?.call();
    notifyListeners();
  }

  /// 指定范围数据改变（对齐原项目 Line 14-20）
  void onItemRangeChanged(int positionStart, int itemCount) {
    // 调整 position（考虑 header）
    final adjustedPosition = positionStart + headerCount;
    onItemRangeChangedCallback?.call(adjustedPosition);
    notifyListeners();
  }

  /// 指定范围数据插入（对齐原项目 Line 23-25）
  void onItemRangeInserted(int positionStart, int itemCount) {
    // 调整 position（考虑 header）
    final adjustedPosition = positionStart + headerCount;
    onItemRangeInsertedCallback?.call(adjustedPosition);
    notifyListeners();
  }

  /// 指定范围数据删除（对齐原项目 Line 27-29）
  void onItemRangeRemoved(int positionStart, int itemCount) {
    // 调整 position（考虑 header）
    final adjustedPosition = positionStart + headerCount;
    onItemRangeRemovedCallback?.call(adjustedPosition);
    notifyListeners();
  }

  /// 指定范围数据移动（对齐原项目 Line 31-33）
  void onItemRangeMoved(int fromPosition, int toPosition, int itemCount) {
    // 调整 position（考虑 header）
    final adjustedFrom = fromPosition + headerCount;
    final adjustedTo = toPosition + headerCount;
    onItemRangeMovedCallback?.call(adjustedFrom, adjustedTo);
    notifyListeners();
  }
}
