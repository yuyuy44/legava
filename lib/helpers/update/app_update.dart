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

  UpdateInfo({
    required this.tagName,
    required this.updateLog,
    required this.downloadUrl,
    required this.fileName,
  });

  /// 转换为 JSON
  Map<String, dynamic> toJson() {
    return {
      'tagName': tagName,
      'updateLog': updateLog,
      'downloadUrl': downloadUrl,
      'fileName': fileName,
    };
  }

  /// 从 JSON 创建
  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    return UpdateInfo(
      tagName: json['tagName'] as String,
      updateLog: json['updateLog'] as String,
      downloadUrl: json['downloadUrl'] as String,
      fileName: json['fileName'] as String,
    );
  }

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
