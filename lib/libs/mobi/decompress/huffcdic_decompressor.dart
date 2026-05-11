import '../entities/mobi_header.dart';
import '../utils/byte_buffer_extensions.dart';
import '../mobi_book.dart';
import 'cdic_data.dart';
import 'decompressor.dart';

/// Huff/cdic解压器
///
/// 对应原项目: lib/mobi/decompress/HuffcdicDecompressor.kt
///
/// 实现Huffman + CDIC字典的复合解压算法
class HuffcdicDecompressor implements Decompressor {
  /// 魔术字（应为"HUFF"）
  final String magic;

  /// 偏移量1
  final int offset1;

  /// 偏移量2
  final int offset2;

  /// 查找表1
  final List<int> table1;

  /// 最小码表
  final List<int> mincodeTable = List<int>.filled(33, 0);

  /// 最大码表
  final List<int> maxcodeTable = List<int>.filled(33, 0);

  /// CDIC字典
  final List<CDICEntry> dictionary = [];

  /// 构造函数
  ///
  /// [mobiBook] MOBI书籍实例（用于读取记录）
  /// [mobiHeader] MOBI头部信息
  factory HuffcdicDecompressor(MobiBook mobiBook, MobiHeader mobiHeader) {
    // 读取HUFF记录
    final huffRecord = mobiBook.getRecord(mobiHeader.huffcdic);
    final magic = ByteBufferExtensions.readString(huffRecord, 0, 4);
    if (magic != 'HUFF') {
      throw Exception('Invalid HUFF record');
    }

    final offset1 = ByteBufferExtensions.readUInt32(huffRecord, 8);
    final offset2 = ByteBufferExtensions.readUInt32(huffRecord, 12);

    // 读取表1（256个整数）
    final table1 = <int>[];
    for (var i = 0; i < 256; i++) {
      table1.add(ByteBufferExtensions.readInt32(huffRecord, offset1 + i * 4));
    }

    // 读取min/max码表
    final mincodeTable = List<int>.filled(33, 0);
    final maxcodeTable = List<int>.filled(33, 0);

    var pos = offset2;
    for (var i = 1; i <= 32; i++) {
      final mincode = ByteBufferExtensions.readUInt32(huffRecord, pos);
      final maxcode = ByteBufferExtensions.readUInt32(huffRecord, pos + 4);
      mincodeTable[i] = (mincode << (32 - i)) & 0xFFFFFFFF;
      maxcodeTable[i] = (((maxcode + 1) << (32 - i)) - 1) & 0xFFFFFFFF;
      pos += 8;
    }

    // 读取CDIC字典
    final dictionary = <CDICEntry>[];
    for (var i = 1; i < mobiHeader.numHuffcdic; i++) {
      final record = mobiBook.getRecord(mobiHeader.huffcdic + i);
      final cdicMagic = ByteBufferExtensions.readString(record, 0, 4);
      if (cdicMagic != 'CDIC') {
        throw Exception('Invalid CDIC record');
      }

      final length = ByteBufferExtensions.readUInt32(record, 4);
      final numEntries = ByteBufferExtensions.readUInt32(record, 8);
      final codeLength = ByteBufferExtensions.readUInt32(record, 12);

      final n = (1 << codeLength).clamp(0, numEntries - dictionary.length);

      var bufferPos = length;
      for (var j = 0; j < n; j++) {
        final offset = ByteBufferExtensions.readUInt16(
          record,
          bufferPos + j * 2,
        );
        final x = ByteBufferExtensions.readUInt16(record, offset);
        final len = x & 0x7fff;
        final decompressed = (x & 0x8000) != 0;
        final data = record.sublist(offset + 2, offset + 2 + len);
        dictionary.add(CDICEntry(data: data, decompressed: decompressed));
      }
    }

    return HuffcdicDecompressor._(
      magic: magic,
      offset1: offset1,
      offset2: offset2,
      table1: table1,
      mincodeTable: mincodeTable,
      maxcodeTable: maxcodeTable,
      dictionary: dictionary,
    );
  }

  /// 私有构造函数
  HuffcdicDecompressor._({
    required this.magic,
    required this.offset1,
    required this.offset2,
    required this.table1,
    required List<int> mincodeTable,
    required List<int> maxcodeTable,
    required List<CDICEntry> dictionary,
  }) {
    // 复制表数据
    for (var i = 0; i < 33 && i < mincodeTable.length; i++) {
      this.mincodeTable[i] = mincodeTable[i];
    }
    for (var i = 0; i < 33 && i < maxcodeTable.length; i++) {
      this.maxcodeTable[i] = maxcodeTable[i];
    }
    this.dictionary.addAll(dictionary);
  }

  @override
  List<int> decompress(List<int> data) {
    final result = <int>[];

    var bitsleft = data.length * 8;
    var pos = 0;
    var x = _readUIntX(data, pos, 8);
    var bitcount = 32;

    while (true) {
      if (bitcount <= 0) {
        pos += 4;
        x = _readUIntX(data, pos, 8);
        bitcount += 32;
      }

      final code = (x >> bitcount) & 0xFFFFFFFF;
      final t1 = table1[(code >> 24) & 0xFF];
      var codelen = t1 & 0x1f;
      var maxcode = (((t1 >> 8) + 1) << (32 - codelen)) - 1;

      if ((t1 & 0x80) == 0) {
        while (code < mincodeTable[codelen]) {
          codelen++;
        }
        maxcode = maxcodeTable[codelen];
      }

      bitcount -= codelen;
      bitsleft -= codelen;

      if (bitsleft < 0) {
        break;
      }

      final index = (maxcode - code) >> (32 - codelen);
      if (index >= 0 && index < dictionary.length) {
        final entry = dictionary[index];
        if (!entry.decompressed) {
          // 递归解压
          entry.data = decompress(entry.data);
          entry.decompressed = true;
        }
        result.addAll(entry.data);
      }
    }

    return result;
  }

  /// 读取可变长度的无符号整数
  int _readUIntX(List<int> buffer, int offset, int maxlen) {
    var value = 0;
    var i = maxlen;
    var bytesLeft = buffer.length - offset;

    while (i-- > 0 && bytesLeft-- > 0) {
      value |= (buffer[offset++] & 0xFF) << (i * 8);
    }

    return value;
  }

  @override
  String toString() {
    return 'HuffcdicDecompressor(magic: $magic, dictionary: ${dictionary.length} entries)';
  }
}
