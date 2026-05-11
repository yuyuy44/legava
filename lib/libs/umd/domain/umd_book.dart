/// UMD 书籍数据结构（对应原项目 UmdBook）
library;

import 'umd_header.dart';
import 'umd_chapters.dart';
import 'umd_cover.dart';

/// UMD 书籍数据结构（对应原项目 me.ag2s.umdlib.domain.UmdBook）
class UmdBook {
  /// Header Part of UMD book
  UmdHeader header = UmdHeader();

  /// Detail chapters Part of UMD book (include Titles & Contents of each chapter)
  UmdChapters chapters = UmdChapters();

  /// Cover Part of UMD book (for example, and JPEG file)
  UmdCover cover = UmdCover();

  /// Additional Check Number（用于验证章节数据）
  int additionalCheckNumber = 0;

  /// 章节数量
  int num = 0;
}
