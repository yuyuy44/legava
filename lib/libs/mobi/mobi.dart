/// MOBI模块统一导出文件
///
/// 提供MOBI电子书解析的完整功能
library;

// 工具类
export 'utils/utils.dart';

// 实体类
export 'entities.dart';

// 解压模块
export 'decompress.dart';

// 核心读取器
export 'pdb_file.dart';
export 'mobi_reader.dart';
export 'mobi_book.dart';
export 'kf6_book.dart';
export 'kf8_book.dart';

// INDX索引解析器
export 'index_parser.dart';

// NCX解析器
export 'ncx_parser.dart';
