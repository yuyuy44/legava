/// 远程书籍管理器抽象类 - 对应原 Android 项目的 model/remote/RemoteBookManager.kt
///
/// 定义了远程书籍操作的标准接口
library;

import '../../data/entities/book.dart';
import 'remote_book.dart';

/// 远程书籍管理器抽象类
abstract class RemoteBookManager {
  /// 获取书籍列表（对应原项目 Line 11-12）
  ///
  /// [path] 远程路径
  /// 返回远程书籍列表
  Future<List<RemoteBook>> getRemoteBookList(String path);

  /// 根据书籍地址获取书籍信息（对应原项目 Line 17-18）
  ///
  /// [path] 远程书籍路径
  /// 返回远程书籍信息，如果不存在则返回 null
  Future<RemoteBook?> getRemoteBook(String path);

  /// 下载远程书籍到本地（对应原项目 Line 23-24）
  ///
  /// [remoteBook] 远程书籍信息
  /// 返回下载到本地的文件路径
  Future<String> downloadRemoteBook(RemoteBook remoteBook);

  /// 上传书籍到远程存储（对应原项目 Line 29-30）
  ///
  /// [book] 本地书籍
  Future<void> upload(Book book);

  /// 删除远程书籍（对应原项目 Line 35-36）
  ///
  /// [remoteBookUrl] 远程书籍 URL
  Future<void> delete(String remoteBookUrl);
}
