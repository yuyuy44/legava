/// TTF字体查询器
/// 
/// 对应原项目: model/analyzeRule/QueryTTF.java (1056行)
/// 
/// 完整的TTF字体文件解析器，支持：
/// - TTF文件格式解析
/// - 字符映射表（cmap）解析
/// - 字形数据（glyf）解析
/// - Unicode到字形索引的映射查询
/// 
/// 参考文档: https://learn.microsoft.com/zh-cn/typography/opentype/spec/otff
library;

import 'dart:typed_data';

/// TTF字体查询器
class QueryTTF {
  /// 文件头
  late final _Header _fileHeader;
  
  /// 数据表目录
  final Map<String, _Directory> _directories = {};
  
  /// name表
  late final _NameLayout _name;
  
  /// head表
  late final _HeadLayout _head;
  
  /// maxp表
  late final _MaxpLayout _maxp;
  
  /// cmap表
  late final _CmapLayout _cmap;
  
  /// loca表 - 字形轮廓数据索引
  late List<int> _loca;
  
  /// glyf表 - 字形轮廓数据数组
  late List<_GlyfLayout?> _glyfArray;
  
  /// Unicode到字形索引的映射
  final Map<int, int> _unicodeToGlyphId = {};
  
  /// Unicode到字形数据的映射
  final Map<int, String> _unicodeToGlyph = {};
  
  /// 字形数据到Unicode的映射
  final Map<String, int> _glyphToUnicode = {};
  
  /// 构造函数
  /// 
  /// [buffer] TTF字体二进制数据
  QueryTTF(Uint8List buffer) {
    _fileHeader = _Header();
    _name = _NameLayout();
    _head = _HeadLayout();
    _maxp = _MaxpLayout();
    _cmap = _CmapLayout();
    
    _parse(buffer);
  }
  
  /// 解析TTF文件
  void _parse(Uint8List buffer) {
    final reader = _BufferReader(buffer, 0);
    
    // 读取文件头
    _fileHeader.sfntVersion = reader.readUInt32();
    _fileHeader.numTables = reader.readUInt16();
    _fileHeader.searchRange = reader.readUInt16();
    _fileHeader.entrySelector = reader.readUInt16();
    _fileHeader.rangeShift = reader.readUInt16();
    
    // 读取目录
    for (int i = 0; i < _fileHeader.numTables; ++i) {
      final d = _Directory();
      d.tableTag = String.fromCharCodes(reader.readByteArray(4));
      d.checkSum = reader.readUInt32();
      d.offset = reader.readUInt32();
      d.length = reader.readUInt32();
      _directories[d.tableTag] = d;
    }
    
    // 解析各个表
    _readNameTable(buffer);
    _readHeadTable(buffer);
    _readCmapTable(buffer);
    _readLocaTable(buffer);
    _readMaxpTable(buffer);
    _readGlyfTable(buffer);
    
    // 建立Unicode与Glyph映射表
    _buildUnicodeGlyphMapping();
  }
  
  /// 读取name表
  void _readNameTable(Uint8List buffer) {
    final dataTable = _directories['name'];
    if (dataTable == null) return;
    
    final reader = _BufferReader(buffer, dataTable.offset);
    _name.format = reader.readUInt16();
    _name.count = reader.readUInt16();
    _name.stringOffset = reader.readUInt16();
    
    for (int i = 0; i < _name.count; ++i) {
      final record = _NameRecord();
      record.platformID = reader.readUInt16();
      record.encodingID = reader.readUInt16();
      record.languageID = reader.readUInt16();
      record.nameID = reader.readUInt16();
      record.length = reader.readUInt16();
      record.offset = reader.readUInt16();
      _name.records.add(record);
    }
  }
  
