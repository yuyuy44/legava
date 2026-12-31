/// 备份单文件识别（对齐上游 Backup.kt 的备份文件清单）
///
/// 与 [Backup.backupFileNames] 共享同一份名单，避免两处规则分叉；
/// 分享导入与内部文件管理器命中这些文件名时按「恢复备份」处理，
/// 支持非 zip 的单文件恢复（如 bookshelf.json、bookmark.json、
/// themeConfig.json、readConfig.json、config.xml 等）。
library;

import 'backup.dart';

bool isBackupFileName(String fileName) {
  final lower = fileName.toLowerCase();
  return Backup.backupFileNames.any((name) => name.toLowerCase() == lower);
}

/// 备份 JSON 单文件（XML 偏好备份另由 [isBackupFileName] 覆盖）
bool isBackupJsonFileName(String fileName) =>
    fileName.toLowerCase().endsWith('.json') && isBackupFileName(fileName);
