/// 启动器图标帮助 - 对应原项目 help/LauncherIconHelp.kt
///
/// 功能：
/// 1. 动态更换应用启动器图标（Android/iOS 平台特定）
/// 2. Windows 平台不支持，显示提示信息
///
/// **平台差异说明**：
/// - **Android**: 完整功能（需 Android 8.0+）；通过 manifest 中
///   Launcher1~6 的 activity-alias 启用/禁用实现，图标资源为
///   @mipmap/launcher1~6（与原项目对齐）
/// - **iOS**: 完整功能（需 iOS 10.3+，首次切换需用户确认）
/// - **Windows**: 不支持（Windows 应用图标在编译时确定）
///
/// **OEM 启动器兼容**：Android 上 setComponentEnabledSetting 在前台执行
/// 会让 MIUI/EMUI/OneUI/ColorOS 等启动器刷新并踢回桌面，因此用
/// deferUntilBackground，在应用进入后台时由 LifecycleHelp 调用
/// applyPendingIcon() 真正生效（iOS 上该参数无效，同步完成）。
library;

import 'dart:io' show Platform;

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:dynamic_app_icon_flutter_plus/dynamic_app_icon_flutter_plus.dart';

import '../constants/app_log.dart';

import '../utils/app_i18n.dart';

/// 图标信息模型
class IconInfo {
  final String key;
  final String name;
  final String assetPath;

  /// 预览色，对齐上游各 launcher 图标的主色（见 ic_launcher1~7.xml）
  final int previewColor;

