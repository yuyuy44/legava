import 'dart:convert';
import 'dart:typed_data';

import 'mobi_book.dart';
import 'entities/kf6_section.dart';
import 'entities/toc.dart';
import 'decompress/decompressor.dart';
import 'decompress/plain_decompressor.dart';
import 'decompress/lz77_decompressor.dart';
import 'decompress/huffcdic_decompressor.dart';
import 'ncx_parser.dart';

/// KF6书籍（Kindle Format 6）
///
/// 对应原项目: lib/mobi/KF6Book.kt
///
/// 处理旧版Kindle格式的MOBI文件
class KF6Book extends MobiBook {
  /// 解压器
  late final Decompressor decompressor;

  /// KF6章节列表
  late final List<KF6Section> sections;

  /// 章节ID映射表（对应原项目 sectionIdMap）
  late final Map<int, List<TOC>> sectionIdMap;

  KF6Book(
    super.pdbFile,
    super.headers,
    super.kf8BoundaryOffset,
    super.resourceStart,
  ) {
    _initDecompressor();
    _processSections();
    _processNCX();
    _processSectionsMap(); // 构建章节ID映射表
  }

  /// 初始化解压器
  void _initDecompressor() {
    final compression = headers.palmdoc.compression;
    final textRecordSize = headers.palmdoc.recordSize;

    switch (compression) {
      case 1:
        // 无压缩
        decompressor = PlainDecompressor();
        break;
      case 2:
        // LZ77压缩
        decompressor = Lz77Decompressor(textRecordSize);
        break;
      case 17480:
        // Huff/cdic压缩（对应原项目 MobiBook.kt L53）
        decompressor = HuffcdicDecompressor(this, headers.mobi);
        break;
      default:
        throw Exception('Unknown compression type: $compression');
    }
  }

  /// 处理章节结构（对应原项目 processSections）
  void _processSections() {
    final sections = <KF6Section>[];

    // 分页符正则（对应原项目 mbpPagebreakRegex）
    final pagebreakPattern = RegExp(
      r'<\s*(?:mbp:)?pagebreak[^>]*>',
      caseSensitive: false,
    );

    // 获取文本记录输入流
    final inputStream = _getTextRecordInputStream();
    final available = inputStream.length;

    var buffer = StringBuffer();
    var droppedOffset = 0;
    var nextStart = 0;
    var position = 0;

    // 读取所有文本
    for (final record in inputStream) {
      buffer.write(String.fromCharCodes(record));
    }

    final content = buffer.toString();

    // 查找所有分页符
    final matches = pagebreakPattern.allMatches(content).toList();

    for (var i = 0; i < matches.length; i++) {
      final match = matches[i];
      final start = nextStart;
      final end = match.start + droppedOffset;
      nextStart = match.end + droppedOffset;
      position = match.end;
      final length = end - start;
      final href = 'filepos:${start.toString().padLeft(10, '0')}';

      final section = KF6Section(
        index: sections.length,
        start: start,
        end: end,
        length: length,
        href: href,
      );

      sections.add(section);
    }

    // 添加最后一个章节
    if (nextStart > 0) {
      final start = nextStart;
      final length = available - start;
      final href = 'filepos:${start.toString().padLeft(10, '0')}';

      final section = KF6Section(
        index: sections.length,
        start: start,
        end: available,
        length: length,
        href: href,
      );

      sections.add(section);
    }

    this.sections = sections;
  }

  /// 获取文本记录输入流（对应原项目 getTextRecordInputStream）
  List<List<int>> _getTextRecordInputStream() {
    final palmdoc = headers.palmdoc;
    final records = <List<int>>[];

    for (var i = 1; i <= palmdoc.numTextRecords; i++) {
      try {
        final record = getRecord(i);
        if (record.isEmpty) continue;

        final decompressed = decompressor.decompress(record);
        if (decompressed.isNotEmpty) {
          records.add(decompressed);
        }
      } catch (e) {
        continue;
      }
    }

    return records;
  }

  /// 处理NCX目录
  void _processNCX() {
    try {
      // 尝试从 EXTH 获取 NCX 记录索引
      final ncxIndex = headers.exth['ncx'] as int?;
      if (ncxIndex == null || ncxIndex == -1) {
        toc = [];
        return;
      }

      // 读取 NCX 记录
      final ncxRecord = getRecord(ncxIndex);
      if (ncxRecord.isEmpty) {
        toc = [];
        return;
      }

      // 解析 NCX
      final ncxList = NcxParser.parseNcx(ncxRecord);
      toc = NcxParser.ncxToToc(ncxList);
    } catch (e) {
      // 解析失败，返回空目录
      toc = [];
    }
  }

