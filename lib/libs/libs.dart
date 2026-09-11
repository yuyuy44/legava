/// Libs模块统一导出
///
/// 包含从原项目迁移的核心库模块
///
/// 使用示例：
/// ```dart
/// import 'package:legava_flutter/libs.dart';
///
/// // WebDAV
/// final webDav = WebDav(url, auth);
///
/// // UMD
/// final umdBook = UmdParse.parse('path/to/book.umd');
///
/// // MOBI
/// final mobiBook = MobiBook(file);
/// ```
library;

// WebDAV模块
export 'webdav/webdav.dart';

// UMD模块
export 'umd/umd.dart';

// MOBI模块（libs/mobi/，40 个文件，已实现并接线）
export 'mobi/mobi.dart';
