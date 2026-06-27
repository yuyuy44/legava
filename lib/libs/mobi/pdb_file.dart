import 'dart:io';
import 'utils/byte_buffer_extensions.dart';

/// PDB文件读取器
///
/// 对应原项目: lib/mobi/PDBFile.kt
///
/// 读取Palm Database格式的文件，提取记录偏移量和元数据
class PDBFile {
  /// 文件路径
  final String filePath;

  /// 文件数据
  late final List<int> _fileData;

  /// 记录偏移量数组
  late final List<int> offsets;

  /// 文件名
  late final String name;

  /// 文件类型
  late final String type;

  /// 创建者
  late final String creator;

  /// 记录数量
  late final int recordCount;

  /// 异步创建 PDBFile（对应原项目 PDBFile 构造，但使用 async I/O 避免阻塞主 isolate）
  ///
  /// 原项目使用同步 FileChannel + ByteBuffer 在 Dispatchers.IO 后台线程读取；
  /// Flutter 主 isolate 同步读取会阻塞 UI，故改为 async factory。
  static Future<PDBFile> create(String filePath) async {
    final pdb = PDBFile._internal(filePath);
    await pdb._loadFile();
    return pdb;
  }

  PDBFile._internal(this.filePath);

  /// 从字节数据构造（用于测试，保持同步）
  PDBFile.fromData(List<int> data) : filePath = '' {
    _fileData = data;
    _parseHeader();
  }

  /// 加载文件数据（异步，避免阻塞主 isolate）
  Future<void> _loadFile() async {
    final file = File(filePath);
    _fileData = await file.readAsBytes();
    _parseHeader();
  }

  /// 解析PDB文件头
  void _parseHeader() {
    // 读取前79字节的头部信息
    name = ByteBufferExtensions.readString(_fileData, 0, 32);
    type = ByteBufferExtensions.readString(_fileData, 60, 4);
    creator = ByteBufferExtensions.readString(_fileData, 64, 4);
    recordCount = ByteBufferExtensions.readUInt16(_fileData, 76);

    // 读取记录偏移量表（每条记录8字节）
    offsets = [];
    for (var i = 0; i < recordCount; i++) {
      final offset = ByteBufferExtensions.readUInt32(_fileData, 78 + i * 8);
      offsets.add(offset);
    }
  }

  /// 获取指定索引的记录数据
  ///
  /// [index] 记录索引
  /// 返回记录的字节数据
  List<int> getRecordData(int index) {
    if (index < 0 || index >= recordCount) {
      throw RangeError(
        'Record index $index out of bounds (0-${recordCount - 1})',
      );
    }

    // 计算记录长度
    final startOffset = offsets[index];
    final endOffset = (index + 1 < offsets.length)
        ? offsets[index + 1]
        : _fileData.length;
    final length = endOffset - startOffset;

    // 提取记录数据
    return _fileData.sublist(startOffset, startOffset + length);
  }

  /// 关闭文件（释放资源）
  void close() {
    // Dart中无需显式关闭，垃圾回收会自动处理
  }

  @override
  String toString() {
    return 'PDBFile(name: $name, type: $type, creator: $creator, records: $recordCount)';
  }
}
