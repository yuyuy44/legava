/// 生命周期帮助 - 对应原项目 help/LifecycleHelp.kt
///
/// 功能：
/// 1. 管理应用中页面（Route）的状态
/// 2. 跟踪页面的创建、销毁等生命周期事件
/// 3. 提供页面存在性检查和批量关闭功能
/// 4. 监听应用退出事件（所有页面关闭时触发）
///
/// **平台差异说明**：
/// - **Android**: 原项目使用 Application.ActivityLifecycleCallbacks 监听 Activity 生命周期
/// - **Flutter**: 使用 NavigatorObserver 监听路由（Route）变化
/// - **iOS/Windows**: Flutter 原生支持，无需特殊处理
///
/// **与原项目的区别**：
/// - 原项目: 基于 Android Activity 生命周期
/// - Flutter: 基于 Navigator 路由系统
/// - 原项目有 Service 管理，Flutter 无对应概念（已移除）
library;

import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart';
import '../constants/app_log.dart';

/// 生命周期帮助（单例 + NavigatorObserver + WidgetsBindingObserver）
class LifecycleHelp extends NavigatorObserver with WidgetsBindingObserver {
  static final LifecycleHelp _instance = LifecycleHelp._internal();
  factory LifecycleHelp() => _instance;
  LifecycleHelp._internal() {
    // 注册应用生命周期观察者
    WidgetsBinding.instance.addObserver(this);
  }

  /// 标签（对齐原项目命名风格）
  // ignore: constant_identifier_names
  static const String TAG = 'LifecycleHelp';

  /// 当前活跃的页面路由列表（使用 WeakReference 模拟，实际用 Route 对象）
  final List<Route<dynamic>> _routes = [];

  /// 应用退出监听器（所有页面关闭时触发）
  VoidCallback? _appFinishedListener;

  /// 获取当前页面数量
  int get routeSize => _routes.length;

  /// 判断指定类型的页面是否存在
  ///
  /// 对应原项目: isExistActivity(activityClass: Class<*>)
  bool isExistRoute(Type routeType) {
    return _routes.any((route) => _getRouteType(route) == routeType);
  }

  /// 关闭指定类型的页面
  ///
  /// 对应原项目: finishActivity(vararg activityClasses: Class<*>)
  void finishRoute(BuildContext context, Type routeType) {
    final routesToFinish = _routes
        .where((route) => _getRouteType(route) == routeType)
        .toList();

    for (final route in routesToFinish) {
      if (route is MaterialPageRoute) {
        // 尝试通过 Navigator 关闭
        Navigator.of(context).maybePop();
        AppLog().put('$TAG: 关闭页面 ${_getRouteTypeName(route)}');
      }
    }
  }

  /// 设置应用退出监听器
  ///
  /// 对应原项目: setOnAppFinishedListener(appFinishedListener: (() -> Unit))
  void setOnAppFinishedListener(VoidCallback listener) {
    _appFinishedListener = listener;
  }

  /// 当所有页面关闭时触发
  void _onAppFinished() {
    if (_routes.isEmpty) {
      AppLog().put('$TAG: 应用退出（所有页面已关闭）');
      _appFinishedListener?.call();
    }
  }

  /// WidgetsBindingObserver 方法：应用生命周期变化
  ///
  /// 对应原项目：Service 销毁时的应用退出检测
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.detached:
        // 应用即将退出（Flutter 3.16+）
        AppLog().put('$TAG: 应用状态: detached（即将退出）');
        _onAppFinished();
        break;
      case AppLifecycleState.paused:
        // 应用进入后台（用户按 Home 键或切换到其他应用）
        AppLog().put('$TAG: 应用状态: paused（进入后台）');
        break;
      case AppLifecycleState.resumed:
        // 应用回到前台
        AppLog().put('$TAG: 应用状态: resumed（回到前台）');
        break;
      case AppLifecycleState.inactive:
        // 应用处于非活动状态（如来电、分屏）
        AppLog().put('$TAG: 应用状态: inactive（非活动）');
        break;
      case AppLifecycleState.hidden:
        // 应用隐藏（Flutter 3.19+）
        AppLog().put('$TAG: 应用状态: hidden（隐藏）');
        break;
    }
  }

  /// NavigatorObserver 方法：页面入栈
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _routes.add(route);
    AppLog().put(
      '$TAG: 页面入栈 ${_getRouteTypeName(route)} (当前: ${_routes.length})',
    );
  }

  /// NavigatorObserver 方法：页面出栈
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _routes.remove(route);
    AppLog().put(
      '$TAG: 页面出栈 ${_getRouteTypeName(route)} (当前: ${_routes.length})',
    );
    _onAppFinished();
  }

  /// NavigatorObserver 方法：页面替换
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    if (oldRoute != null) {
      _routes.remove(oldRoute);
      AppLog().put('$TAG: 页面替换（移除旧页面） ${_getRouteTypeName(oldRoute)}');
    }
    if (newRoute != null) {
      _routes.add(newRoute);
      AppLog().put(
        '$TAG: 页面替换（添加新页面） ${_getRouteTypeName(newRoute)} (当前: ${_routes.length})',
      );
    }
  }

  /// NavigatorObserver 方法：页面移除
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    _routes.remove(route);
    AppLog().put(
      '$TAG: 页面移除 ${_getRouteTypeName(route)} (当前: ${_routes.length})',
    );
    _onAppFinished();
  }

  /// NavigatorObserver 方法：用户操作（返回键等）
  @override
  void didStartUserGesture(
    Route<dynamic> route,
    Route<dynamic>? previousRoute,
  ) {
    super.didStartUserGesture(route, previousRoute);
    AppLog().put('$TAG: 开始用户手势 ${_getRouteTypeName(route)}');
  }

  /// NavigatorObserver 方法：用户操作结束
  @override
  void didStopUserGesture() {
    super.didStopUserGesture();
    AppLog().put('$TAG: 用户手势结束');
  }

  /// 获取路由类型
  Type? _getRouteType(Route<dynamic> route) {
    // 尝试从 MaterialPageRoute 的 builder 中推断页面类型
    if (route is MaterialPageRoute) {
      // 注意：Flutter 无法直接获取 Widget 类型，这里返回 null
      // 实际使用中需要通过其他方式标识页面
      return null;
    }
    return route.runtimeType;
  }

  /// 获取路由类型名称（用于日志）
  String _getRouteTypeName(Route<dynamic> route) {
    if (route is MaterialPageRoute) {
      return 'MaterialPageRoute';
    } else if (route is CupertinoPageRoute) {
      return 'CupertinoPageRoute';
    } else if (route is PopupRoute) {
      return 'PopupRoute';
    }
    return route.runtimeType.toString();
  }
}

/// 扩展：支持可变参数
extension FinishRouteExtension on LifecycleHelp {
  /// 关闭指定类型的页面（支持多个类型）
  void finishRoutes(BuildContext context, List<Type> routeTypes) {
    for (final routeType in routeTypes) {
      finishRoute(context, routeType);
    }
  }
}
