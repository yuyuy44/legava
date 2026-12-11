import 'dart:convert';
import 'dart:typed_data';

import 'mobi_book.dart';
import 'pdb_file.dart';
import 'entities/mobi_entry_headers.dart';
import 'entities/kf8_section.dart';
import 'entities/skeleton.dart';
import 'entities/fragment.dart';
import 'entities/toc.dart';
import 'entities/kf8_pos.dart';
import 'entities/kf8_resource.dart';
import 'decompress/decompressor.dart';
import 'decompress/plain_decompressor.dart';
import 'decompress/lz77_decompressor.dart';
import 'decompress/huffcdic_decompressor.dart';
import 'index_parser.dart';

/// KF8书籍（Kindle Format 8）
///
/// 对应原项目: lib/mobi/KF8Book.kt
///
/// 处理新版Kindle格式的MOBI文件（支持HTML内容）
class KF8Book extends MobiBook {
  /// 解压器
  late final Decompressor decompressor;

  /// INDX索引解析器
  late final IndexParser _indexParser;

  /// SKEL表格
  late final List<Skeleton> skelTable;

  /// FRAG表格
  late final List<Fragment> fragTable;

  /// KF8章节列表
  late final List<KF8Section> sections;

  /// 章节ID映射表（对应原项目 sectionIdMap）
  late final Map<int, List<TOC>> sectionIdMap;