  /// 读取head表
  void _readHeadTable(Uint8List buffer) {
    final dataTable = _directories['head'];
    if (dataTable == null) return;
    
    final reader = _BufferReader(buffer, dataTable.offset);
    _head.majorVersion = reader.readUInt16();
    _head.minorVersion = reader.readUInt16();
    _head.fontRevision = reader.readUInt32();
    _head.checkSumAdjustment = reader.readUInt32();
    _head.magicNumber = reader.readUInt32();
    _head.flags = reader.readUInt16();
    _head.unitsPerEm = reader.readUInt16();
    _head.created = reader.readUInt64();
    _head.modified = reader.readUInt64();
    _head.xMin = reader.readInt16();
    _head.yMin = reader.readInt16();
    _head.xMax = reader.readInt16();
    _head.yMax = reader.readInt16();
    _head.macStyle = reader.readUInt16();
    _head.lowestRecPPEM = reader.readUInt16();
    _head.fontDirectionHint = reader.readInt16();
    _head.indexToLocFormat = reader.readInt16();
    _head.glyphDataFormat = reader.readInt16();
  }
  
  /// 读取loca表
  void _readLocaTable(Uint8List buffer) {
    final dataTable = _directories['loca'];
    if (dataTable == null) return;
    
    final reader = _BufferReader(buffer, dataTable.offset);
    if (_head.indexToLocFormat == 0) {
      _loca = reader.readUInt16Array(dataTable.length ~/ 2);
      // 当loca表数据长度为Uint16时，需要翻倍
      for (var i = 0; i < _loca.length; i++) {
        _loca[i] *= 2;
      }
    } else {
      _loca = reader.readInt32Array(dataTable.length ~/ 4);
    }
  }
  
  /// 读取cmap表
  void _readCmapTable(Uint8List buffer) {
    final dataTable = _directories['cmap'];
    if (dataTable == null) return;
    
    final reader = _BufferReader(buffer, dataTable.offset);
    _cmap.version = reader.readUInt16();
    _cmap.numTables = reader.readUInt16();
    
    for (int i = 0; i < _cmap.numTables; ++i) {
      final record = _CmapRecord();
      record.platformID = reader.readUInt16();
      record.encodingID = reader.readUInt16();
      record.offset = reader.readUInt32();
      _cmap.records.add(record);
    }
    
    for (final formatTable in _cmap.records) {
      final fmtOffset = formatTable.offset;
      if (_cmap.tables.containsKey(fmtOffset)) continue;
      
      reader.position = dataTable.offset + fmtOffset;
      
      final f = _CmapFormat();
      f.format = reader.readUInt16();
      f.length = reader.readUInt16();
      f.language = reader.readUInt16();
      
      switch (f.format) {
        case 0:
          f.glyphIdArray = reader.readUInt8Array(f.length - 6);
          // 记录 unicode->glyphId 映射表
          final unicodeInclusive = 0;
          final unicodeExclusive = f.glyphIdArray!.length;
          for (var unicode = unicodeInclusive; unicode < unicodeExclusive; unicode++) {
            if (f.glyphIdArray![unicode] == 0) continue;
            _unicodeToGlyphId[unicode] = f.glyphIdArray![unicode];
          }
          break;
          
        case 4:
          f.segCountX2 = reader.readUInt16();
          final segCount = f.segCountX2 ~/ 2;
          f.searchRange = reader.readUInt16();
          f.entrySelector = reader.readUInt16();
          f.rangeShift = reader.readUInt16();
          f.endCode = reader.readUInt16Array(segCount);
          f.reservedPad = reader.readUInt16();
          f.startCode = reader.readUInt16Array(segCount);
          f.idDelta = reader.readInt16Array(segCount);
          f.idRangeOffsets = reader.readUInt16Array(segCount);
          
          // 字形索引数组长度
          final glyphIdArrayLength = (f.length - 16 - (segCount * 8)) ~/ 2;
          f.glyphIdArray = reader.readUInt16Array(glyphIdArrayLength);
          
          // 记录 unicode->glyphId 映射表
          for (var segmentIndex = 0; segmentIndex < segCount; segmentIndex++) {
            final unicodeInclusive = f.startCode![segmentIndex];
            final unicodeExclusive = f.endCode![segmentIndex];
            final idDelta = f.idDelta![segmentIndex];
            final idRangeOffset = f.idRangeOffsets![segmentIndex];
            
            for (var unicode = unicodeInclusive; unicode <= unicodeExclusive; unicode++) {
              var glyphId = 0;
              if (idRangeOffset == 0) {
                glyphId = (unicode + idDelta) & 0xFFFF;
              } else {
                final gIndex = (idRangeOffset ~/ 2) + unicode - unicodeInclusive + segmentIndex - segCount;
                if (gIndex < glyphIdArrayLength) {
                  glyphId = f.glyphIdArray![gIndex] + idDelta;
                }
              }
              if (glyphId == 0) continue;
              _unicodeToGlyphId[unicode] = glyphId;
            }
          }
          break;
          
        case 6:
          f.firstCode = reader.readUInt16();
          f.entryCount = reader.readUInt16();
          f.glyphIdArray = reader.readUInt16Array(f.entryCount!);
          
          // 记录 unicode->glyphId 映射表
          var unicodeIndex = f.firstCode!;
          final unicodeCount = f.entryCount!;
          for (var gIndex = 0; gIndex < unicodeCount; gIndex++) {
            _unicodeToGlyphId[unicodeIndex] = f.glyphIdArray![gIndex];
            unicodeIndex++;
          }
          break;
          
        default:
          break;
      }
      
      _cmap.tables[fmtOffset] = f;
    }
  }
  
