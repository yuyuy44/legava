import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart'; // 保持屏幕常亮
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legava/receivers/time_battery_receiver.dart'; // TimeBatteryReceiver
import 'package:legava/utils/color_utils.dart'; // ColorUtils

/// 基础阅读器界面 - 对应原 Android 项目的 BaseReadBookActivity
///
/// 实现完整的阅读器基础功能，包括：状态栏控制、方向锁定、底部对话框管理等
abstract class BaseReadBookActivity extends ConsumerStatefulWidget {
  const BaseReadBookActivity({super.key});

  @override
  ConsumerState<BaseReadBookActivity> createState();
}

abstract class BaseReadBookActivityState<T extends BaseReadBookActivity>
    extends ConsumerState<T> {
  final bool _menuLayoutIsVisible = false;
  int _bottomDialog = 0;

  /// 时间和电量监听器（对应原项目 BaseReadBookActivity.onResume 中注册 TimeBatteryReceiver）
  ///
  /// 原项目在 onResume 注册、onPause 注销;Flutter 在 initState 注册、dispose 注销
  final TimeBatteryReceiver _timeBatteryReceiver = TimeBatteryReceiver();

  /// 菜单布局是否可见（对应原项目 Line 60-61）
  bool get menuLayoutIsVisible => _menuLayoutIsVisible || _bottomDialog > 0;

  /// 底部对话框状态（对应原项目 Line 63）
  int get bottomDialog => _bottomDialog;

  set bottomDialog(int value) {
    if (_bottomDialog != value) {
      _bottomDialog = value;
      onBottomDialogChange();
    }
  }

  /// 底部对话框变化回调（对应原项目 Line 113-118）
  void onBottomDialogChange() {
    switch (_bottomDialog) {
      case 0:
        onMenuHide();
        break;
      case 1:
        onMenuShow();
        break;
    }
  }

  /// 菜单显示回调（对应原项目 Line 120-122）
  void onMenuShow() {
    // 子类可以重写
  }

  /// 菜单隐藏回调（对应原项目 Line 124-126）
  void onMenuHide() {
    // 子类可以重写
  }

  /// 设置屏幕方向（对应原项目 Line 148-156）
  void setOrientation() {
    switch (AppConfig.instance.screenOrientation) {
      case '0':
        // 不锁定（跟随系统）
        unawaited(
          SystemChrome.setPreferredOrientations(DeviceOrientation.values),
        );
        break;
      case '1':
        // 竖屏
        unawaited(
          SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]),
        );
        break;
      case '2':
        // 横屏
        unawaited(
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.landscapeLeft,
          ]),
        );
        break;
      case '3':
        // 传感器（自动旋转）
        unawaited(
          SystemChrome.setPreferredOrientations(DeviceOrientation.values),
        );
        break;
      case '4':
        // 反向竖屏
        unawaited(
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitDown,
          ]),
        );
        break;
      default:
        // 默认不锁定
        unawaited(
          SystemChrome.setPreferredOrientations(DeviceOrientation.values),
        );
        break;
    }
  }

  /// 更新系统 UI 可见性（对应原项目 Line 161-195）
  void upSystemUiVisibility({
    bool isInMultiWindow = false,
    bool toolBarHide = true,
    bool useBgMeanColor = false,
  }) {
    // 对齐原项目 BaseReadBookActivity.upSystemUiVisibility(L161-195)：
    //   insetsController.hide(navigationBars) / hide(statusBars) 是**相互独立**的两次调用。
    //
    // 此前写成两段 if-else 且各调一次 setEnabledSystemUIMode：后一次会**整体覆盖**前一次，
    // 且 overlays:[top] 与 [bottom] 互斥（指定其一即隐藏另一），导致两个开关互相打架——
    // 例如都不隐藏时最终只剩 statusBar，导航栏反而消失，表现为「开关逻辑相反」。
    // 现改为按两个标志一次性决定 overlays。
    final hideStatus = toolBarHide && ReadBookConfig.instance.hideStatusBar;
    final hideNav = toolBarHide && ReadBookConfig.instance.hideNavigationBar;
    final overlays = <SystemUiOverlay>[
      // 不隐藏才加入对应 overlay（与 insetsController.show(...) 等价）
      if (!hideStatus) SystemUiOverlay.top,
      if (!hideNav) SystemUiOverlay.bottom,
    ];
    if (overlays.isEmpty) {
      // 两者都隐藏
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    } else {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: overlays,
        ),
      );
    }

    // 设置状态栏样式
    if (toolBarHide) {
      SystemChrome.setSystemUIOverlayStyle(
        SystemUiOverlayStyle(
          statusBarIconBrightness: ReadBookConfig.durConfig.darkStatusIcon
              ? Brightness.dark
              : Brightness.light,
        ),
      );
    } else {
      // 使用背景平均颜色作为状态栏颜色（对应原项目 Line 183-194）
      final bgMeanColor = ReadBookConfig.bgMeanColor;
      final statusBarColor = Color(bgMeanColor != 0 ? bgMeanColor : 0xFF000000);

      SystemChrome.setSystemUIOverlayStyle(
        SystemUiOverlayStyle(
          statusBarColor: statusBarColor,
          statusBarIconBrightness: _isColorLight(statusBarColor)
              ? Brightness.dark
              : Brightness.light,
        ),
      );
    }
  }

  /// 判断颜色是否为浅色（辅助方法，对齐原项目 ColorUtils.isColorLight，使用 >= 0.5 阈值）
  bool _isColorLight(Color color) {
    return ColorUtils.isColorLight(color);
  }

  /// 保持亮屏（对应原项目 Line 239-248）
  ///
  /// 使用 wakelock_plus 插件实现屏幕常亮功能
  Future<void> keepScreenOn(bool on) async {
    try {
      await WakelockPlus.toggle(enable: on);
    } catch (e) {
      // 如果 wakelock_plus 失败，记录错误但不影响其他功能
      debugPrint('Failed to toggle wakelock: $e');
    }
  }

  /// 适配刘海屏（对应原项目 Line 253-263）
  ///
  /// 根据 ReadBookConfig.readBodyToLh 配置项控制是否允许内容延伸到刘海区域
  void upLayoutInDisplayCutoutMode() {
    // Flutter 中使用 SystemChrome 控制刘海屏适配
    if (ReadBookConfig.instance.readBodyToLh) {
      // 允许内容延伸到刘海区域（对应 LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES）
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.edgeToEdge,
          overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
        ),
      );
    } else {
      // 不允许内容延伸到刘海区域（对应 LAYOUT_IN_DISPLAY_CUTOUT_MODE_NEVER）
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
        ),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    // 初始化时设置屏幕方向
    setOrientation();
    // 适配刘海屏
    upLayoutInDisplayCutoutMode();
    // 注册时间和电量监听器（对应原项目 onResume 中 registerReceiver）
    // 回调发送 EventBus 事件,ReadBookActivity 中 observeEvent 监听并调用 readView.upTime()/upBattery()
    _timeBatteryReceiver.onTimeChanged = () {
      postEvent(EventBus.timeChanged);
    };
    _timeBatteryReceiver.onBatteryChanged = (level) {
      postEvent(EventBus.batteryChanged, level);
    };
    _timeBatteryReceiver.register();
  }

  @override
  void dispose() {
    // 注销时间和电量监听器（对应原项目 onPause 中 unregisterReceiver）
    _timeBatteryReceiver.unRegister();
    // 恢复默认屏幕方向
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    super.dispose();
  }

  /// 构建阅读器内容（子类必须实现）
  Widget buildReadContent(BuildContext context);

  /// 构建阅读器菜单（子类可选实现）
  Widget? buildReadMenu(BuildContext context) => null;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        systemNavigationBarColor: Theme.of(context).colorScheme.surface,
      ),
      child: Scaffold(
        body: Stack(
          children: [
            // 阅读器内容
            buildReadContent(context),

            // 阅读器菜单（如果存在）
            if (buildReadMenu(context) != null && _menuLayoutIsVisible)
              Positioned.fill(child: buildReadMenu(context)!),
          ],
        ),
      ),
    );
  }
}
