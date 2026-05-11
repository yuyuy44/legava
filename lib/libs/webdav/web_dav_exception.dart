/// WebDAV异常类
///
/// 对应原项目: lib/webdav/WebDavException.kt
///
/// 用于WebDAV操作中的错误处理
///
/// 注意：原项目中 override fillInStackTrace() 返回 this 以提高性能
/// Dart 中无法覆盖此行为，但异常对象本身已经足够轻量
library;

/// WebDAV基础异常
class WebDavException implements Exception {
  final String message;

  const WebDavException(this.message);

  @override
  String toString() => 'WebDavException: $message';
}

/// 对象未找到异常
class ObjectNotFoundException extends WebDavException {
  const ObjectNotFoundException(super.message);

  @override
  String toString() => 'ObjectNotFoundException: $message';
}