  /// 读取maxp表
  void _readMaxpTable(Uint8List buffer) {
    final dataTable = _directories['maxp'];
    if (dataTable == null) return;
    
    final reader = _BufferReader(buffer, dataTable.offset);
    _maxp.version = reader.readUInt32();
    _maxp.numGlyphs = reader.readUInt16();
    _maxp.maxPoints = reader.readUInt16();
    _maxp.maxContours = reader.readUInt16();
    _maxp.maxCompositePoints = reader.readUInt16();
    _maxp.maxCompositeContours = reader.readUInt16();
    _maxp.maxZones = reader.readUInt16();
    _maxp.maxTwilightPoints = reader.readUInt16();
    _maxp.maxStorage = reader.readUInt16();
    _maxp.maxFunctionDefs = reader.readUInt16();
    _maxp.maxInstructionDefs = reader.readUInt16();
    _maxp.maxStackElements = reader.readUInt16();
    _maxp.maxSizeOfInstructions = reader.readUInt16();
    _maxp.maxComponentElements = reader.readUInt16();
    _maxp.maxComponentDepth = reader.readUInt16();
  }
  
  /// 读取glyf表
  void _readGlyfTable(Uint8List buffer) {
    final dataTable = _directories['glyf'];
    if (dataTable == null) return;
    
    final glyfCount = _maxp.numGlyphs;
    _glyfArray = List<_GlyfLayout?>.filled(glyfCount, null);
    
    final reader = _BufferReader(buffer, 0);
    for (var index = 0; index < glyfCount; index++) {
      if (_loca[index] == _loca[index + 1]) continue;
      
      final offset = dataTable.offset + _loca[index];
      final glyph = _GlyfLayout();
      reader.position = offset;
      
      glyph.numberOfContours = reader.readInt16();
      if (glyph.numberOfContours > _maxp.maxContours) continue;
      
      glyph.xMin = reader.readInt16();
      glyph.yMin = reader.readInt16();
      glyph.xMax = reader.readInt16();
      glyph.yMax = reader.readInt16();
      
      // 轮廓数为0时，不需要解析轮廓数据
      if (glyph.numberOfContours == 0) continue;
      
      // 读取字形轮廓数据
      if (glyph.numberOfContours > 0) {
        // 简单轮廓
        glyph.glyphSimple = _GlyphTableBySimple();
        glyph.glyphSimple!.endPtsOfContours = reader.readUInt16Array(glyph.numberOfContours);
        glyph.glyphSimple!.instructionLength = reader.readUInt16();
        glyph.glyphSimple!.instructions = reader.readUInt8Array(glyph.glyphSimple!.instructionLength);
        
        final flagLength = glyph.glyphSimple!.endPtsOfContours[glyph.glyphSimple!.endPtsOfContours.length - 1] + 1;
        
        // 获取轮廓点描述标志
        glyph.glyphSimple!.flags = List<int>.filled(flagLength, 0);
        for (var n = 0; n < flagLength; ++n) {
          final glyphSimpleFlag = reader.readUInt8();
          glyph.glyphSimple!.flags[n] = glyphSimpleFlag;
          if ((glyphSimpleFlag & 0x08) == 0x08) {
            for (var m = reader.readUInt8(); m > 0; --m) {
              glyph.glyphSimple!.flags[++n] = glyphSimpleFlag;
            }
          }
        }
        
        // 获取轮廓点描述x轴相对值
        glyph.glyphSimple!.xCoordinates = List<int>.filled(flagLength, 0);
        for (var n = 0; n < flagLength; ++n) {
          switch (glyph.glyphSimple!.flags[n] & 0x12) {
            case 0x02:
              glyph.glyphSimple!.xCoordinates[n] = -1 * reader.readUInt8();
              break;
            case 0x12:
              glyph.glyphSimple!.xCoordinates[n] = reader.readUInt8();
              break;
            case 0x10:
              glyph.glyphSimple!.xCoordinates[n] = 0;
              break;
            case 0x00:
              glyph.glyphSimple!.xCoordinates[n] = reader.readInt16();
              break;
          }
        }
        
        // 获取轮廓点描述y轴相对值
        glyph.glyphSimple!.yCoordinates = List<int>.filled(flagLength, 0);
        for (var n = 0; n < flagLength; ++n) {
          switch (glyph.glyphSimple!.flags[n] & 0x24) {
            case 0x04:
              glyph.glyphSimple!.yCoordinates[n] = -1 * reader.readUInt8();
              break;
            case 0x24:
              glyph.glyphSimple!.yCoordinates[n] = reader.readUInt8();
              break;
            case 0x20:
              glyph.glyphSimple!.yCoordinates[n] = 0;
              break;
            case 0x00:
              glyph.glyphSimple!.yCoordinates[n] = reader.readInt16();
              break;
          }
        }
      } else {
        // 复合轮廓
        glyph.glyphComponent = [];
        while (true) {
          final glyphTableComponent = _GlyphTableComponent();
          glyphTableComponent.flags = reader.readUInt16();
          glyphTableComponent.glyphIndex = reader.readUInt16();
          
          switch (glyphTableComponent.flags & 0x03) {
            case 0x00:
              glyphTableComponent.argument1 = reader.readUInt8();
              glyphTableComponent.argument2 = reader.readUInt8();
              break;
            case 0x02:
              glyphTableComponent.argument1 = reader.readInt8();
              glyphTableComponent.argument2 = reader.readInt8();
              break;
            case 0x01:
              glyphTableComponent.argument1 = reader.readUInt16();
              glyphTableComponent.argument2 = reader.readUInt16();
              break;
            case 0x03:
              glyphTableComponent.argument1 = reader.readInt16();
              glyphTableComponent.argument2 = reader.readInt16();
              break;
          }
          
          switch (glyphTableComponent.flags & 0xC8) {
            case 0x08:
              // 有单一比例
              glyphTableComponent.yScale = glyphTableComponent.xScale = reader.readUInt16() / 16384.0;
              break;
            case 0x40:
              // 有X和Y的独立比例
              glyphTableComponent.xScale = reader.readUInt16() / 16384.0;
              glyphTableComponent.yScale = reader.readUInt16() / 16384.0;
              break;
            case 0x80:
              // 有2x2变换矩阵
              glyphTableComponent.xScale = reader.readUInt16() / 16384.0;
              glyphTableComponent.scale01 = reader.readUInt16() / 16384.0;
              glyphTableComponent.scale10 = reader.readUInt16() / 16384.0;
              glyphTableComponent.yScale = reader.readUInt16() / 16384.0;
              break;
          }
          
          glyph.glyphComponent!.add(glyphTableComponent);
          if ((glyphTableComponent.flags & 0x20) == 0) break;
        }
      }
      
      _glyfArray[index] = glyph;
    }
  }
  
