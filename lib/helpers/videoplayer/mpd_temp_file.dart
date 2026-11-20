import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../../utils/app_paths.dart';

/// MPD(DASH) 清单文本落盘（对应上游 VideoPlay.kt 的 mpd 分支）
///
/// 上游：正文以 `<` 开头时视为 MPD 文本，按内容 MD5 命名写入
/// `cache/video_temp/<md5>.mpd`，再以 `file://` 交给 ExoPlayer。
/// 本端 video_player/media_kit 同样支持 file:// 播放本地 mpd，
/// 因此直接对齐该策略——比 URL 代理重写简单且无需真机调清单。
class MpdTempFile {
  MpdTempFile._();

  static const String _folder = 'video_temp';

  /// 判断正文是否是 MPD 文本（上游 content.startsWith("<")）
  static bool isMpdText(String content) => content.trimLeft().startsWith('<');

  /// 内容寻址文件名：正文 MD5 + .mpd
  static String fileName(String content) => '${_md5Hex(content)}.mpd';

  /// 把 MPD 文本落盘，返回 file:// URL
  static Future<String> write(String content) async {
    final dir = await AppPaths.ensureSub(_folder);
    final file = File('$dir/${fileName(content)}');
    await file.writeAsString(content);
    return 'file://${file.path}';
  }

  /// 清理全部临时 mpd（上游 needClearTemp 语义）
  static Future<void> clearAll() async {
    final dir = Directory(await AppPaths.ensureSub(_folder));
    if (!await dir.exists()) return;
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.mpd')) {
        await entity.delete();
      }
    }
  }

  static String _md5Hex(String text) => md5.convert(utf8.encode(text)).toString();
}
