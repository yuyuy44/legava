/// UMD (Universal Mobile Device) 格式解析库
///
/// 手动实现 me.ag2s.umdlib 库的 Dart 版本，完全对齐原项目
///
/// 参考资源：
/// - 原项目 umdlib 源码: legado/modules/book/src/main/java/me/ag2s/umdlib/
/// - UMD 格式规范: http://blog.sina.com.cn/s/blog_7c8dc2d501018o5d.html
library;

export 'umd_parse.dart';
export 'umd_reader.dart';
export 'stream_reader.dart';
export 'domain/umd_book.dart';
export 'domain/umd_header.dart';
export 'domain/umd_chapters.dart';
export 'domain/umd_cover.dart';
export 'utils/umd_utils.dart';
