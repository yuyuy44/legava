/// GitHub 应用更新检查器
///
/// 对应原项目: io.legado.app.help.update.AppUpdateGitHub.kt
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../constants/app_const.dart';
import '../config/app_config.dart';
import '../config/local_config.dart';
import 'app_update.dart';
import 'app_release_info.dart';
import 'app_update_selector.dart';

/// GitHub 应用更新检查器（单例）
///
/// 对应原项目: object AppUpdateGitHub : AppUpdate.AppUpdateInterface
class AppUpdateGitHub implements AppUpdateInterface {
  static AppUpdateGitHub? _instance;
  static AppUpdateGitHub get instance => _instance ??= AppUpdateGitHub._();
  factory AppUpdateGitHub() => instance;

  AppUpdateGitHub._();

  /// GitHub 最新 Release 的 API 地址
  ///
  /// 返回**单个** release 对象（含 assets 数组），与 GithubRelease.fromJson
  /// 的解析结构对应，故使用 /releases/latest 而非 /releases（后者是数组）。
  ///
  /// 注意：AppReleaseInfo.Asset.isValid 仅接受
  /// contentType == 'application/vnd.android.package-archive'，
  /// 即该更新检查实际只对 Android APK 生效；Windows / iOS 的 zip 产物
  /// 不会被识别为可更新项。
  static const String _latestReleaseUrl =
      'https://api.github.com/repos/yuyuy44/legava/releases/latest';

  /// 全量 Release 列表 API（含 prerelease，用于测试版检查）
  static const String _allReleasesUrl =
      'https://api.github.com/repos/yuyuy44/legava/releases';

  /// 检查的版本变体
  ///
  /// 对应原项目: private val checkVariant: AppVariant
  Future<AppVariant> get _checkVariant async {
    final config = AppConfig.instance.updateToVariant;
    switch (config) {
      case 'official_version':
        return AppVariant.official;
      case 'beta_release_version':
        return AppVariant.betaRelease;
      case 'beta_releaseA_version':
        return AppVariant.betaReleaseA;
      default:
        // 默认使用当前应用的变体（对应原项目: else -> AppConst.appInfo.appVariant）
        return await AppConst.appVariant;
    }
  }

  /// 获取最新 Release
  ///
  /// 对应原项目: private suspend fun getLatestRelease()
  Future<List<AppReleaseInfo>> _getLatestRelease() async {
    // 确定 API URL（对应原项目的 if-else）
    final checkVariant = await _checkVariant;
    // GitHub Releases API：返回单个 release 对象（含 assets 数组），
    // 与 GithubRelease.fromJson 的解析结构一致。
    // beta 变体暂无独立发布渠道，暂指向同一地址。
    final lastReleaseUrl = checkVariant.isBeta()
        ? _latestReleaseUrl
        : _latestReleaseUrl;

    // 发送 HTTP 请求（对应原项目 okHttpClient.newCallResponse）
    final response = await http
        .get(Uri.parse(lastReleaseUrl))
        .timeout(
          const Duration(seconds: 10), // 超时控制（对应原项目 .timeout(10000)）
        );

    // 检查响应状态（对应原项目 if (!res.isSuccessful)）
    if (!_isSuccessful(response.statusCode)) {
      _throwUpdateHttpError(response);
    }

    final body = response.body;
    if (body.isEmpty) {
      throw Exception('获取新版本出错');
    }

    try {
      // 解析 JSON（对应原项目 GSON.fromJsonObject）
      final json = jsonDecode(body) as Map<String, dynamic>;
      final githubRelease = GithubRelease.fromJson(json);

      // 转换为 AppReleaseInfo 列表（对应原项目 .gitReleaseToAppReleaseInfo()）
      final releases = githubRelease.toAppReleaseInfo();

      // 按创建时间降序排序（对应原项目 .sortedByDescending { it.createdAt }）
      releases.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return releases;
    } catch (e) {
      throw Exception('获取新版本出错: $e');
    }
  }

  /// 区分访问被拒（403）与 GitHub 限流（429），并在提供 Retry-After 时显示等待时间
  /// （对应上游 362f96cb6a AppUpdateGitHub.kt）
  static Never _throwUpdateHttpError(http.Response response) {
    final code = response.statusCode;
    if (code == 429) {
      final wait = retryAfterWait(response);
      throw Exception(
        wait == null
            ? 'GitHub 请求限流(429)，请稍后重试'
            : 'GitHub 请求限流(429)，请 $wait 后重试',
      );
    }
    if (code == 403) {
      final wait = retryAfterWait(response);
      throw Exception(
        wait == null ? '访问被拒绝(403)，可能是网络或权限限制' : '访问被拒绝(403)，请 $wait 后重试',
      );
    }
    throw Exception('获取新版本出错($code)');
  }

  static String? retryAfterWait(http.Response response) {
    final raw = response.headers['retry-after'];
    if (raw == null || raw.trim().isEmpty) return null;
    final seconds = int.tryParse(raw.trim());
    if (seconds != null && seconds >= 0) {
      if (seconds < 60) return '$seconds 秒';
      final minutes = (seconds / 60).ceil();
      return '$minutes 分钟';
    }
    final date = DateTime.tryParse(raw.trim());
    if (date != null) {
      final delta = date.difference(DateTime.now().toUtc()).inSeconds;
      if (delta > 0) {
        return delta < 60 ? '$delta 秒' : '${(delta / 60).ceil()} 分钟';
      }
    }
    return null;
  }

