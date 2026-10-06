import 'dart:convert';
import 'dart:math';

import 'entities/index_data.dart';
import 'entities/index_entry.dart';
import 'entities/index_tag.dart';
import 'entities/indx_header.dart';
import 'entities/ptagx.dart';
import 'entities/tagx_header.dart';
import 'entities/tagx_tag.dart';
import 'pdb_file.dart';
import 'utils/byte_buffer_extensions.dart';

/// INDX索引解析器
///
/// 对应原项目: lib/mobi/MobiBook.kt中的getIndexData()及相关方法
///
/// 负责解析MOBI文件中的INDX索引格式，包括：
/// - INDX头部解析
/// - TAGX标签表解析
/// - 索引条目解析
/// - CNCX映射解析
class IndexParser {
  /// PDB文件对象
  final PDBFile pdbFile;

  /// KF8边界偏移量（对应原项目 MobiBook.getRecord 中的 kf8BoundaryOffset）
  final int kf8BoundaryOffset;

  /// 文本字符集（对应原项目 MobiBook.charset，用于CNCX字符串解码）
  final Encoding charset;

  IndexParser(this.pdbFile, [this.kf8BoundaryOffset = 0, Encoding? charset])
      : charset = charset ?? latin1;

  /// 获取索引数据
  ///
  /// [indxIndex] INDX记录的索引
  /// 返回解析后的IndexData对象
  IndexData getIndexData(int indxIndex) {
    // 1. 读取INDX记录（对齐原项目 MobiBook.getRecord: kf8BoundaryOffset + index）
    final indxRecord = pdbFile.getRecordData(kf8BoundaryOffset + indxIndex);

    // 2. 解析INDX头部
    final indx = _readIndxHeader(indxRecord);

    // 3. 定位到TAGX部分
    final tagxBuffer = indxRecord.sublist(indx.length);

    // 4. 解析TAGX头部
    final tagx = _readTagxHeader(tagxBuffer);

    // 5. 解析TAGX标签表
    final tagTable = _readTagxTags(tagx, tagxBuffer);

    // 6. 解析CNCX映射
    final cncx = _readCncx(indxIndex, indx);

    // 7. 遍历所有索引记录
    final table = <IndexEntry>[];

    for (var i = 0; i < indx.numRecords; i++) {
      // 读取每个INDX子记录（对齐原项目 MobiBook.getRecord）
      final indxBuffer = pdbFile.getRecordData(kf8BoundaryOffset + indxIndex + 1 + i);
      final indxHeader = _readIndxHeader(indxBuffer);

      // 读取IDXT偏移量表
      final idxt = _readIdxt(indxBuffer, indxHeader);

      // 解析每个索引条目
      for (var j = 0; j < indxHeader.numRecords; j++) {
        final idxtOffset = idxt[j];
        final entry = _readIndexEntry(indxBuffer, tagx, tagTable, idxtOffset);
        table.add(entry);
      }
    }

    return IndexData(table: table, cncx: cncx);
  }

  /// 读取INDX头部
  IndxHeader _readIndxHeader(List<int> indx) {
    final magic = ByteBufferExtensions.readString(indx, 0, 4);
    if (magic != 'INDX') {
      throw Exception('Invalid INDX record');
    }

    final length = ByteBufferExtensions.readUInt32(indx, 4);
    final type = ByteBufferExtensions.readUInt32(indx, 8);
    final idxt = ByteBufferExtensions.readUInt32(indx, 20);
    final numRecords = ByteBufferExtensions.readUInt32(indx, 24);
    final encoding = ByteBufferExtensions.readUInt32(indx, 28);
    final language = ByteBufferExtensions.readUInt32(indx, 32);
    final total = ByteBufferExtensions.readUInt32(indx, 36);
    final ordt = ByteBufferExtensions.readUInt32(indx, 40);
    final ligt = ByteBufferExtensions.readUInt32(indx, 44);
    final numLigt = ByteBufferExtensions.readUInt32(indx, 48);
    final numCncx = ByteBufferExtensions.readUInt32(indx, 52);

    return IndxHeader(
      magic: magic,
      length: length,
      type: type,
      idxt: idxt,
      numRecords: numRecords,
      encoding: encoding,
      language: language,
      total: total,
      ordt: ordt,
      ligt: ligt,
      numLigt: numLigt,
      numCncx: numCncx,
    );
  }

  /// 读取TAGX头部
  TagxHeader _readTagxHeader(List<int> buffer) {
    final magic = ByteBufferExtensions.readString(buffer, 0, 4);
    if (magic != 'TAGX') {
      throw Exception('Invalid TAGX record');
    }

    final length = ByteBufferExtensions.readUInt32(buffer, 4);
    final numControlBytes = ByteBufferExtensions.readUInt32(buffer, 8);

    return TagxHeader(
      magic: magic,
      length: length,
      numControlBytes: numControlBytes,
    );
  }

