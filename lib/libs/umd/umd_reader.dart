/// UMD 格式解析器（对应原项目 UmdReader）
library;

import 'dart:io';
import 'stream_reader.dart';
import 'domain/umd_book.dart';
import 'domain/umd_header.dart';
import 'domain/umd_cover.dart';
import 'utils/umd_utils.dart';

// short 类型已在 stream_reader.dart 中定义

/// UMD 格式解析器 - 对应原项目 me.ag2s.umdlib.umd.UmdReader
///
/// 格式规范参考：
/// - http://blog.sina.com.cn/s/blog_7c8dc2d501018o5d.html
/// - http://blog.sina.com.cn/s/blog_7c8dc2d501018o5l.html
class UmdReader {
  /// 读取 UMD 文件（对应原项目 UmdReader.read Line 29-67）
  static UmdBook? read(String filePath) {
    try {
      final file = File(filePath);
      if (!file.existsSync()) {
        print('UMD 文件不存在: $filePath');
        return null;
      }

      final inputStream = file.openSync();
      final reader = StreamReader(inputStream);

      // 创建 UmdBook 对象
      final book = UmdBook();

      // 读取并验证文件头魔数（Line 36-38）
      final magicNumber = reader.readIntLe();
      if (magicNumber != 0xde9a9b89) {
        throw Exception('Wrong header: $magicNumber');
      }

      // 创建 UmdHeader
      final umdHeader = UmdHeader();
      book.header = umdHeader;

      short segType = -1;
      int byteValue = reader.readByte();

      // 主循环：读取所有段（Line 41-63）
      while (byteValue == 35) {
        // '#' 字符表示新段开始
        segType = reader.readShortLe();
        final segFlag = reader.readByte();
        final len = reader.readUint8() - 5; // 段长度减去头部5字节

        print('块标识: $segType');

        // 读取段数据
        _readSection(segType, segFlag, len, reader, umdHeader, book);

        // 特殊处理 segType 241 或 10
        if (segType == 241 || segType == 10) {
          segType = -1;
        }

        // 读取附加段（以 '$' 开头）
        byteValue = reader.readByte();
        while (byteValue == 36) {
          // '$' 字符表示附加段
          print(byteValue);
          final additionalCheckNumber = reader.readIntLe();
          final length2 = reader.readIntLe() - 9;
          _readAdditionalSegment(
            segType,
            additionalCheckNumber,
            length2,
            reader,
            book,
          );
          byteValue = reader.readByte();
        }
      }

      print(book.header.toString());
      inputStream.closeSync();
      return book;
    } catch (e) {
      print('读取 UMD 文件失败: $e');
      return null;
    }
  }