  @override
  Future<UpdateInfo> check() async {
    // 获取当前版本号（对应原项目 AppConst.appInfo.versionName）
    final currentVersion = await AppConst.versionName;

    // 获取最新版本列表
    final releases = await _getLatestRelease();

    // 获取检查的变体
    final checkVariant = await _checkVariant;

    // 过滤匹配当前变体的版本（对应原项目 .filter { it.appVariant == checkVariant }）
    final matchingReleases = releases
        .where((release) => release.appVariant == checkVariant)
        .toList();

    // 查找第一个版本号大于当前版本的（对应原项目 .firstOrNull { it.versionName > AppConst.appInfo.versionName }）
    for (final release in matchingReleases) {
      if (_compareVersions(release.versionName, currentVersion) > 0) {
        // 用户点「忽略此版本」后不再提示（对应 isIgnoredAppUpdate）
        if (isIgnoredAppUpdate(
          release.versionName,
          LocalConfig.ignoreUpdateVersion,
        )) {
          throw Exception('已是最新版本');
        }
        // 返回更新信息（对应原项目 AppReleaseInfo.toUpdateInfo）
        return _toUpdateInfo(release, isBeta: false);
      }
    }

    // 如果没有更新的版本，抛出异常（对应原项目 ?: throw NoStackTraceException("已是最新版本")）
    throw Exception('已是最新版本');
  }

  /// 与上游 `AppReleaseInfo.toUpdateInfo()` 对齐：
  /// 正式版走 CDN 主地址 + GitHub 备用 + 两个镜像，测试版只用原地址。
  UpdateInfo _toUpdateInfo(AppReleaseInfo release, {required bool isBeta}) {
    final primaryUrl = isBeta
        ? release.downloadUrl
        : resolveAppUpdateDownloadUrl(release.name, release.downloadUrl);
    final mirrorUrl = isBeta
        ? null
        : resolveAppUpdateMirrorUrl(release.name, primaryUrl);
    return UpdateInfo(
      tagName: release.versionName,
      updateLog: release.note,
      downloadUrl: primaryUrl,
      fileName: release.name,
      backupDownloadUrl: isBeta
          ? null
          : resolveAppUpdateBackupUrl(primaryUrl, release.downloadUrl),
      mirrorDownloadUrl: mirrorUrl,
      alternateMirrorDownloadUrl: isBeta
          ? null
          : resolveAppUpdateAlternateMirrorUrl(
              release.name,
              primaryUrl,
              mirrorUrl,
            ),
      size: 0,
      createdAt: release.createdAt,
      isBeta: isBeta,
    );
  }

  /// 检查最新测试版（对应上游关于页「检查并打开与当前安装包匹配的最新测试版」）
  ///
  /// `/releases/latest` 只返回最新正式版；测试版是 prerelease，需拉取
  /// `/releases` 全量列表后筛 beta 变体（betaRelease / betaReleaseA）。
  @override
  Future<UpdateInfo> checkBeta() async {
    final currentVersion = await AppConst.versionName;
    final response = await http
        .get(Uri.parse(_allReleasesUrl))
        .timeout(const Duration(seconds: 10));
    if (!_isSuccessful(response.statusCode)) {
      _throwUpdateHttpError(response);
    }
    if (response.body.isEmpty) {
      throw Exception('获取新版本出错');
    }
    final List<dynamic> jsonList;
    try {
      jsonList = jsonDecode(response.body) as List<dynamic>;
    } catch (e) {
      throw Exception('获取新版本出错: $e');
    }
    final releases = <AppReleaseInfo>[];
    for (final item in jsonList) {
      if (item is! Map<String, dynamic>) continue;
      try {
        releases.addAll(GithubRelease.fromJson(item).toAppReleaseInfo());
      } catch (_) {
        // 单个 release 解析失败不影响其余
      }
    }
    releases.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final betaReleases = releases
        .where((release) => release.appVariant.isBeta())
        .toList();
    for (final release in betaReleases) {
      if (_compareVersions(release.versionName, currentVersion) > 0) {
        return _toUpdateInfo(release, isBeta: true);
      }
    }
    throw Exception('已是最新版本');
  }

  /// 版本号比较
  ///
  /// 比较两个版本号字符串
  /// 返回: 1 (v1 > v2), 0 (v1 == v2), -1 (v1 < v2)
  ///
  /// 例如:
  /// - "3.99.99" vs "3.99.98" → 1
  /// - "3.99.99" vs "3.99.99" → 0
  /// - "3.99.98" vs "3.99.99" → -1
  int _compareVersions(String v1, String v2) {
    // 分割版本号（对应原项目的字符串比较，但 Dart 需要数值比较）
    final parts1 = v1.split('.').map(_parseIntSafe).toList();
    final parts2 = v2.split('.').map(_parseIntSafe).toList();

    // 取最大长度
    final maxLength = parts1.length > parts2.length
        ? parts1.length
        : parts2.length;

    // 逐段比较
    for (int i = 0; i < maxLength; i++) {
      final p1 = i < parts1.length ? parts1[i] : 0;
      final p2 = i < parts2.length ? parts2[i] : 0;

      if (p1 > p2) return 1;
      if (p1 < p2) return -1;
    }

    return 0;
  }

  /// 安全解析整数
  int _parseIntSafe(String s) {
    return int.tryParse(s) ?? 0;
  }

  /// 检查 HTTP 状态码是否成功
  bool _isSuccessful(int statusCode) {
    return statusCode >= 200 && statusCode < 300;
  }
}
