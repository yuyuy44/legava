import 'dart:convert';

import 'pdb_file.dart';
import 'entities/mobi_entry_headers.dart';
import 'entities/ncx.dart';
import 'entities/toc.dart';
import 'entities/index_data.dart';
// 索引实体（index_entry / index_tag / indx_header / ptagx / tagx_header /
// tagx_tag）与 byte_buffer_extensions 均由 IndexParser 内部使用，此处不重复引入
import 'index_parser.dart';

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

  /// 获取指定索引的记录数据（对应原项目 MobiBook.getRecord）
  ///
  /// 原项目: pdbFile.getRecordData(kf8BoundaryOffset + index)
  List<int> getRecord(int index) {
    return pdbFile.getRecordData(kf8BoundaryOffset + index);
  }

  /// 获取指定索引的资源数据（对应原项目 MobiBook.getResource）
  ///
  /// 原项目: pdbFile.getRecordData(resourceStart + index)
  List<int> getResource(int index) {
    return pdbFile.getRecordData(resourceStart + index);
  }

  /// 文本编码（对应原项目 MobiBook.charset）
  ///
  /// 原项目: 65001 -> UTF_8, 1252 -> windows-1252
  Encoding get charset {
    final encoding = headers.mobi.encoding;
    switch (encoding) {
      case 65001:
        return utf8;
      case 1252:
        return latin1; // windows-1252 的 Dart 近似
      default:
        throw Exception('unknown charset $encoding');
    }
  }

  /// 解码文本（使用正确的字符集）
  String decodeText(List<int> data) {
    try {
      return charset.decode(data);
    } catch (e) {
      // 降级处理：UTF-8 允许畸形
      if (headers.mobi.encoding == 65001) {
        return utf8.decode(data, allowMalformed: true);
      }
      return String.fromCharCodes(data.where((b) => b < 256));
    }
  }

  /// 获取封面图片（对应原项目 MobiBook.getCover）
  ///
  /// 从 EXTH 头中获取封面偏移量，优先使用 coverOffset，其次 thumbnailOffset
  List<int>? getCover() {
    final exth = headers.exth;
    final coverOffset = exth['coverOffset'] as int?;
    final thumbnailOffset = exth['thumbnailOffset'] as int?;

    if (coverOffset != null && coverOffset != -1) {
      return getResource(coverOffset);
    }
    if (thumbnailOffset != null && thumbnailOffset != -1) {
      return getResource(thumbnailOffset);
    }
    return null;
  }

  /// 获取NCX导航数据（对应原项目 MobiBook.getNCX）
  ///
  /// 使用 INDX 二进制格式解析导航索引
  List<NCX>? getNCX() {
    final indxIndex = headers.mobi.indx;
    if (indxIndex == -1) {
      return null;
    }
    final indexData = getIndexData(indxIndex);

    final items = <NCX>[];
    for (var index = 0; index < indexData.table.length; index++) {
      final indexEntry = indexData.table[index];
      final tagMap = indexEntry.tagMap;

      items.add(NCX(
        index: index,
        offset: tagMap[1]?.tagValues.firstOrNull,
        size: tagMap[2]?.tagValues.firstOrNull,
        label: _cncxLookup(indexData, tagMap[3]?.tagValues.firstOrNull ?? -1),
        headingLevel: tagMap[4]?.tagValues.firstOrNull,
        pos: tagMap[6]?.tagValues,
        parent: tagMap[21]?.tagValues.firstOrNull,
        firstChild: tagMap[22]?.tagValues.firstOrNull,
        lastChild: tagMap[23]?.tagValues.firstOrNull,
      ));
    }

    // 构建父子关系（对应原项目 parentItemMap + getChildren）
    final parentItemMap = <int, List<NCX>>{};

    for (final item in items) {
      final parent = item.parent;
      if (parent == null) continue;
      parentItemMap.putIfAbsent(parent, () => []).add(item);
    }

    NCX getChildren(NCX item) {
      if (item.firstChild == null) return item;
      final children = parentItemMap[item.index];
      if (children != null) {
        item.children = children.map(getChildren).toList();
      }
      return item;
    }

    return items.where((it) => it.headingLevel == 0).map(getChildren).toList();
  }

  /// 获取索引数据（对应原项目 MobiBook.getIndexData）
  ///
  /// 委托给 IndexParser，传入 kf8BoundaryOffset
  IndexData getIndexData(int indxIndex) {
    final parser = IndexParser(pdbFile, kf8BoundaryOffset, charset);
    return parser.getIndexData(indxIndex);
  }

  /// CNCX 查找（从 IndexData 的 cncx 映射中获取字符串）
  String _cncxLookup(IndexData indexData, int cncxIndex) {
    if (cncxIndex < 0) return '';
    return indexData.cncx[cncxIndex] ?? '';
  }

  /// 获取文本内容
  ///
  /// 抽象方法，由子类实现
  /// - KF6Book: 遍历文本记录并解码
  /// - KF8Book: 使用SKEL/FRAG重组HTML
  String getText();

  /// 获取目录
  ///
  /// 抽象方法，由子类实现
  /// - KF6Book: 解析NCX并转换为TOC
  /// - KF8Book: 解析NCX并使用kindle:pos:fid格式
  dynamic getTableOfContents();

  /// 获取元数据（对应原项目 MobiBook.metadata）
  ///
  /// 返回包含 title/author/description 等信息的映射
  Map<String, dynamic> getMetadata() {
    final exth = headers.exth;
    return {
      'title': (exth['title'] as String?) ?? headers.mobi.title,
      'author': exth['creator'] as List<String>?,
      'description': exth['description'] as String? ?? '',
    };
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
