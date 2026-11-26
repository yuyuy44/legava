/// 更新地址解析（对应上游 AppUpdateSelector.kt）
///
/// 上游对正式版走 CDN 加速，并额外提供备用/GitHub 原始地址与两个镜像；
/// 测试版只用原始地址。这里保持纯函数，便于单测锁定 URL 语义。
library;

/// 正式版主下载地址（CDN），保留 `_._` 分隔的原始文件用原地址
String resolveAppUpdateDownloadUrl(String fileName, String githubUrl) {
  if (fileName.contains('_._')) return githubUrl;
  return 'https://cdn.mgz.la/app/$fileName';
}

/// 镜像 1（与上游 cdn.gigu.edu.kg 一致）
String? resolveAppUpdateMirrorUrl(String fileName, String primaryUrl) {
  if (fileName.contains('_._')) return null;
  final url = 'https://cdn.gigu.edu.kg/app/$fileName';
  return url == primaryUrl ? null : url;
}

/// 镜像 2
String? resolveAppUpdateAlternateMirrorUrl(
  String fileName,
  String primaryUrl,
  String? mirrorUrl,
) {
  if (fileName.contains('_._')) return null;
  final url = 'https://cdn.mgz.edu.kg/app/$fileName';
  return url == primaryUrl || url == mirrorUrl ? null : url;
}

/// GitHub 原始地址作为备用（主地址是 CDN 时才有意义）
String? resolveAppUpdateBackupUrl(String primaryUrl, String githubUrl) {
  return githubUrl == primaryUrl ? null : githubUrl;
}

/// 是否忽略该版本（上游 isIgnoredAppUpdate）
bool isIgnoredAppUpdate(String versionName, String? ignoredVersion) =>
    versionName == ignoredVersion;
