/// 应用更新相关数据模型
///
/// 对应原项目: io.legado.app.help.update.AppReleaseInfo.kt
library;

import 'dart:io';

/// 应用变体枚举
///
/// 对应原项目: AppVariant enum
enum AppVariant {
  /// 官方版本
  official,

  /// Beta Release 版本
  betaRelease,

  /// Beta ReleaseA 版本
  betaReleaseA,

  /// 未知版本
  unknown;

  /// 是否为 Beta 版本
  bool isBeta() {
    return this == AppVariant.betaRelease || this == AppVariant.betaReleaseA;
  }

  /// 从字符串解析
  static AppVariant fromString(String value) {
    switch (value.toLowerCase()) {
      case 'official':
        return AppVariant.official;
      case 'beta_release':
        return AppVariant.betaRelease;
      case 'beta_releasea':
        return AppVariant.betaReleaseA;
      default:
        return AppVariant.unknown;
    }
  }
}

/// 应用发布信息
///
/// 对应原项目: data class AppReleaseInfo
class AppReleaseInfo {
  /// 应用变体
  final AppVariant appVariant;

  /// 创建时间（毫秒时间戳）
  final int createdAt;

  /// 更新日志
  final String note;

  /// 文件名
  final String name;

  /// 下载链接
  final String downloadUrl;

  /// Asset URL
  final String assetUrl;

  AppReleaseInfo({
    required this.appVariant,
    required this.createdAt,
    required this.note,
    required this.name,
    required this.downloadUrl,
    required this.assetUrl,
  });

  /// 从文件名解析版本号
  ///
  /// 例如: legado_official_3.99.99.apk → 3.99.99
  /// 对应原项目: val versionName: String = name.split("_").getOrNull(2)?.dropLast(2) ?: ""
  String get versionName {
    final parts = name.split('_');
    if (parts.length >= 3) {
      // 移除 .apk 或其他扩展名
      return parts[2].replaceAll(RegExp(r'\..*$'), '');
    }
    return '';
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'appVariant': appVariant.name,
      'createdAt': createdAt,
      'note': note,
      'name': name,
      'downloadUrl': downloadUrl,
      'assetUrl': assetUrl,
    };
  }

  /// 从 JSON 创建
  factory AppReleaseInfo.fromJson(Map<String, dynamic> json) {
    return AppReleaseInfo(
      appVariant: AppVariant.fromString(json['appVariant'] as String),
      createdAt: json['createdAt'] as int,
      note: json['note'] as String,
      name: json['name'] as String,
      downloadUrl: json['downloadUrl'] as String,
      assetUrl: json['assetUrl'] as String,
    );
  }
}

/// GitHub Release JSON 映射
///
/// 对应原项目: @Keep data class GithubRelease
class GithubRelease {
  /// Assets 列表
  final List<Asset>? assets;

  /// 更新日志（body）
  final String body;

  /// 是否为预发布版本
  final bool isPreRelease;

  GithubRelease({this.assets, required this.body, required this.isPreRelease});

  /// 从 JSON 创建
  factory GithubRelease.fromJson(Map<String, dynamic> json) {
    return GithubRelease(
      assets: (json['assets'] as List?)
          ?.map((e) => Asset.fromJson(e as Map<String, dynamic>))
          .toList(),
      body: json['body'] as String? ?? '',
      isPreRelease: json['prerelease'] as bool? ?? false,
    );
  }

  /// 转换为 AppReleaseInfo 列表
  ///
  /// 对应原项目: fun gitReleaseToAppReleaseInfo()
  List<AppReleaseInfo> toAppReleaseInfo() {
    if (assets == null || assets!.isEmpty) {
      throw Exception('获取新版本出错');
    }

    // 按当前平台筛选：原项目只过滤 isValid（仅 APK），
    // 本项目需同时支持 Windows / iOS 的 zip 产物。
    return assets!
        .where((asset) => asset.isValidForCurrentPlatform)
        .map((asset) => asset.toAppReleaseInfo(isPreRelease, body))
        .toList();
  }
}

