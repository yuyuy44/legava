/// 启动器图标帮助 - 对应原项目 help/LauncherIconHelp.kt
///
/// 功能：
/// 1. 动态更换应用启动器图标（Android/iOS 平台特定）
/// 2. Windows 平台不支持，显示提示信息
///
/// **平台差异说明**：
/// - **Android**: 完整功能（需要 Android 8.0+）
/// - **iOS**: 完整功能（需要 iOS 10.3+，首次切换需用户确认）
/// - **Windows**: 不支持（Windows 应用图标在编译时确定）
///
/// **技术实现**：
/// - 使用 `dynamic_app_icon_flutter_plus` 库实现跨平台动态换图标
/// - Android 通过 AndroidManifest.xml 中的 activity-alias 启用/禁用实现
/// - iOS 通过 Info.plist 中的 CFBundleAlternateIcons 实现
library;

import 'dart:io' show Platform;
import 'package:dynamic_app_icon_flutter_plus/dynamic_app_icon_flutter_plus.dart';
import '../utils/app_i18n.dart';

/// 图标信息模型
class IconInfo {
  final String key;
  final String name;
  final String assetPath;

  const IconInfo({
    required this.key,
    required this.name,
    required this.assetPath,
  });
}

/// 启动器图标帮助器（单例）
///
/// 对应原项目: object LauncherIconHelp
class LauncherIconHelp {
  /// 单例实例
  static final LauncherIconHelp _instance = LauncherIconHelp._internal();

  factory LauncherIconHelp() => _instance;

  LauncherIconHelp._internal();

  /// 标签
  static const String tag = 'LauncherIconHelp';

  /// 默认图标键名（对应原项目 ic_launcher）
  static const String defaultIconKey = 'ic_launcher';

  /// 可用的图标列表（对应原项目 arrays.xml icon_names / icons）
  ///
  /// key 对应 AndroidManifest.xml 中 activity-alias 的 android:name
  /// key 对应 Info.plist 中 CFBundleAlternateIcons 的键名
  ///
  // 平台差异：资源文件缺失 - 原项目使用 Android vector drawable (ic_launcher1~7.xml) 作为
  // 各图标变体,Flutter 中需要对应的 PNG/SVG 资源文件。当前所有图标预览都使用同一个
  // ic_launcher.png,实际图标切换功能通过原生平台配置正常工作,仅 UI 预览显示相同图标。
  // 待补充各图标变体的 PNG 资源文件后,更新 assetPath 指向各自文件:
  //   assets/icons/ic_launcher.png (默认)
  //   assets/icons/ic_launcher1.png (图标一)
  //   assets/icons/ic_launcher2.png (图标二)
  //   ...以此类推
  // 同时需更新 AndroidManifest.xml 中各 activity-alias 的 android:icon 指向对应 mipmap 资源。
  static List<IconInfo> get availableIcons => [
        IconInfo(key: 'ic_launcher', name: AppI18n.t('icon_default'), assetPath: 'assets/icons/ic_launcher.png'),
        IconInfo(key: 'Launcher1', name: AppI18n.t('icon_one'), assetPath: 'assets/icons/ic_launcher.png'),
        IconInfo(key: 'Launcher2', name: AppI18n.t('icon_two'), assetPath: 'assets/icons/ic_launcher.png'),
        IconInfo(key: 'Launcher3', name: AppI18n.t('icon_three'), assetPath: 'assets/icons/ic_launcher.png'),
        IconInfo(key: 'Launcher4', name: AppI18n.t('icon_four'), assetPath: 'assets/icons/ic_launcher.png'),
        IconInfo(key: 'Launcher5', name: AppI18n.t('icon_five'), assetPath: 'assets/icons/ic_launcher.png'),
        IconInfo(key: 'Launcher6', name: AppI18n.t('icon_six'), assetPath: 'assets/icons/ic_launcher.png'),
      ];

  /// 更换启动器图标
  ///
  /// 对应原项目: fun changeIcon(icon: String?)
  ///
  /// **参数**:
  /// - `icon`: 图标键名（ic_launcher/Launcher1-Launcher6），null 或 ic_launcher 表示恢复默认
  ///
  /// **返回值**:
  /// - `true`: 成功
  /// - `false`: 失败或不支持
  Future<bool> changeIcon(String? icon) async {
    // 检查参数，null 或空字符串或 ic_launcher 表示恢复默认
    if (icon == null || icon.isEmpty || icon == defaultIconKey) {
      return _restoreDefault();
    }

    // 平台检查
    if (!Platform.isAndroid && !Platform.isIOS) {
      return false;
    }

    try {
      final isSupported = await DynamicAppIconFlutterPlus.supportsAlternateIcons;
      if (!isSupported) {
        return false;
      }

      // 使用 dynamic_app_icon_flutter_plus 库更换图标
      // 传入的 icon 名称需与 AndroidManifest.xml 中 activity-alias 的 android:name 一致
      await DynamicAppIconFlutterPlus.setAlternateIconName(icon);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 恢复默认图标
  Future<bool> _restoreDefault() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return false;
    }

    try {
      final isSupported = await DynamicAppIconFlutterPlus.supportsAlternateIcons;
      if (!isSupported) {
        return false;
      }

      await DynamicAppIconFlutterPlus.setAlternateIconName(null);
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 获取当前图标名称
  ///
  /// **返回值**:
  /// - 当前图标键名（Launcher1-Launcher6）
  /// - null: 使用默认图标或获取失败
  Future<String?> getCurrentIcon() async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return null;
    }

    try {
      return await DynamicAppIconFlutterPlus.getAlternateIconName();
    } catch (e) {
      return null;
    }
  }

  /// 检查平台是否支持动态更换图标
  bool isSupported() {
    return Platform.isAndroid || Platform.isIOS;
  }

  /// 获取不支持的原因
  String getUnsupportedReason() {
    if (Platform.isWindows) {
      return AppI18n.t('icon_change_unsupported_windows');
    } else if (Platform.isMacOS) {
      return AppI18n.t('icon_change_unsupported_macos');
    } else if (Platform.isLinux) {
      return AppI18n.t('icon_change_unsupported_linux');
    } else {
      return AppI18n.t('icon_change_unsupported_platform');
    }
  }
}
