/// 应用常量 - 对应原 Android 项目的 AppConst.kt
library;

import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/update/app_release_info.dart';

class AppConst {
  // 应用标签
  static const String appTag = 'Legado';

  // 通知渠道ID
  static const String channelIdDownload = 'channel_download';
  static const String channelIdReadAloud = 'channel_read_aloud';
  static const String channelIdWeb = 'channel_web';

  // User-Agent 名称
  static const String uaName = 'User-Agent';

  // 最大线程数
  static const int maxThread = 9;

  // 默认 WebDAV ID
  static const int defaultWebdavId = -1;

  // 官方签名和Beta签名（用于验证应用完整性）
  // 对应原项目 AppConst.kt L29-32 OFFICIAL_SIGNATURE / BETA_SIGNATURE
  // 注意：Flutter 端无法通过 PackageManager 获取 APK 签名，
  // 这些常量仅用于参考对齐，实际签名校验逻辑暂不可用（TODO: 平台限制）
  static const String officialSignature =
      '8DACBF25EC667C9B1374DB1450C1A866C2AAA1173016E80BF6AD2F06FABDDC08';
  static const String betaSignature =
      '93A28468B0F69E8D14C8A99AB45841CEF902BBBA3761BBFEE02E67CBA801563E';

  // QQ 群 key（对应原项目 AboutFragment.joinQQGroup(key) 的 key 参数）
  static const String qqGroupKey = 'YOUR_QQ_GROUP_KEY';

  // 时间格式
  static const String timeFormat = 'HH:mm';
  static const String dateFormat = 'yyyy/MM/dd HH:mm';
  static const String fileNameFormat = 'yy-MM-dd-HH-mm-ss';

  // 图片路径键
  static const String imagePathKey = 'imagePath';

  // 菜单视图名称
  static const List<String> menuViewNames = [
    'com.android.internal.view.menu.ListMenuItemView',
    'androidx.appcompat.view.menu.ListMenuItemView',
  ];

  // 支持的字符集
  static const List<String> charsets = [
    'UTF-8',
    'GB2312',
    'GB18030',
    'GBK',
    'Unicode',
    'UTF-16',
    'UTF-16LE',
    'ASCII',
  ];

  // FileProvider authority（需要在运行时根据包名生成）
  static String getAuthority(String applicationId) {
    return '$applicationId.fileProvider';
  }

  // 本地书籍支持的文件类型
  static final RegExp bookFileRegex = RegExp(
    r'.*\.(txt|epub|umd|pdf|mobi|azw3|azw)$',
    caseSensitive: false,
  );

  // 压缩文件支持的类型
  static final RegExp archiveFileRegex = RegExp(
    r'.*\.(zip|rar|7z)$',
    caseSensitive: false,
  );

  // ==================== 应用信息（对应原项目 AppConst.appInfo）====================

  static PackageInfo? _packageInfo;

  /// 获取应用信息（懒加载）
  ///
  /// 对应原项目: val appInfo: AppInfo by lazy { ... }
  static Future<PackageInfo> get packageInfo async {
    _packageInfo ??= await PackageInfo.fromPlatform();
    return _packageInfo!;
  }

  /// 当前版本号
  ///
  /// 对应原项目: appInfo.versionName
  static Future<String> get versionName async {
    final info = await packageInfo;
    return info.version;
  }

  /// 当前版本代码
  ///
  /// 对应原项目: appInfo.versionCode
  static Future<int> get versionCode async {
    final info = await packageInfo;
    return int.tryParse(info.buildNumber) ?? 0;
  }

  /// 应用包名
  static Future<String> get packageName async {
    final info = await packageInfo;
    return info.packageName;
  }

  /// 应用变体（对应原项目: appInfo.appVariant）
  ///
  /// 原项目 L68-73 根据包名和签名判断:
  /// - it.packageName.contains("releaseA") -> AppVariant.BETA_RELEASEA
  /// - isBeta -> AppVariant.BETA_RELEASE
  /// - isOfficial -> AppVariant.OFFICIAL
  /// - else -> AppVariant.UNKNOWN
  ///
  /// Flutter 端无法获取 APK 签名（平台限制），仅通过包名判断。
  /// 未知包名返回 [AppVariant.unknown]（对齐原项目 else 分支）。
  static Future<AppVariant> get appVariant async {
    final info = await packageInfo;
    final packageName = info.packageName.toLowerCase();

    if (packageName.contains('releasea')) {
      return AppVariant.betaReleaseA;
    } else if (packageName.contains('beta') ||
        packageName.contains('debug') ||
        packageName.contains('test')) {
      return AppVariant.betaRelease;
    } else if (packageName.contains('io.legado.app')) {
      return AppVariant.official;
    } else {
      return AppVariant.unknown;
    }
  }
}
