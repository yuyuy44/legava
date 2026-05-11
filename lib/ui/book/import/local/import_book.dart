import 'dart:io';

/// 导入书籍实体类 - 对应原 Android 项目的 ImportBook.kt
class ImportBook {
  final File file;
  bool isOnBookShelf;

  ImportBook({required this.file, this.isOnBookShelf = false});

  /// 文件名
  String get name => file.path.split('/').last;

  /// 是否为目录
  bool get isDir => file.statSync().type == FileSystemEntityType.directory;

  /// 文件大小
  int get size => isDir ? 0 : file.lengthSync();

  /// 最后修改时间
  DateTime get lastModified => file.lastModifiedSync();

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ImportBook) return false;
    return other.file.path == file.path;
  }

  @override
  int get hashCode => file.path.hashCode;
}
