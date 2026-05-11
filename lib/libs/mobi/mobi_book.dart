import 'pdb_file.dart';
import 'entities/mobi_entry_headers.dart';
import 'entities/toc.dart';

/// MOBI书籍基类
///
/// 对应原项目: lib/mobi/MobiBook.kt
///
/// 提供MOBI书籍的通用接口和方法
abstract class MobiBook {
  /// PDB文件对象
  final PDBFile pdbFile;

  /// MOBI条目头部信息
  final MobiEntryHeaders headers;

  /// KF8边界偏移量
  final int kf8BoundaryOffset;

  /// 资源起始位置
  final int resourceStart;

  /// 目录列表（TOC）
  List<TOC> toc = [];

  MobiBook(
    this.pdbFile,
    this.headers,
    this.kf8BoundaryOffset,
    this.resourceStart,
  );

  /// 获取指定索引的记录数据
  List<int> getRecord(int index) {
    return pdbFile.getRecordData(index);
  }

  /// 获取文本内容
  ///
  /// 注意：这是一个抽象方法，必须由子类（KF6Book/KF8Book）实现
  /// - KF6Book: 遍历文本记录并解码
  /// - KF8Book: 使用SKEL/FRAG重组HTML
  String getText() {
    throw UnimplementedError('getText() must be implemented by subclass');
  }

  /// 获取目录
  ///
  /// 注意：这是一个抽象方法，必须由子类（KF6Book/KF8Book）实现
  /// - KF6Book: 解析NCX并转换为TOC
  /// - KF8Book: 解析NCX并使用kindle:pos:fid格式
  dynamic getTableOfContents() {
    throw UnimplementedError(
      'getTableOfContents() must be implemented by subclass',
    );
  }

  /// 获取元数据
  dynamic getMetadata() {
    return headers.mobi;
  }

  /// 关闭书籍（释放资源）
  void close() {
    pdbFile.close();
  }

  @override
  String toString() {
    return 'MobiBook(title: ${headers.mobi.title})';
  }
}
