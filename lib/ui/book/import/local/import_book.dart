import 'dart:io';

/// 导入书籍实体类 - 对应原 Android 项目的 ImportBook.kt
class ImportBook {
  final File file;
  bool isOnBookShelf;

  ImportBook({required this.file, this.isOnBookShelf = false});

  /// 缓存的文件属性。
  ///
  /// isDir / size / lastModified 三个 getter 原本各自发起一次同步系统调用
  /// （statSync / lengthSync / lastModifiedSync），而它们是在列表 item 构建期间
  /// 被调用的，意味着每个 tile 每次 rebuild 都会产生 3 次 syscall，滚动与选中
  /// 刷新会把它放大几十倍。这里改为惰性 stat 一次后复用结果。
  bool? _isDir;
  int? _size;
  DateTime? _lastModified;
  bool _statLoaded = false;

  void _loadStat() {
    if (_statLoaded) return;
    _statLoaded = true;
    try {
      final stat = file.statSync();
      // 注意：文件不存在时 statSync 不抛异常，而是返回 type == notFound
      // 且 size == -1。直接把 -1 透出去会让 UI 显示负数大小，这里统一降级。
      final notFound = stat.type == FileSystemEntityType.notFound;
      _isDir = !notFound && stat.type == FileSystemEntityType.directory;
      _size = notFound ? 0 : stat.size;
      _lastModified = stat.modified;
    } catch (_) {
      // 无权限或路径非法
      _isDir = false;
      _size = 0;
      _lastModified = DateTime.fromMillisecondsSinceEpoch(0);
    }
  }

  /// 预取文件属性。
  ///
  /// 在扫描目录时批量调用，把 stat 的开销前移，避免首个 item 构建时才集中触发。
  void prefetchStat() => _loadStat();

  /// 文件名
  String get name => file.path.split('/').last;

  /// 是否为目录
  bool get isDir {
    _loadStat();
    return _isDir!;
  }

  /// 文件大小
  int get size {
    _loadStat();
    return _isDir! ? 0 : _size!;
  }

  /// 最后修改时间
  DateTime get lastModified {
    _loadStat();
    return _lastModified!;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ImportBook) return false;
    return other.file.path == file.path;
  }

  @override
  int get hashCode => file.path.hashCode;
}