  /// 构建章节 ID 映射表（对应原项目 processSectionsMap）
  void _processSectionsMap() {
    sectionIdMap = {};
    if (toc.isEmpty) {
      return;
    }

    void fmap(TOC item) {
      final index = _getIndexByHref(item.href);
      if (index == -1) return;
      final array = sectionIdMap.putIfAbsent(index, () => []);
      array.add(item);
      item.subitems?.forEach(fmap);
    }

    toc.forEach(fmap);
  }

  /// 根据 href 获取章节索引（对应原项目 getIndexByHref）
  int _getIndexByHref(String href) {
    final fileposMatch = RegExp(r'filepos:(\d+)').firstMatch(href);
    if (fileposMatch == null) return -1;

    final filepos = int.tryParse(fileposMatch.group(1)!);
    if (filepos == null) return -1;

    return sections.indexWhere((section) => section.end > filepos);
  }

  /// 根据 href 获取资源（对应原项目 getResourceByHref）
  Uint8List? getResourceByHref(String href) {
    final recindexMatch = RegExp(r'recindex:(\d+)').firstMatch(href);
    if (recindexMatch == null) return null;

    final recindex = int.tryParse(recindexMatch.group(1)!);
    if (recindex == null) return null;

    // recindex 从 1 开始，数组索引从 0 开始
    return Uint8List.fromList(getResource(recindex - 1));
  }

  /// 获取资源（对应原项目 MobiBook.getResource）
  List<int> getResource(int index) {
    final resourceIndex = resourceStart + index;
    if (resourceIndex < 0 || resourceIndex >= pdbFile.recordCount) {
      return [];
    }
    return pdbFile.getRecordData(resourceIndex);
  }

  /// 获取章节文本（对应原项目 getSectionText）
  String getSectionText(KF6Section section) {
    final inputStream = _getTextRecordInputStream();

    // 计算总长度
    var totalLength = 0;
    for (final record in inputStream) {
      totalLength += record.length;
    }

    // 如果超出范围，返回空
    if (section.start >= totalLength || section.length <= 0) {
      return '';
    }

    // 读取指定范围的数据
    final result = <int>[];
    var currentPos = 0;

    for (final record in inputStream) {
      final recordEnd = currentPos + record.length;

      if (currentPos < section.start + section.length &&
          recordEnd > section.start) {
        // 计算需要复制的范围
        final startInRecord = section.start > currentPos
            ? section.start - currentPos
            : 0;
        final endInRecord = (section.start + section.length) < recordEnd
            ? (section.start + section.length) - currentPos
            : record.length;

        for (var i = startInRecord; i < endInRecord && i < record.length; i++) {
          result.add(record[i]);
        }
      }

      currentPos = recordEnd;

      if (currentPos >= section.start + section.length) {
        break;
      }
    }

    // 解码文本
    return _decodeText(result);
  }

  /// 根据 href 获取章节（对应原项目 getSectionByHref）
  KF6Section? getSectionByHref(String href) {
    final index = _getIndexByHref(href);
    if (index < 0 || index >= sections.length) {
      return null;
    }
    return sections[index];
  }

  @override
  String getText() {
    final texts = <String>[];
    final palmdoc = headers.palmdoc;

    // 遍历所有文本记录
    for (var i = 1; i <= palmdoc.numTextRecords; i++) {
      try {
        final record = getRecord(i);
        if (record.isEmpty) continue;

        final decompressed = decompressor.decompress(record);
        if (decompressed.isEmpty) continue;

        // 根据编码解码文本
        final text = _decodeText(decompressed);
        if (text.isNotEmpty) {
          texts.add(text);
        }
      } catch (e) {
        // 跳过错误记录
        continue;
      }
    }

    return texts.join('\n');
  }

  /// 解码文本
  String _decodeText(List<int> data) {
    final encoding = headers.mobi.encoding;
    try {
      switch (encoding) {
        case 65001: // UTF-8
          return utf8.decode(data, allowMalformed: true);
        case 1252: // Windows-1252
          return latin1.decode(data);
        default:
          return utf8.decode(data, allowMalformed: true);
      }
    } catch (e) {
      return String.fromCharCodes(data.where((b) => b < 128));
    }
  }

  @override
  dynamic getTableOfContents() {
    // 返回toc列表
    return toc;
  }

  @override
  String toString() {
    return 'KF6Book(title: ${headers.mobi.title}, sections: ${sections.length}, toc: ${toc.length})';
  }
}