/// GitHub Asset JSON 映射
///
/// 对应原项目: @Keep data class Asset
class Asset {
  /// APK 下载链接（browser_download_url）
  final String apkUrl;

  /// 内容类型（content_type）
  final String contentType;

  /// 创建时间（created_at，ISO 8601 格式）
  final String createdAt;

  /// 下载次数（download_count）
  final int downloadCount;

  /// Asset ID
  final int id;

  /// 文件名
  final String name;

  /// 状态
  final String state;

  /// Asset URL
  final String url;

  Asset({
    required this.apkUrl,
    required this.contentType,
    required this.createdAt,
    required this.downloadCount,
    required this.id,
    required this.name,
    required this.state,
    required this.url,
  });

  /// 从 JSON 创建
  factory Asset.fromJson(Map<String, dynamic> json) {
    return Asset(
      apkUrl: json['browser_download_url'] as String,
      contentType: json['content_type'] as String,
      createdAt: json['created_at'] as String,
      downloadCount: json['download_count'] as int,
      id: json['id'] as int,
      name: json['name'] as String,
      state: json['state'] as String,
      url: json['url'] as String,
    );
  }

  /// 是否有效
  ///
  /// 对应原项目: val isValid: Boolean
  /// 条件: contentType == "application/vnd.android.package-archive" && state == "uploaded"
  bool get isValid {
    return contentType == 'application/vnd.android.package-archive' &&
        state == 'uploaded';
  }

  /// 是否适用于**当前运行平台**
  ///
  /// 原项目是纯 Android 应用，故 [isValid] 只接受 APK。本项目同时发布
  /// Windows 与 iOS 产物（均为 zip），若沿用该判定，这两个平台检查更新时
  /// 永远匹配不到任何产物，更新功能形同虚设。
  ///
  /// 按**文件名**而非 content-type 判定：GitHub 对 zip 可能返回
  /// `application/zip` 或 `application/x-zip-compressed`，并不稳定；
  /// 而构建产物命名固定，见 .github/workflows/build-release.yml：
  ///   android-debug.apk / windows-release.zip / ios-release-unsigned.ipa
  bool get isValidForCurrentPlatform {
    if (state != 'uploaded') return false;
    final lower = name.toLowerCase();
    if (Platform.isAndroid) {
      return lower.endsWith('.apk');
    }
    if (Platform.isWindows) {
      return lower.contains('windows') && lower.endsWith('.zip');
    }
    if (Platform.isIOS) {
      // iOS 产物为 .ipa（iOS 标准分发格式，内含 Payload/*.app）
      return lower.contains('ios') && lower.endsWith('.ipa');
    }
    return false;
  }

  /// 转换为 AppReleaseInfo
  ///
  /// 对应原项目: fun assetToAppReleaseInfo(preRelease: Boolean, note: String): AppReleaseInfo
  AppReleaseInfo toAppReleaseInfo(bool preRelease, String note) {
    // 解析 ISO 8601 日期（对应原项目 Instant.parse(createdAt)）
    final dateTime = DateTime.parse(createdAt);
    final timestamp = dateTime.millisecondsSinceEpoch;

    // 确定应用变体（对应原项目的 when 表达式）
    final appVariant = () {
      if (preRelease && name.contains('releaseA')) {
        return AppVariant.betaReleaseA;
      } else if (preRelease && name.contains('release')) {
        return AppVariant.betaRelease;
      } else {
        return AppVariant.official;
      }
    }();

    return AppReleaseInfo(
      appVariant: appVariant,
      createdAt: timestamp,
      note: note,
      name: name,
      downloadUrl: apkUrl,
      assetUrl: url,
    );
  }

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'browser_download_url': apkUrl,
      'content_type': contentType,
      'created_at': createdAt,
      'download_count': downloadCount,
      'id': id,
      'name': name,
      'state': state,
      'url': url,
    };
  }
}
