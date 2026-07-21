/// WebDAV模块统一导出
///
/// 使用示例：
/// ```dart
/// import 'package:legava_flutter/libs/webdav.dart';
///
/// final auth = Authorization(username: 'user', password: 'pass');
/// final webDav = WebDav('https://dav.example.com/', auth);
/// final files = await webDav.listFiles();
/// ```
library;

export 'authorization.dart';
export 'web_dav.dart';
export 'web_dav_exception.dart';
export 'web_dav_file.dart';
export 'web_dav_xml_utils.dart';