  /// 建立Unicode与Glyph映射表
  void _buildUnicodeGlyphMapping() {
    final glyfArrayLength = _glyfArray.length;
    for (final entry in _unicodeToGlyphId.entries) {
      final key = entry.key;
      final val = entry.value;
      if (val >= glyfArrayLength) continue;
      
      final glyfString = getGlyfById(val);
      if (glyfString != null) {
        _unicodeToGlyph[key] = glyfString;
        _glyphToUnicode[glyfString] = key;
      }
    }
  }
  
  /// 使用字形索引获取字形数据
  /// 
  /// [glyfId] 字形索引
  /// 
  /// 返回: 字形数据字符串，未找到返回null
  String? getGlyfById(int glyfId) {
    if (glyfId < 0 || glyfId >= _glyfArray.length) return null;
    
    final glyph = _glyfArray[glyfId];
    if (glyph == null) return null;
    
    String glyphString;
    if (glyph.numberOfContours >= 0) {
      // 简单字形
      final dataCount = glyph.glyphSimple?.flags.length ?? 0;
      final coordinateArray = <String>[];
      for (var i = 0; i < dataCount; i++) {
        final x = glyph.glyphSimple?.xCoordinates[i] ?? 0;
        final y = glyph.glyphSimple?.yCoordinates[i] ?? 0;
        coordinateArray.add('$x,$y');
      }
      glyphString = coordinateArray.join('|');
    } else {
      // 复合字形
      final glyphIdList = <String>[];
      for (final g in glyph.glyphComponent ?? []) {
        glyphIdList.add(
          '{'
          'flags:${g.flags},'
          'glyphIndex:${g.glyphIndex},'
          'arg1:${g.argument1},'
          'arg2:${g.argument2},'
          'xScale:${g.xScale},'
          'scale01:${g.scale01},'
          'scale10:${g.scale10},'
          'yScale:${g.yScale}'
          '}',
        );
      }
      glyphString = '[${glyphIdList.join(',')}]';
    }
    
    return glyphString;
  }
  