  /// 读取TAGX标签表
  List<TagxTag> _readTagxTags(TagxHeader tagx, List<int> tagxBuffer) {
    final numTags = (tagx.length - 12) ~/ 4;
    final tags = <TagxTag>[];

    var pos = 12;
    for (var i = 0; i < numTags; i++) {
      final tag = ByteBufferExtensions.readUInt8(tagxBuffer, pos++);
      final numValues = ByteBufferExtensions.readUInt8(tagxBuffer, pos++);
      final bitmask = ByteBufferExtensions.readUInt8(tagxBuffer, pos++);
      final controlByte = ByteBufferExtensions.readUInt8(tagxBuffer, pos++);

      tags.add(
        TagxTag(
          tag: tag,
          numValues: numValues,
          bitmask: bitmask,
          controlByte: controlByte,
        ),
      );
    }

    return tags;
  }

  /// 读取IDXT偏移量表
  List<int> _readIdxt(List<int> buffer, IndxHeader indxHeader) {
    return ByteBufferExtensions.readUInt16Array(
      buffer,
      indxHeader.idxt + 4,
      indxHeader.numRecords,
    );
  }

  /// 读取索引条目
  IndexEntry _readIndexEntry(
    List<int> indxBuffer,
    TagxHeader tagx,
    List<TagxTag> tagTable,
    int idxtOffset,
  ) {
    final array = indxBuffer;

    // 读取标签长度和名称
    final len = ByteBufferExtensions.readUInt8(indxBuffer, idxtOffset);
    final label = ByteBufferExtensions.readString(
      indxBuffer,
      idxtOffset + 1,
      len,
    );

    // 解析Ptagx列表
    final ptagxs = <Ptagx>[];
    final startPos = idxtOffset + 1 + len;
    var controlByteIndex = 0;
    var pos = startPos + tagx.numControlBytes;

    for (final tag in tagTable) {
      if (tag.controlByte == 1) {
        controlByteIndex++;
        continue;
      }

      final offset = startPos + controlByteIndex;
      var value =
          ByteBufferExtensions.readUInt8(indxBuffer, offset) & tag.bitmask;

      if (value == tag.bitmask) {
        if (_countOneBits(tag.bitmask) > 1) {
          // 多比特值
          var v = 0;
          for (var a = pos; a < min(pos + 4, array.length); a++) {
            final byte = array[a];
            v = (v << 7) | (byte & 0x7F);
            pos++;
            if ((byte & 0x80) != 0) break;
          }
          ptagxs.add(
            Ptagx(tag: tag.tag, tagValueCount: tag.numValues, valueBytes: v),
          );
        } else {
          // 单比特标志
          ptagxs.add(
            Ptagx(tag: tag.tag, tagValueCount: tag.numValues, valueCount: 1),
          );
        }
      } else {
        // 移位提取值
        var mask = tag.bitmask;
        while ((mask & 1) == 0) {
          mask >>= 1;
          value >>= 1;
        }
        ptagxs.add(
          Ptagx(tag: tag.tag, tagValueCount: tag.numValues, valueCount: value),
        );
      }
    }

    // 构建IndexTag列表
    final tags = <IndexTag>[];
    final tagMap = <int, IndexTag>{};

    for (final ptagx in ptagxs) {
      final values = <int>[];

      if (ptagx.valueCount != null) {
        // 固定数量的值
        for (var k = 0; k < ptagx.valueCount! * ptagx.tagValueCount; k++) {
          var v = 0;
          for (var a = pos; a < min(pos + 4, array.length); a++) {
            final byte = array[a];
            v = (v << 7) | (byte & 0x7F);
            pos++;
            if ((byte & 0x80) != 0) break;
          }
          values.add(v);
        }
      } else {
        // 基于字节数的值
        var count = 0;
        while (count < ptagx.valueBytes!) {
          var v = 0;
          for (var a = pos; a < min(pos + 4, array.length); a++) {
            final byte = array[a];
            v = (v << 7) | (byte & 0x7F);
            pos++;
            count++;
            if ((byte & 0x80) != 0) break;
          }
          values.add(v);
        }
      }

      final indexTag = IndexTag(tagId: ptagx.tag, tagValues: values);
      tags.add(indexTag);
      tagMap[indexTag.tagId] = indexTag;
    }

    return IndexEntry(label: label, tags: tags, tagMap: tagMap);
  }

  /// 读取CNCX映射
  Map<int, String> _readCncx(int indxIndex, IndxHeader indx) {
    final cncx = <int, String>{};
    var cncxRecordOffset = 0;

    for (var i = 0; i < indx.numCncx; i++) {
      final record = pdbFile.getRecordData(kf8BoundaryOffset + indxIndex + indx.numRecords + i + 1);
      final array = record;
      var pos = 0;

      while (pos < array.length) {
        final index = pos;
        var value = 0;
        var length = 0;

        // 读取变长整数（字符串长度）
        for (var a = pos; a < min(pos + 4, array.length); a++) {
          final byte = array[a];
          value = (value << 7) | (byte & 0x7F);
          length++;
          if ((byte & 0x80) != 0) break;
        }

        pos += length;

        // 读取字符串（对齐原项目 readString(pos, value, charset)）
        final result = ByteBufferExtensions.readStringWithEncoding(
          record, pos, value, charset,
        );
        pos += value;

        cncx[cncxRecordOffset + index] = result;
      }

      cncxRecordOffset += 0x10000;
    }

    return cncx;
  }

  /// 计算整数中1的位数
  int _countOneBits(int n) {
    var count = 0;
    var value = n;
    while (value > 0) {
      count += value & 1;
      value >>= 1;
    }
    return count;
  }

  @override
  String toString() {
    return 'IndexParser()';
  }
}
