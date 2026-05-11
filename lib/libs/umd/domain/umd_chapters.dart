/// UMD 章节管理（对应原项目 UmdChapters）
library;

import 'dart:typed_data';
import '../utils/umd_utils.dart';

/// UMD 章节管理（对应原项目 me.ag2s.umdlib.domain.UmdChapters）
class UmdChapters {
  /// 总内容长度
  int totalContentLen = 0;

  /// 章节标题列表（Unicode bytes）
  final List<Uint8List> titles = [];

  /// 章节内容长度列表
  final List<int> contentLengths = [];

  /// 章节内容（解压后的原始字节）
  final List<int> contents = [];

  /// 添加章节标题
  void addTitle(String s) {
    titles.add(UmdUtils.stringToUnicodeBytes(s));
  }

  /// 添加章节标题（bytes）
  void addTitleBytes(Uint8List s) {
    titles.add(s);
  }

  /// 添加内容长度
  void addContentLength(int length) {
    contentLengths.add(length);
  }

  /// 获取内容长度
  int getContentLength(int index) {
    return contentLengths[index];
  }

  /// 获取章节内容（原始字节）
  Uint8List getContent(int index) {
    final st = contentLengths[index];
    final end = index + 1 < contentLengths.length
        ? contentLengths[index + 1]
        : totalContentLen;

    print('总长度: ${contents.length}');
    print('起始值: $st');
    print('结束值: $end');

    final bAr = Uint8List(end - st);
    for (int i = 0; i < bAr.length; i++) {
      bAr[i] = contents[st + i];
    }
    return bAr;
  }

  /// 获取章节内容字符串
  String getContentString(int index) {
    final contentBytes = getContent(index);
    final text = UmdUtils.unicodeBytesToString(contentBytes);
    // 替换段落分隔符为换行符
    return text.replaceAll('\u{2029}', '\n');
  }

  /// 获取章节标题
  String getTitle(int index) {
    if (index >= 0 && index < titles.length) {
      return UmdUtils.unicodeBytesToString(titles[index]);
    }
    return '';
  }
}
