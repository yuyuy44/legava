import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'read_view_model.dart';

/// 基础阅读器界面 - 对应原 Android 项目的 BaseReadBookActivity
///
/// TODO: 需要实现完整的阅读器基础功能
/// 包括：状态栏控制、方向锁定、底部对话框管理等
abstract class BaseReadBookActivity extends ConsumerStatefulWidget {
  const BaseReadBookActivity({super.key});

  @override
  ConsumerState<BaseReadBookActivity> createState();
}

abstract class BaseReadBookActivityState<T extends BaseReadBookActivity>
    extends ConsumerState<T> {
  bool _menuLayoutIsVisible = false;
  int _bottomDialog = 0;

  /// 菜单布局是否可见
  bool get menuLayoutIsVisible => _menuLayoutIsVisible || _bottomDialog > 0;

  /// 底部对话框状态
  int get bottomDialog => _bottomDialog;

  set bottomDialog(int value) {
    if (_bottomDialog != value) {
      _bottomDialog = value;
      onBottomDialogChange();
    }
  }

  /// 底部对话框变化回调
  void onBottomDialogChange() {
    // TODO: 实现底部对话框变化时的处理逻辑
  }

  /// 设置屏幕方向
  void setOrientation([
    DeviceOrientation orientation = DeviceOrientation.portraitUp,
  ]) {
    SystemChrome.setPreferredOrientations([orientation]);
  }

  /// 恢复默认屏幕方向
  void resetOrientation() {
    SystemChrome.setPreferredOrientations(DeviceOrientation.values);
  }

  /// 显示/隐藏状态栏
  void toggleStatusBar(bool visible) {
    SystemChrome.setEnabledSystemUIMode(
      visible ? SystemUiMode.manual : SystemUiMode.immersive,
      overlays: visible ? [SystemUiOverlay.top, SystemUiOverlay.bottom] : [],
    );
  }

  /// 切换菜单显示
  void toggleMenu() {
    setState(() {
      _menuLayoutIsVisible = !_menuLayoutIsVisible;
    });

    if (_menuLayoutIsVisible) {
      toggleStatusBar(true);
    } else {
      toggleStatusBar(false);
    }
  }

  /// 隐藏菜单
  void hideMenu() {
    if (_menuLayoutIsVisible) {
      setState(() {
        _menuLayoutIsVisible = false;
      });
      toggleStatusBar(false);
    }
  }

  /// 获取阅读状态
  ReadState get readState => ref.read(readProvider);

  /// 获取阅读 Notifier
  ReadViewModel get readNotifier => ref.read(readProvider.notifier);

  @override
  void dispose() {
    // 恢复默认屏幕方向
    resetOrientation();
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