  /// 使用Unicode值查询字形索引
  /// 
  /// [unicode] Unicode值
  /// 
  /// 返回: 字形索引，未找到返回0
  int getGlyfIdByUnicode(int unicode) {
    return _unicodeToGlyphId[unicode] ?? 0;
  }
  
  /// 使用Unicode值查询字形数据
  /// 
  /// [unicode] Unicode值
  /// 
  /// 返回: 字形数据字符串，未找到返回null
  String? getGlyfByUnicode(int unicode) {
    return _unicodeToGlyph[unicode];
  }
  
  /// 使用字形数据反查Unicode值
  /// 
  /// [glyph] 字形数据字符串
  /// 
  /// 返回: Unicode值，未找到返回0
  int getUnicodeByGlyf(String glyph) {
    return _glyphToUnicode[glyph] ?? 0;
  }
  
  /// Unicode空白字符判断
  /// 
  /// [unicode] 字符的Unicode值
  /// 
  /// 返回: true是空白字符，false非空白字符
  bool isBlankUnicode(int unicode) {
    switch (unicode) {
      case 0x0009: // 水平制表符
      case 0x0020: // 空格
      case 0x00A0: // 不中断空格
      case 0x2002: // En空格
      case 0x2003: // Em空格
      case 0x2007: // 刚性空格
      case 0x200A: // 发音修饰字母的连字符
      case 0x200B: // 零宽空格
      case 0x200C: // 零宽不连字
      case 0x200D: // 零宽连字
      case 0x202F: // 狭窄不中断空格
      case 0x205F: // 中等数学空格
        return true;
      default:
        return false;
    }
  }
}

// ==================== 内部类定义 ====================

/// 文件头
class _Header {
  /// uint32 字体版本 0x00010000 (ttf)
  int sfntVersion = 0;
  
  /// uint16 Number of tables
  int numTables = 0;
  
  /// uint16
  int searchRange = 0;
  
  /// uint16
  int entrySelector = 0;
  
  /// uint16
  int rangeShift = 0;
}