  /// 读取段数据（对应原项目 UmdReader.readSection Line 121-213）
  static void _readSection(
    short segType,
    int segFlag,
    int length,
    StreamReader reader,
    UmdHeader header,
    UmdBook book,
  ) {
    switch (segType) {
      case 1: // UMD文件头 DCTS_CMD_ID_VERSION
        header.umdType = reader.readByte();
        reader.readBytes(2); // Random 2
        print('UMD文件类型: ${header.umdType}');
        break;

      case 2: // 文件标题 DCTS_CMD_ID_TITLE
        header.title = UmdUtils.unicodeBytesToString(reader.readBytes(length));
        print('文件标题: ${header.title}');
        break;

      case 3: // 作者
        header.author = UmdUtils.unicodeBytesToString(reader.readBytes(length));
        print('作者: ${header.author}');
        break;

      case 4: // 年
        header.year = UmdUtils.unicodeBytesToString(reader.readBytes(length));
        print('年: ${header.year}');
        break;

      case 5: // 月
        header.month = UmdUtils.unicodeBytesToString(reader.readBytes(length));
        print('月: ${header.month}');
        break;

      case 6: // 日
        header.day = UmdUtils.unicodeBytesToString(reader.readBytes(length));
        print('日: ${header.day}');
        break;

      case 7: // 小说类型
        header.bookType = UmdUtils.unicodeBytesToString(
          reader.readBytes(length),
        );
        print('小说类型: ${header.bookType}');
        break;

      case 8: // 出版商
        header.bookMan = UmdUtils.unicodeBytesToString(
          reader.readBytes(length),
        );
        print('出版商: ${header.bookMan}');
        break;

      case 9: // 零售商
        header.shopKeeper = UmdUtils.unicodeBytesToString(
          reader.readBytes(length),
        );
        print('零售商: ${header.shopKeeper}');
        break;

      case 10: // CONTENT ID
        print('CONTENT ID: ${UmdUtils.toHex(reader.readBytes(length))}');
        break;

      case 11: // 内容长度 DCTS_CMD_ID_FILE_LENGTH
        final totalContentLen = reader.readIntLe();
        book.chapters.totalContentLen = totalContentLen;
        print('内容长度: $totalContentLen');
        break;

      case 12: // UMD文件结束
        final num2 = reader.readIntLe();
        print('整个文件长度: $num2');
        break;

      case 13:
        break;

      case 14:
        reader.readByte();
        break;

      case 15:
        reader.readBytes(length);
        break;

      case 129: // 正文
      case 131: // 章节偏移
        book.additionalCheckNumber = reader.readIntLe();
        print('章节偏移: ${book.additionalCheckNumber}');
        break;

      case 132: // 章节标题，正文
        book.additionalCheckNumber = reader.readIntLe();
        print('章节标题，正文: ${book.additionalCheckNumber}');
        break;

      case 130: // 封面（jpg）
        reader.readByte();
        book.additionalCheckNumber = reader.readIntLe();
        break;

      case 135: // 页面偏移（Page Offset）
        reader.readUint8(); // fontSize 字体大小
        reader.readUint8(); // screenWidth 屏幕宽度
        reader.readBytes(4); // BlockRandom 指向一个页面偏移数据块
        break;

      case 240: // CDS KEY
        break;

      case 241: // 许可证(LICENCE KEY)
        print('许可证(LICENCE KEY): ${UmdUtils.toHex(reader.readBytes(16))}');
        break;

      default:
        if (length > 0) {
          reader.readBytes(length);
        }
        break;
    }
  }

  /// 读取附加段数据（对应原项目 UmdReader.readAdditionalSection Line 69-119）
  static void _readAdditionalSegment(
    short segType,
    int additionalCheckNumber,
    int length,
    StreamReader reader,
    UmdBook book,
  ) {
    switch (segType) {
      case 14:
        // 图片数据（暂不处理）
        break;

      case 15:
        // 图片数据（暂不处理）
        break;

      case 129:
        reader.readBytes(length);
        break;

      case 130: // 封面数据
        final coverData = reader.readBytes(length);
        if (coverData != null) {
          book.cover = UmdCover(coverData);
        }
        break;

      case 131: // 章节内容长度数组
        print(length ~/ 4);
        book.num = length ~/ 4;
        for (int i = 0; i < length ~/ 4; i++) {
          book.chapters.addContentLength(reader.readIntLe());
        }
        break;

      case 132: // 章节标题和正文内容
        print(book.additionalCheckNumber);
        print(additionalCheckNumber);

        if (book.additionalCheckNumber != additionalCheckNumber) {
          // 解压并写入正文内容
          print(length);
          final compressedData = reader.readBytes(length);
          if (compressedData != null) {
            final decompressedData = UmdUtils.decompress(compressedData);
            book.chapters.contents.addAll(decompressedData);
          }
        } else {
          // 读取章节标题
          for (int i = 0; i < book.num; i++) {
            final len = reader.readUint8();
            final titleBytes = reader.readBytes(len);
            if (titleBytes != null) {
              book.chapters.addTitleBytes(titleBytes);
            }
          }
        }
        break;

      default:
        // 未知内容，跳过
        break;
    }
  }
}