  KF8Book(
    PDBFile pdbFile,
    MobiEntryHeaders headers,
    int kf8BoundaryOffset,
    int resourceStart,
  ) : super(pdbFile, headers, kf8BoundaryOffset, resourceStart) {
    _initDecompressor();
    _indexParser = IndexParser(pdbFile, kf8BoundaryOffset, charset);
    _readFdstTable();
    _readSkelTable();
    _readFragTable();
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
        decompressor = PlainDecompressor();
        break;
      case 2:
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

  /// 读取FDST表（流分布表）（对应原项目 readFdstTable）
  void _readFdstTable() {
    try {
      final kf8Header = headers.kf8;
      if (kf8Header == null) return;

      // 读取FDST记录
      final fdstBuffer = pdbFile.getRecordData(kf8Header.fdst);
      if (fdstBuffer.length < 12) return;

      // 验证魔术字
      final magic = String.fromCharCodes(fdstBuffer.sublist(0, 4));
      if (magic != 'FDST') {
        throw Exception('Missing FDST record');
      }

      // 读取条目数
      final numEntries = _readUInt32(fdstBuffer, 8);

      // 读取起始和结束位置
      final fdstTableStarts = List<int>.filled(numEntries, 0);
      final fdstTableEnds = List<int>.filled(numEntries, 0);

      var pos = 12;
      for (var i = 0; i < numEntries; i++) {
        fdstTableStarts[i] = _readUInt32(fdstBuffer, pos);
        fdstTableEnds[i] = _readUInt32(fdstBuffer, pos + 4);
        pos += 8;
      }
    } catch (e) {
      // 忽略FDST解析错误
    }
  }

  /// 读取32位无符号整数
  int _readUInt32(List<int> buffer, int offset) {
    if (offset + 4 > buffer.length) return 0;
    return (buffer[offset] << 24) |
        (buffer[offset + 1] << 16) |
        (buffer[offset + 2] << 8) |
        buffer[offset + 3];
  }

  /// 读取SKEL表格
  void _readSkelTable() {
    final kf8Header = headers.kf8;
    if (kf8Header == null) {
      skelTable = [];
      return;
    }

    final skelData = _indexParser.getIndexData(kf8Header.skel);

    skelTable = skelData.table.asMap().entries.map((entry) {
      final index = entry.key;
      final indexEntry = entry.value;
      final tagMap = indexEntry.tagMap;

      return Skeleton(
        index: index,
        name: indexEntry.label,
        numFrag: tagMap[6]?.tagValues.length ?? 0,
        offset: tagMap[1]?.tagValues.first ?? 0,
        length: tagMap[6]?.tagValues.first ?? 0,
      );
    }).toList();
  }

  /// 读取FRAG表格
  void _readFragTable() {
    final kf8Header = headers.kf8;
    if (kf8Header == null) {
      fragTable = [];
      return;
    }

    final fragData = _indexParser.getIndexData(kf8Header.frag);

    fragTable = fragData.table.map((indexEntry) {
      final tagMap = indexEntry.tagMap;

      return Fragment(
        index: int.tryParse(indexEntry.label) ?? 0,
        selector: tagMap[2]?.tagValues.first.toString() ?? '',
        insertOffset: tagMap[4]?.tagValues.first ?? 0,
        offset: tagMap[6]?.tagValues.first ?? 0,
        length: (tagMap[6]?.tagValues.length ?? 0) > 1
            ? tagMap[6]!.tagValues[1]
            : 0,
      );
    }).toList();
  }

  /// 处理章节结构
  void _processSections() {
    final sectionsList = <KF8Section>[];

    for (var i = 0; i < skelTable.length; i++) {
      final skel = skelTable[i];
      final last = sectionsList.isNotEmpty ? sectionsList.last : null;

      final fragStart = last?.fragEnd ?? 0;
      final fragEnd = fragStart + skel.numFrag;

      // 确保fragEnd不超过fragTable长度
      final actualFragEnd = fragEnd.clamp(0, fragTable.length);
      final frags = fragTable.sublist(fragStart, actualFragEnd);

      final length =
          skel.length + frags.fold<int>(0, (sum, f) => sum + f.length);
      final totalLength = (last?.totalLength ?? 0) + length;

      final href = frags.isNotEmpty ? _makePosURI(frags.first.index, 0) : '';

      final section = KF8Section(
        index: i,
        skeleton: skel,
        frags: frags,
        fragEnd: fragEnd,
        length: length,
        totalLength: totalLength,
        href: href,
      );

      if (last != null) {
        last.next = section;
      }

      sectionsList.add(section);
    }

    sections = sectionsList;
  }

  /// 生成位置URI
  String _makePosURI(int fid, int off) {
    final encodedFid = fid.toRadixString(32).toUpperCase().padLeft(4, '0');
    final encodedOff = off.toRadixString(32).toUpperCase().padLeft(10, '0');
    return 'kindle:pos:fid:$encodedFid:off:$encodedOff';
  }

  /// 处理NCX目录
  void _processNCX() {
    try {
      // 上游 KF8 与本端 KF6 都从 MOBI 头的 indx 字段读取 NCX INDX；
      // headers.exth['ncx'] 在本端 EXTH 表中并不存在，旧写法会让 KF8 目录为空。
      final ncx = getNCX();
      if (ncx == null || ncx.isEmpty) {
        toc = [];
        return;
      }
      final ncxList = ncx;

      // 转换NCX为TOC（KF8使用kindle:pos:fid格式）
      toc = ncxList.map((ncx) {
        final pos = ncx.pos;
        String href;
        if (pos != null && pos.length >= 2) {
          final fid = pos[0];
          final off = pos[1];
          href = _makePosURI(fid, off);
        } else {
          href = '';
        }

        return TOC(
          label: ncx.label,
          href: href,
          subitems: ncx.children?.map((child) {
            final childPos = child.pos;
            String childHref;
            if (childPos != null && childPos.length >= 2) {
              final childFid = childPos[0];
              final childOff = childPos[1];
              childHref = _makePosURI(childFid, childOff);
            } else {
              childHref = '';
            }
            return TOC(
              label: child.label,
              href: childHref,
              subitems: [], // 简化：不递归
            );
          }).toList(),
        );
      }).toList();
    } catch (e) {
      // 解析失败，返回空目录
      toc = [];
    }
  }

  @override
  String getText() {
    // 完整实现：使用SKEL/FRAG重组HTML（对应原项目 getSectionText）
    final texts = <String>[];

    for (final section in sections) {
      try {
        final text = _getSectionText(section);
        if (text.isNotEmpty) {
          texts.add(text);
        }
      } catch (e) {
        // 跳过错误章节
        continue;
      }
    }

    return texts.join('\n');
  }

  /// 获取章节文本（对应原项目 getSectionText）
  String _getSectionText(KF8Section section) {
    final skel = section.skeleton;
    final frags = section.frags;
    final length = section.length;

    // 获取原始数据
    final raw = _getRaw(skel.offset, length);
    if (raw.isEmpty) return '';

    // 创建骨架缓冲区
    final skeleton = List<int>.filled(raw.length, 0);
    var leftBytes = raw.length;

    // 复制骨架头部
    for (var i = 0; i < skel.length && i < raw.length; i++) {
      skeleton[i] = raw[i];
    }
    leftBytes -= skel.length;

    // 插入片段
    for (final frag in frags) {
      final insertOffset = frag.insertOffset - skel.offset;
      final offset = skel.length + frag.offset;

      // 移动后续内容
      final moveStart = insertOffset;
      final moveEnd = skeleton.length - leftBytes;
      final moveLength = moveEnd - moveStart;

      if (moveLength > 0 && insertOffset + frag.length <= skeleton.length) {
        for (var i = moveLength - 1; i >= 0; i--) {
          final destPos = insertOffset + frag.length + i;
          final srcPos = moveStart + i;
          if (destPos < skeleton.length && srcPos < skeleton.length) {
            skeleton[destPos] = skeleton[srcPos];
          }
        }
      }

      // 复制片段数据
      for (var i = 0; i < frag.length; i++) {
        final srcPos = offset + i;
        final destPos = insertOffset + i;
        if (srcPos < raw.length && destPos < skeleton.length) {
          skeleton[destPos] = raw[srcPos];
        }
      }

      leftBytes -= frag.length;
    }

    // 解码为字符串
    return _decodeText(skeleton);
  }

  /// 获取原始数据（对应原项目 getRaw）
  List<int> _getRaw(int offset, int len) {
    final inputStream = _getTextRecordInputStream();

    // 计算总长度
    var totalLength = 0;
    for (final record in inputStream) {
      totalLength += record.length;
    }

    // 如果超出范围，返回空
    if (offset >= totalLength || len <= 0) {
      return [];
    }

    // 读取指定范围的数据
    final result = <int>[];
    var currentPos = 0;

    for (final record in inputStream) {
      final recordEnd = currentPos + record.length;

      if (currentPos < offset + len && recordEnd > offset) {
        // 计算需要复制的范围
        final startInRecord = offset > currentPos ? offset - currentPos : 0;
        final endInRecord = (offset + len) < recordEnd
            ? (offset + len) - currentPos
            : record.length;

        for (var i = startInRecord; i < endInRecord && i < record.length; i++) {
          result.add(record[i]);
        }
      }

      currentPos = recordEnd;

      if (currentPos >= offset + len) {
        break;
      }
    }

    return result;
  }

  /// 解压后的文本记录缓存。
  ///
  /// 正文切片与骨架拼接会反复访问全部文本记录；每次重新解压会把一章跨
  /// section 的读取变成 N 次全书解压，因此按书籍实例缓存一次。
  List<List<int>>? _decompressedTextRecords;

  /// 获取文本记录输入流
  List<List<int>> _getTextRecordInputStream() {
    final cached = _decompressedTextRecords;
    if (cached != null) return cached;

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

    return _decompressedTextRecords = records;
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

  /// 解析 kindle:pos:fid 格式的 URI（对应原项目 parsePosURI）
  KF8Pos? parsePosURI(String href) {
    final match = RegExp(r'kindle:pos:fid:(\w+):off:(\w+)').firstMatch(href);
    if (match == null) return null;

    final fid = int.tryParse(match.group(1)!, radix: 32);
    final off = int.tryParse(match.group(2)!, radix: 32);

    if (fid == null || off == null) return null;

    return KF8Pos(fid: fid, offset: off);
  }

  /// 根据 href 获取资源（对应原项目 getResourceByHref）
  Uint8List? getResourceByHref(String href) {
    final resource = _parseResourceURI(href);
    if (resource == null) return null;
    if (resource.resourceType == 'flow') return null;

    // resource.id 从 1 开始，数组索引从 0 开始
    return Uint8List.fromList(getResource(resource.id - 1));
  }

  /// 解析 kindle:resource 格式的 URI（对应原项目 parseResourceURI）
  KF8Resource? _parseResourceURI(String href) {
    final match = RegExp(r'kindle:resource:(\w+):id:(\w+):type:(\w+)')
        .firstMatch(href);
    if (match == null) return null;

    final resourceType = match.group(1)!;
    final id = int.tryParse(match.group(2)!, radix: 32);
    final type = match.group(3)!;

    if (id == null) return null;

    return KF8Resource(resourceType: resourceType, id: id, type: type);
  }

  /// 获取资源（对应原项目 MobiBook.getResource）
  @override
  List<int> getResource(int index) {
    final resourceIndex = resourceStart + index;
    if (resourceIndex < 0 || resourceIndex >= pdbFile.recordCount) {
      return [];
    }
    return pdbFile.getRecordData(resourceIndex);
  }

  /// 根据 href 获取章节（对应原项目 getSectionByHref）
  KF8Section? getSectionByHref(String href) {
    final index = _getIndexByHref(href);
    if (index < 0 || index >= sections.length) {
      return null;
    }
    return sections[index];
  }

  /// 根据 href 获取章节索引（对应原项目 getIndexByHref）
  int _getIndexByHref(String href) {
    final pos = parsePosURI(href);
    if (pos == null) return -1;
    return _getIndexByFID(pos.fid);
  }

  /// 根据 FID 获取章节索引（对应原项目 getIndexByFID）
  int _getIndexByFID(int fid) {
    return sections.indexWhere((section) {
      return section.frags.any((frag) => frag.index == fid);
    });
  }

  /// 根据 href 获取文本（对应原项目 getTextByHref）
  String getTextByHref(String href, String nextHref) {
    final pos = parsePosURI(href);
    final nextPos = parsePosURI(nextHref);

    if (pos == null || nextPos == null) return '';

    final index = _getIndexByFID(pos.fid);
    final nextIndex = _getIndexByFID(nextPos.fid);
    final startFid = pos.fid;
    final endFid = (index == nextIndex)
        ? nextPos.fid
        : 2147483647; // Int.MAX_VALUE

    if (index == -1 || nextIndex == -1) return '';

    final section = sections[index];
    final skel = section.skeleton;
    final droppedFrags = section.frags
        .where((f) => f.index < startFid)
        .toList();
    var droppedFragsLength = droppedFrags.fold(0, (sum, f) => sum + f.length);
    final frags = section.frags
        .where((f) => f.index >= startFid && f.index <= endFid)
        .toList();
    final length = skel.length + frags.fold(0, (sum, f) => sum + f.length);
    final raw = _getRaw(skel.offset, section.length);
    final lastFragDroppedLength = (index == nextIndex)
        ? frags.last.length - nextPos.offset
        : 0;

    final skeletonSize = (length - pos.offset - lastFragDroppedLength).toInt();
    final skeleton = Uint8List(skeletonSize > 0 ? skeletonSize : 0);
    var leftBytes = skeleton.length;

    // 复制骨架
    for (var i = 0; i < skel.length && i < raw.length; i++) {
      skeleton[i] = raw[i];
    }
    leftBytes -= skel.length;

    for (var i = 0; i < frags.length; i++) {
      final frag = frags[i];
      final isFirstFrag = i == 0;
      final isLastFrag = i == frags.length - 1;
      final insertOffset = frag.insertOffset - skel.offset - droppedFragsLength;
      final offset = skel.length + frag.offset;

      // 移动数据
      final moveStart = insertOffset;
      final moveEnd = skeleton.length - leftBytes;
      final moveLength = moveEnd - moveStart;

      if (moveLength > 0) {
        for (var j = 0; j < moveLength; j++) {
          skeleton[insertOffset +
                  frag.length -
                  (isFirstFrag ? pos.offset : 0) -
                  (isLastFrag ? lastFragDroppedLength : 0) +
                  j] =
              skeleton[moveStart + j];
        }
      }

      // 复制 fragment 数据
      final copyStart = offset + (isFirstFrag ? pos.offset : 0);
      final copyEnd =
          offset + frag.length - (isLastFrag ? lastFragDroppedLength : 0);

      for (var j = copyStart; j < copyEnd && j < raw.length; j++) {
        final targetIndex = insertOffset + (j - copyStart);
        if (targetIndex >= 0 && targetIndex < skeleton.length) {
          skeleton[targetIndex] = raw[j];
        }
      }

      leftBytes -=
          frag.length -
          (isFirstFrag ? pos.offset : 0) -
          (isLastFrag && index == nextIndex ? nextPos.offset : 0);

      if (isFirstFrag) {
        droppedFragsLength += pos.offset;
      }
    }

    return String.fromCharCodes(skeleton);
  }

  /// 获取章节文本（对应原项目 getSectionText）
  String getSectionText(KF8Section section) {
    final skel = section.skeleton;
    final frags = section.frags;
    final length = section.length;
    final raw = _getRaw(skel.offset, length);
    final skeleton = Uint8List(raw.length);
    var leftBytes = raw.length;

    // 复制骨架
    for (var i = 0; i < skel.length && i < raw.length; i++) {
      skeleton[i] = raw[i];
    }
    leftBytes -= skel.length;

    // 插入 fragments
    for (final frag in frags) {
      final insertOffset = frag.insertOffset - skel.offset;
      final offset = skel.length + frag.offset;

      // 移动数据
      final moveStart = insertOffset;
      final moveEnd = skeleton.length - leftBytes;
      final moveLength = moveEnd - moveStart;

      if (moveLength > 0) {
        for (var j = 0; j < moveLength; j++) {
          skeleton[insertOffset + frag.length + j] = skeleton[moveStart + j];
        }
      }

      // 复制 fragment 数据
      final copyEnd = offset + frag.length;
      for (var j = offset; j < copyEnd && j < raw.length; j++) {
        final targetIndex = insertOffset + (j - offset);
        if (targetIndex >= 0 && targetIndex < skeleton.length) {
          skeleton[targetIndex] = raw[j];
        }
      }

      leftBytes -= frag.length;
    }

    return String.fromCharCodes(skeleton);
  }

  @override
  String toString() {
    return 'KF8Book(title: ${headers.mobi.title}, sections: ${sections.length})';
  }
}
