/// 时间和电量变化监听器 - 对应原项目 TimeBatteryReceiver.kt
///
/// Flutter 中使用 Timer 和 battery_plus 包监听时间和电量变化
library;

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:battery_plus/battery_plus.dart';

/// 时间和电量变化监听器
class TimeBatteryReceiver {
  /// 时间变化回调
  VoidCallback? onTimeChanged;

  /// 电量变化回调
  ValueChanged<int>? onBatteryChanged;

  Timer? _timeTimer;
  final Battery _battery = Battery();
  StreamSubscription<BatteryState>? _batterySubscription;

  /// 注册监听器
  void register() {
    // 每分钟触发一次时间变化事件（对应原项目 ACTION_TIME_TICK）
    _timeTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      onTimeChanged?.call();
    });

    // 监听电量变化（对应原项目 ACTION_BATTERY_CHANGED）
    _batterySubscription = _battery.onBatteryStateChanged.listen((state) {
      unawaited(_updateBatteryLevel());
    });

    // 立即获取一次当前电量
    unawaited(_updateBatteryLevel());
  }

  /// 取消注册监听器
  void unRegister() {
    _timeTimer?.cancel();
    _timeTimer = null;

    unawaited(_batterySubscription?.cancel());
    _batterySubscription = null;
  }

  /// 更新电量等级
  Future<void> _updateBatteryLevel() async {
    try {
      final level = await _battery.batteryLevel;
      if (level >= 0) {
        onBatteryChanged?.call(level);
      }
    } catch (e) {
      // 获取电量失败
    }
  }

  /// 获取当前电量等级
  Future<int> getBatteryLevel() async {
    try {
      return await _battery.batteryLevel;
    } catch (e) {
      // 获取电量失败
      return -1;
    }
  }
}
