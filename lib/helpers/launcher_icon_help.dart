/// 启动器图标帮助 - 对应原项目 help/LauncherIconHelp.kt
///
/// 功能：
/// 1. 动态更换应用启动器图标（Android/iOS 平台特定）
/// 2. Windows 平台不支持，显示提示信息
///
/// **平台差异说明**：
/// - **Android**: 完整功能（需要 Android 8.0+）
/// - **iOS**: 完整功能（需要 iOS 10.3+，首次切换需用户确认）
/// - **Windows**: ❌ 不支持（Windows 应用图标在编译时确定）
///
/// **技术实现**：
/// - 使用 `dynamic_launcher_icon: ^1.0.0` 库实现跨平台动态换图标
/// - 底层通过 MethodChannel 调用原生 API
library;

import 'dart:io' show Platform;
import 'package:dynamic_app_icon_flutter_plus/dynamic_app_icon_flutter_plus.dart';
import '../constants/app_log.dart';

/// 启动器图标帮助器（单例）
///
/// 对应原项目: object LauncherIconHelp
class LauncherIconHelp {
  /// 单例实例
  static final LauncherIconHelp _instance = LauncherIconHelp._internal();

  factory LauncherIconHelp() => _instance;

  LauncherIconHelp._internal();

  /// 标签（对齐原项目命名风格）
  // ignore: constant_identifier_names
  static const String TAG = 'LauncherIconHelp';

  /// 可用的图标列表（对应原项目 Launcher1-6）
  ///
  /// 图标名称需要在 AndroidManifest.xml 和 Info.plist 中预先配置
  static const List<String> availableIcons = [
    'default', // 默认图标
    'launcher_2', // 备选图标 2
    'launcher_3', // 备选图标 3
    'launcher_4', // 备选图标 4
    'launcher_5', // 备选图标 5
    'launcher_6', // 备选图标 6
  ];

  /// 更换启动器图标
  ///
  /// 对应原项目: fun changeIcon(icon: String?)
  ///
  /// **参数**:
  /// - `icon`: 图标名称（default/launcher_2-launcher_6），null 或空字符串表示恢复默认
  ///
  /// **返回值**:
  /// - `true`: 成功
  /// - `false`: 失败或不支持
  ///
  /// **示例**:
  /// ```dart
  /// // 更换为图标 2
  /// await LauncherIconHelp().changeIcon('launcher_2');
  ///
  /// // 恢复默认图标
  /// await LauncherIconHelp().changeIcon(null);
  /// ```
  Future<bool> changeIcon(String? icon) async {
    // 检查参数
    if (icon == null || icon.isEmpty) {
      AppLog().put('$TAG: 恢复默认图标');
      icon = 'default';
    }

    // 检查图标是否有效
    if (!availableIcons.contains(icon)) {
      AppLog().put('$TAG: 无效的图标名称: $icon');
      return false;
    }

    // 平台检查（Android 和 iOS 都支持）
    if (!Platform.isAndroid && !Platform.isIOS) {
      AppLog().put('$TAG: 当前平台 (${Platform.operatingSystem}) 不支持动态更换图标');
      return false;
    }

    try {
      // 检查是否支持动态换图标
      final isSupported =
          await DynamicAppIconFlutterPlus.supportsAlternateIcons;

      if (!isSupported) {
        AppLog().put('$TAG: 当前设备不支持动态更换图标');
        return false;
      }

      // 使用 dynamic_app_icon_flutter_plus 库更换图标
      if (icon == 'default') {
        await DynamicAppIconFlutterPlus.setAlternateIconName(null);
        AppLog().put('$TAG: 已恢复默认图标');
      } else {
        await DynamicAppIconFlutterPlus.setAlternateIconName(icon);
        AppLog().put('$TAG: 图标更换成功: $icon');
      }
      return true;
    } catch (e) {
      AppLog().put('$TAG: 图标更换异常: $e');
      return false;
    }
  }

  /// 获取当前图标名称
  ///
  /// **扩展功能**: 原项目没有此方法，但 Flutter 中可能需要查询当前图标
  ///
  /// **返回值**:
  /// - 当前图标名称（default/launcher_2-launcher_6）
  /// - null: 获取失败或使用默认图标
  Future<String?> getCurrentIcon() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return null;
    }

    try {
      final currentIcon =
          await DynamicAppIconFlutterPlus.getAlternateIconName();
      AppLog().put('$TAG: 当前图标: $currentIcon');
      return currentIcon;
    } catch (e) {
      AppLog().put('$TAG: 获取当前图标失败: $e');
      return null;
    }
  }

  /// 检查平台是否支持动态更换图标
  ///
  /// **返回值**:
  /// - `true`: 支持（Android 8.0+ 或 iOS 10.3+）
  /// - `false`: 不支持
  bool isSupported() {
    return Platform.isAndroid || Platform.isIOS;
  }

  /// 获取不支持的原因
  ///
  /// **返回值**:
  /// - 不支持的原因说明
  String getUnsupportedReason() {
    if (Platform.isWindows) {
      return 'Windows 应用图标在编译时确定，无法动态更换';
    } else if (Platform.isMacOS) {
      return 'macOS 不支持动态更换图标';
    } else if (Platform.isLinux) {
      return 'Linux 不支持动态更换图标';
    } else {
      return '当前平台不支持动态更换图标';
    }
  }
}