  const IconInfo({
    required this.key,
    required this.name,
    required this.assetPath,
    required this.previewColor,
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

  /// 可用的图标列表（对应原项目 arrays.xml icon_names + Launcher1~6）
  ///
  /// key 对应 AndroidManifest 中 activity-alias 的 android:name，
  /// 也是插件 getAvailableIcons() 返回的 alias 后缀；
  /// iOS 上对应 Info.plist 中 CFBundleAlternateIcons 的键名。
  /// previewColor 与各平台实际图标主色一致，避免预览与切换后不符。
  static List<IconInfo> get availableIcons => [
    IconInfo(
      key: defaultIconKey,
      name: AppI18n.t('icon_default'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFF4D4D4D,
    ),
    IconInfo(
      key: 'Launcher1',
      name: AppI18n.t('icon_one'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFFFDD835,
    ),
    IconInfo(
      key: 'Launcher2',
      name: AppI18n.t('icon_two'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFFFAFAFA,
    ),
    IconInfo(
      key: 'Launcher3',
      name: AppI18n.t('icon_three'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFFFFFFFF,
    ),
    IconInfo(
      key: 'Launcher4',
      name: AppI18n.t('icon_four'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFF495867,
    ),
    IconInfo(
      key: 'Launcher5',
      name: AppI18n.t('icon_five'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFFFAFAFA,
    ),
    IconInfo(
      key: 'Launcher6',
      name: AppI18n.t('icon_six'),
      assetPath: 'assets/icons/ic_launcher.png',
      previewColor: 0xFFEFEFEF,
    ),
  ];

  /// 更换启动器图标（对应原项目 changeIcon(icon)）
  ///
  /// 返回 true 表示已提交更改；Android 上实际切换在应用进入后台后生效。
  /// 最近一次换图标失败原因（供 UI 直接展示真实错误）
  String? lastError;

  Future<bool> changeIcon(String? icon) async {
    lastError = null;
    if (icon == null || icon.isEmpty || icon == defaultIconKey) {
      return _restoreDefault();
    }
    if (!isSupported()) {
      lastError = getUnsupportedReason();
      return false;
    }

    try {
      if (!await DynamicAppIconFlutterPlus.supportsAlternateIcons) {
        lastError = Platform.isIOS
            ? 'iOS 未声明可替换图标（Info.plist CFBundleAlternateIcons）'
            : '设备不支持动态更换图标';
        _log('换图标失败: $lastError');
        return false;
      }
      await DynamicAppIconFlutterPlus.setAlternateIconName(
        icon,
        // Android: 推迟到后台生效，避免 OEM 启动器踢回桌面；iOS 忽略此参数。
        deferUntilBackground: Platform.isAndroid,
      );
      _log('换图标成功: $icon');
      return true;
    } catch (e) {
      // 之前 catch (_) 把错误全吞了，UI 只能显示笼统的「请检查是否支持」，
      // 无法区分「图片没打进 bundle」与「系统拒绝」等真实原因。
      lastError = '换图标失败: $e';
      _log(lastError!);
      return false;
    }
  }

  /// 恢复默认图标
  Future<bool> _restoreDefault() async {
    if (!isSupported()) {
      lastError = getUnsupportedReason();
      return false;
    }
    try {
      if (!await DynamicAppIconFlutterPlus.supportsAlternateIcons) {
        lastError = '设备不支持动态更换图标';
        return false;
      }
      await DynamicAppIconFlutterPlus.setAlternateIconName(
        null,
        deferUntilBackground: Platform.isAndroid,
      );
      return true;
    } catch (e) {
      lastError = '恢复默认图标失败: $e';
      _log(lastError!);
      return false;
    }
  }

  /// 应用进入后台时真正应用待生效的图标切换（Android）。
  /// 由 LifecycleHelp 在 AppLifecycleState.paused 时调用；iOS 为 no-op。
  Future<void> applyPendingIcon() async {
    if (!isSupported()) return;
    try {
      await DynamicAppIconFlutterPlus.applyPendingIcon();
    } catch (_) {}
  }

  /// 获取当前图标键名；默认图标返回 [defaultIconKey] 而不是 null，
  /// 便于与 AppConfig.launcherIcon 直接比较（上游默认返回 null）。
  Future<String> getCurrentIcon() async {
    if (!isSupported()) return defaultIconKey;
    try {
      return await DynamicAppIconFlutterPlus.getAlternateIconName() ??
          defaultIconKey;
    } catch (_) {
      return defaultIconKey;
    }
  }

  /// 检查平台是否支持动态更换图标
  bool isSupported() => Platform.isAndroid || Platform.isIOS;

  /// 诊断原生插件是否可用。返回 null 表示完全支持；否则返回可直接展示的原因。
  ///
  /// 真机上「更换失败，请检查设备是否支持」太笼统：iOS 上常见的是
  /// MethodChannel 未注册（MissingPluginException）或系统
  /// supportsAlternateIcons=false，两者原因完全不同。
  Future<String?> diagnoseSupport() async {
    if (!isSupported()) {
      final reason = getUnsupportedReason();
      _log('换图标不支持（平台）: $reason');
      return reason;
    }
    try {
      final supported = await DynamicAppIconFlutterPlus.supportsAlternateIcons;
      // 记录原生侧返回的全部状态，真机反馈时可据此定位
      String? current;
      try {
        current = await DynamicAppIconFlutterPlus.getAlternateIconName();
      } catch (e) {
        current = '读取失败:$e';
      }
      _log(
        '能力检测: platform=${Platform.operatingSystem} '
        'supports=$supported currentIcon=$current',
      );
      if (supported) {
        return null;
      }
      final reason = Platform.isIOS
          ? 'iOS 系统未声明可替换图标（检查 Info.plist 的 CFBundleAlternateIcons）'
          : '设备系统不支持动态更换图标';
      _log('换图标不支持: $reason');
      return reason;
    } on MissingPluginException catch (e) {
      const reason = '原生换图标插件未注册，请重新构建安装应用';
      _log('换图标插件未注册: $e');
      return reason;
    } catch (e) {
      final reason = '换图标能力检测失败: $e';
      _log(reason);
      return reason;
    }
  }

  /// 诊断信息落到应用日志：真机无法看控制台，用户可从「我的-应用日志」
  /// 直接看到失败原因，便于反馈定位。
  void _log(String message) => AppLog().put('$tag: $message');

  /// 获取不支持的原因
  String getUnsupportedReason() {
    if (Platform.isWindows) {
      return AppI18n.t('icon_change_unsupported_windows');
    } else if (Platform.isMacOS) {
      return AppI18n.t('icon_change_unsupported_macos');
    } else {
      return AppI18n.t('icon_change_unsupported_platform');
    }
  }
}
