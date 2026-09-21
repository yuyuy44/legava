import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'config/app_config.dart';

/// 下载保存目录解析
///
/// 各处的下载逻辑（下载服务、WebView 保存图片、书源验证页等）原先各自
/// 调用 `getDownloadsDirectory()`，无法被用户配置，且桌面端与
/// 「数据随程序走」的便携化设计不一致。
///
/// 统一由本类决定：
/// 1. 用户配置了 [AppConfig.downloadPath] → 用它（不存在则创建）
/// 2. 否则桌面端 → 可执行文件所在目录下的 `download` 子目录
/// 3. 否则移动端 → 系统下载目录
class DownloadPathHelper {
  DownloadPathHelper._();

  /// 获取下载目录（不存在时自动创建）
  static Future<Directory> getDownloadDir() async {
    final custom = AppConfig.instance.downloadPath;
    if (custom != null && custom.trim().isNotEmpty) {
      return _ensureExists(Directory(custom.trim()));
    }

    if (Platform.isWindows || Platform.isMacOS) {
      final exeDir = p.dirname(Platform.resolvedExecutable);
      return _ensureExists(Directory(p.join(exeDir, 'download')));
    }

    final systemDir = await getDownloadsDirectory();
    if (systemDir != null) return _ensureExists(systemDir);

    // 兜底：系统下载目录也拿不到时，退回应用支持目录
    return _ensureExists(await getApplicationSupportDirectory());
  }

  /// 默认下载目录（不创建，仅用于设置项里显示提示文案）
  static Future<String> defaultDownloadPath() async {
    if (Platform.isWindows || Platform.isMacOS) {
      return p.join(p.dirname(Platform.resolvedExecutable), 'download');
    }
    return (await getDownloadsDirectory())?.path ?? '';
  }

  static Future<Directory> _ensureExists(Directory dir) async {
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}