/// 数据表目录
class _Directory {
  /// uint32 表标识符
  late String tableTag;
  
  /// uint32 该表的校验和
  int checkSum = 0;
  
  /// uint32 TTF文件Bytes数据索引0开始的偏移地址
  int offset = 0;
  
  /// uint32 该表的长度
  int length = 0;
}

/// name表布局
class _NameLayout {
  int format = 0;
  int count = 0;
  int stringOffset = 0;
  final List<_NameRecord> records = [];
}

/// name记录
class _NameRecord {
  /// 平台标识符<0:Unicode, 1:Mac, 2:ISO, 3:Windows, 4:Custom>
  int platformID = 0;
  
  /// 编码标识符
  int encodingID = 0;
  
  /// 语言标识符
  int languageID = 0;
  
  /// 名称标识符
  int nameID = 0;
  
  /// 名称字符串的长度
  int length = 0;
  
  /// 名称字符串相对于stringOffset的字节偏移量
  int offset = 0;
}

/// Font Header Table
class _HeadLayout {
  int majorVersion = 0;
  int minorVersion = 0;
  int fontRevision = 0;
  int checkSumAdjustment = 0;
  int magicNumber = 0;
  int flags = 0;
  int unitsPerEm = 0;
  int created = 0;
  int modified = 0;
  int xMin = 0;
  int yMin = 0;
  int xMax = 0;
  int yMax = 0;
  int macStyle = 0;
  int lowestRecPPEM = 0;
  int fontDirectionHint = 0;
  int indexToLocFormat = 0;
  int glyphDataFormat = 0;
}

/// Maximum Profile
class _MaxpLayout {
  int version = 0;
  int numGlyphs = 0;
  int maxPoints = 0;
  int maxContours = 0;
  int maxCompositePoints = 0;
  int maxCompositeContours = 0;
  int maxZones = 0;
  int maxTwilightPoints = 0;
  int maxStorage = 0;
  int maxFunctionDefs = 0;
  int maxInstructionDefs = 0;
  int maxStackElements = 0;
  int maxSizeOfInstructions = 0;
  int maxComponentElements = 0;
  int maxComponentDepth = 0;
}

/// 字符到字形索引映射表
class _CmapLayout {
  int version = 0;
  int numTables = 0;
  final List<_CmapRecord> records = [];
  final Map<int, _CmapFormat> tables = {};
}

/// Encoding records
class _CmapRecord {
  /// Platform ID
  int platformID = 0;
  
  /// Platform-specific encoding ID
  int encodingID = 0;
  
  /// 从cmap表开头到子表的字节偏移量
  int offset = 0;
}

/// cmap格式
class _CmapFormat {
  /// cmapFormat子表的格式类型
  int format = 0;
  
  /// 这个Format表的长度（以字节为单位）
  int length = 0;
  
  /// 仅platformID=1时有效
  int language = 0;
  
  /// 仅Format=2
  List<int>? subHeaderKeys;
  
  /// 仅Format=2
  List<int>? subHeaders;
  
  /// 仅Format=4
  int segCountX2 = 0;
  
  /// 仅Format=4
  int searchRange = 0;
  
  /// 仅Format=4
  int entrySelector = 0;
  
  /// 仅Format=4
  int rangeShift = 0;
  
  /// 仅Format=4
  List<int>? endCode;
  
  /// 仅Format=4
  int reservedPad = 0;
  
  /// 仅Format=4
  List<int>? startCode;
  
  /// 仅Format=4
  List<int>? idDelta;
  
  /// 仅Format=4
  List<int>? idRangeOffsets;
  
  /// 仅Format=6
  int? firstCode;
  
  /// 仅Format=6
  int? entryCount;
  
  /// 字形索引数组
  List<int>? glyphIdArray;
}

/// 字形轮廓数据表
class _GlyfLayout {
  /// int16 非负值为简单字形的轮廓数，负值表示为复合字形
  int numberOfContours = 0;
  
  /// int16 Minimum x for coordinate data
  int xMin = 0;
  
