/// Legado 异常类统一导出
/// 
/// 使用示例：
/// ```dart
/// import '../exceptions/exceptions.dart';
/// 
/// throw ContentEmptyException('章节内容为空');
/// ```
library;

export 'no_stack_trace_exception.dart';
export 'concurrent_exception.dart';
export 'content_empty_exception.dart';
export 'toc_empty_exception.dart';
export 'empty_file_exception.dart';
export 'invalid_books_dir_exception.dart';
export 'no_books_dir_exception.dart';
export 'regex_timeout_exception.dart';
