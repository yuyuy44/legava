/// 是否把备份上传到 WebDAV（可单测的纯函数）
library;

bool shouldUploadBackupToWebDav({
  required String backupScope,
  required bool autoBackupWebDav,
  required bool lanTransfer,
}) {
  return backupScope != 'local' && autoBackupWebDav && !lanTransfer;
}