  /// int16 Minimum y for coordinate data
  int yMin = 0;
  
  /// int16 Maximum x for coordinate data
  int xMax = 0;
  
  /// int16 Maximum y for coordinate data
  int yMax = 0;
  
  /// 简单字形数据
  _GlyphTableBySimple? glyphSimple;
  
  /// 复合字形数据
  List<_GlyphTableComponent>? glyphComponent;
}

/// 简单字形数据表
class _GlyphTableBySimple {
  /// uint16[numberOfContours]
  late List<int> endPtsOfContours;
  
  /// uint16
  int instructionLength = 0;
  
  /// uint8[instructionLength]
  late List<int> instructions;
  
  /// uint8[variable]
  late List<int> flags;
  
  /// uint8[] when(flags&0x02==0x02), int16[] when(flags&0x12==0x00)
  late List<int> xCoordinates;
  
  /// uint8[] when(flags&0x04==0x02), int16[] when(flags&0x24==0x00)
  late List<int> yCoordinates;
}

/// 复合字形数据表
class _GlyphTableComponent {
  /// uint16
  int flags = 0;
  
  /// uint16
  int glyphIndex = 0;
  
  /// x-offset
  int argument1 = 0;
  
  /// y-offset
  int argument2 = 0;
  
  /// F2DOT14类型的组件缩放X比例值
  double xScale = 0.0;
  
  /// F2DOT14类型的2x2变换矩阵01值
  double scale01 = 0.0;
  
  /// F2DOT14类型的2x2变换矩阵10值
  double scale10 = 0.0;
  
  /// F2DOT14类型的组件缩放Y比例值
  double yScale = 0.0;
}

/// 缓冲区读取器
class _BufferReader {
  final ByteData _byteData;
  int _position;
  
  _BufferReader(Uint8List buffer, int index)
      : _byteData = buffer.buffer.asByteData(),
        _position = index;
  
  int get position => _position;
  set position(int value) => _position = value;
  
  int readUInt64() {
    final value = _byteData.getInt64(_position);
    _position += 8;
    return value;
  }
  
  int readUInt32() {
    final value = _byteData.getUint32(_position);
    _position += 4;
    return value;
  }
  
  int readInt32() {
    final value = _byteData.getInt32(_position);
    _position += 4;
    return value;
  }
  
  int readUInt16() {
    final value = _byteData.getUint16(_position);
    _position += 2;
    return value;
  }
  
  int readInt16() {
    final value = _byteData.getInt16(_position);
    _position += 2;
    return value;
  }
  
  int readUInt8() {
    final value = _byteData.getUint8(_position);
    _position += 1;
    return value;
  }
  
  int readInt8() {
    final value = _byteData.getInt8(_position);
    _position += 1;
    return value;
  }
  
  Uint8List readByteArray(int len) {
    assert(len >= 0);
    final result = Uint8List(len);
    for (var i = 0; i < len; i++) {
      result[i] = _byteData.getUint8(_position + i);
    }
    _position += len;
    return result;
  }
  
  List<int> readUInt8Array(int len) {
    assert(len >= 0);
    final result = List<int>.filled(len, 0);
    for (var i = 0; i < len; ++i) {
      result[i] = _byteData.getUint8(_position);
      _position += 1;
    }
    return result;
  }
  
  List<int> readInt16Array(int len) {
    assert(len >= 0);
    final result = List<int>.filled(len, 0);
    for (var i = 0; i < len; ++i) {
      result[i] = _byteData.getInt16(_position);
      _position += 2;
    }
    return result;
  }
  
  List<int> readUInt16Array(int len) {
    assert(len >= 0);
    final result = List<int>.filled(len, 0);
    for (var i = 0; i < len; ++i) {
      result[i] = _byteData.getUint16(_position);
      _position += 2;
    }
    return result;
  }
  
  List<int> readInt32Array(int len) {
    assert(len >= 0);
    final result = List<int>.filled(len, 0);
    for (var i = 0; i < len; ++i) {
      result[i] = _byteData.getInt32(_position);
      _position += 4;
    }
    return result;
  }
}
