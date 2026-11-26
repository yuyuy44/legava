/// 应用更新主入口
///
/// 对应原项目: io.legado.app.help.update.AppUpdate.kt
library;

import 'app_update_github.dart';

/// 应用更新管理器
///
/// 对应原项目: object AppUpdate
class AppUpdate {
  /// GitHub 更新检查器（懒加载）
  ///
  /// 对应原项目: val gitHubUpdate: AppUpdateInterface? by lazy { AppUpdateGitHub }
  static AppUpdateGitHub? get gitHubUpdate => AppUpdateGitHub.instance;
}

/// 更新信息
///
/// 对应原项目: data class UpdateInfo
class UpdateInfo {
  /// 版本标签名
  final String tagName;

  /// 更新日志
  final String updateLog;

  /// 下载链接
  final String downloadUrl;

  /// 文件名
  final String fileName;

  /// 备用下载地址（GitHub 原始地址，主地址为 CDN 时）
  final String? backupDownloadUrl;

  /// 备用镜像
  final String? mirrorDownloadUrl;

  /// 第二镜像
  final String? alternateMirrorDownloadUrl;

  /// 包体积（字节）
  final int size;

  /// 发布时间戳
  final int createdAt;

  /// 是否测试版
  final bool isBeta;

  UpdateInfo({
    required this.tagName,
    required this.updateLog,
    required this.downloadUrl,
    required this.fileName,
    this.backupDownloadUrl,
    this.mirrorDownloadUrl,
    this.alternateMirrorDownloadUrl,
    this.size = 0,
    this.createdAt = 0,
    this.isBeta = false,
  });

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'tagName': tagName,
      'updateLog': updateLog,
      'downloadUrl': downloadUrl,
      'fileName': fileName,
      'backupDownloadUrl': backupDownloadUrl,
      'mirrorDownloadUrl': mirrorDownloadUrl,
      'alternateMirrorDownloadUrl': alternateMirrorDownloadUrl,
      'size': size,
      'createdAt': createdAt,
      'isBeta': isBeta,
    };
  }

  /// 从 JSON 创建
  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    return UpdateInfo(
      tagName: json['tagName'] as String,
      updateLog: json['updateLog'] as String,
      downloadUrl: json['downloadUrl'] as String,
      fileName: json['fileName'] as String,
      backupDownloadUrl: json['backupDownloadUrl'] as String?,
      mirrorDownloadUrl: json['mirrorDownloadUrl'] as String?,
      alternateMirrorDownloadUrl: json['alternateMirrorDownloadUrl'] as String?,
      size: json['size'] as int? ?? 0,
      createdAt: json['createdAt'] as int? ?? 0,
      isBeta: json['isBeta'] as bool? ?? false,
    );
  }

  /// 换用另一个下载地址（多下载源菜单）
  UpdateInfo withDownloadUrl(String url) => UpdateInfo(
    tagName: tagName,
    updateLog: updateLog,
    downloadUrl: url,
    fileName: fileName,
    backupDownloadUrl: backupDownloadUrl,
    mirrorDownloadUrl: mirrorDownloadUrl,
    alternateMirrorDownloadUrl: alternateMirrorDownloadUrl,
    size: size,
    createdAt: createdAt,
    isBeta: isBeta,
  );

  @override
  String toString() {
    return 'UpdateInfo(tagName: $tagName, fileName: $fileName)';
  }
}

/// 应用更新接口
///
/// 对应原项目: interface AppUpdateInterface
abstract class AppUpdateInterface {
  /// 检查更新
  ///
  /// 返回更新信息（如果有新版本）
  /// 抛出异常（如果已是最新版本或检查失败）
  ///
  /// 对应原项目: fun check()
  Future<UpdateInfo> check();

  /// 检查最新测试版（对应上游 checkBetaUpdate）
  ///
  /// 默认实现回退到 [check]；支持测试版渠道的实现应覆盖。
  Future<UpdateInfo> checkBeta() => check();
}
