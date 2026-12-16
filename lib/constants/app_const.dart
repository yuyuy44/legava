/// 应用常量 - 对应原 Android 项目的 AppConst.kt
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/crypto/signature_verifier.dart';
import '../helpers/update/app_release_info.dart';

class AppConst {
  // 应用标签
  static const String appTag = 'Legava';

  // 通知渠道ID
  static const String channelIdDownload = 'channel_download';
  static const String channelIdReadAloud = 'channel_read_aloud';
  static const String channelIdWeb = 'channel_web';

  /// 书源校验通知渠道（对应原项目 checkSourceService 的通知）
  static const String channelIdCheckSource = 'channel_check_source';

  /// 定时任务通知渠道
  static const String channelIdAutoTask = 'channel_auto_task';

  /// 书源校验状态在 cache 表中的键前缀
  ///
  /// 原项目用 `book_source_check_states` 表 + 外键级联，删除书源时自动清理；
  /// legava 存在通用 cache 表里，删除书源时需要按此前缀手动清理
  ///（见 BookSourceDao 的删除方法）。
  static const String checkStatusCachePrefix = 'sourceCheckStatus_';

  // User-Agent 名称
  static const String uaName = 'User-Agent';

  // 最大线程数
  static const int maxThread = 9;

  // 默认 WebDAV ID
  static const int defaultWebdavId = -1;

  // 官方签名和Beta签名（用于判定 AppVariant）
  // 对应原项目 AppConst.kt L29-32 OFFICIAL_SIGNATURE / BETA_SIGNATURE
  // 由 SignatureVerifier 计算 APK 签名证书 SHA256 后与此常量比对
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

  // 时间格式化器（对应原项目 AppConst.kt 的 FastDateFormat lazy 单例）
  // DateFormat 构造涉及 locale 解析，复用单例避免每次绑定时重复构造
  static final DateFormat timeFormatInstance = DateFormat(timeFormat);
  static final DateFormat dateFormatInstance = DateFormat(dateFormat);
  static final DateFormat fileNameFormatInstance = DateFormat(fileNameFormat);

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
  /// 对应原项目 AppConst.kt L68-73 判定逻辑：
  /// ```kotlin
  /// appInfo.appVariant = when {
  ///     it.packageName.contains("releaseA") -> AppVariant.BETA_RELEASEA
  ///     isBeta -> AppVariant.BETA_RELEASE
  ///     isOfficial -> AppVariant.OFFICIAL
  ///     else -> AppVariant.UNKNOWN
  /// }
  /// ```
  ///
  /// 跨平台策略：
  /// - Android: 通过 [SignatureVerifier] 获取 APK 签名 SHA256 与常量比对，
  ///   对齐原项目 isOfficial/isBeta 判定（package_name 仅用于 releaseA 分支）
  /// - iOS/Windows: APK 签名概念不适用（平台限制），回退到包名启发式判定
  static Future<AppVariant> get appVariant async {
    final info = await packageInfo;
    final packageName = info.packageName.toLowerCase();

    // releaseA 分支：所有平台一致（对齐原项目 it.packageName.contains("releaseA")）
    if (packageName.contains('releasea')) {
      return AppVariant.betaReleaseA;
    }

    // Android: 使用真实签名校验（对齐原项目 isBeta/isOfficial）
    if (Platform.isAndroid) {
      if (await SignatureVerifier.isBeta) {
        return AppVariant.betaRelease;
      }
      if (await SignatureVerifier.isOfficial) {
        return AppVariant.official;
      }
      return AppVariant.unknown;
    }

    // iOS/Windows 平台限制：APK 签名概念不适用，回退到包名启发式
    if (kDebugMode ||
        packageName.contains('beta') ||
        packageName.contains('debug') ||
        packageName.contains('test')) {
      return AppVariant.betaRelease;
    } else if (packageName.contains('xy.legava.reader')) {
      return AppVariant.official;
    } else {
      return AppVariant.unknown;
    }
  }
}
