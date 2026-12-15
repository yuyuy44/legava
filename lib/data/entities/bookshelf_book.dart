/// 书架列表用的精简书籍（对应原项目 `BookshelfBook`）
///
/// 书架只需要封面、书名、进度这几项，但 `books` 表每行有 50+ 字段
///（含 `info_html`、`toc_url` 等大文本）。书架几百本书时，整行查询
/// 会产生大量无用的数据传输与反序列化开销。
///
/// 本类提供书架展示/分组/排序所需的全部字段与方法，**只用于读取**；
/// 任何写库操作都必须先按 bookUrl 回读完整 [Book]。
library;

import '../../constants/book_type.dart';
import '../../utils/string_extensions.dart';
import 'book.dart' show Book, ReadConfig;

class BookshelfBook {
  BookshelfBook({
    required this.bookUrl,
    required this.origin,
    required this.name,
    required this.author,
    this.coverUrl,
    this.customCoverUrl,
    this.persistedCoverUrl,
    this.durChapterTitle,
    this.latestChapterTitle,
    this.lastCheckCount = 0,
    this.totalChapterNum = 0,
    this.durChapterIndex = 0,
    this.durChapterPos = 0,
    this.readConfigRaw,
    required this.type,
    required this.group,
    required this.hasUserGroup,
    required this.latestChapterTime,
    required this.durChapterTime,
    required this.order,
  });

  final String bookUrl;
  final String origin;
  final String name;
  final String author;
  final String? coverUrl;
  final String? customCoverUrl;
  final String? persistedCoverUrl;
  final String? durChapterTitle;
  final String? latestChapterTitle;
  final int lastCheckCount;
  final int totalChapterNum;
  final int durChapterIndex;
  final int durChapterPos;

  /// 原始阅读配置 JSON；只在需要计算模拟章节数时惰性解析。
  final String? readConfigRaw;

  ReadConfig? _readConfigCache;
  bool _readConfigParsed = false;

  ReadConfig? get _readConfig {
    if (!_readConfigParsed) {
      _readConfigParsed = true;
      _readConfigCache = Book.stringToReadConfig(readConfigRaw);
    }
    return _readConfigCache;
  }

  final int type;
  final int group;

  /// 是否属于任一「用户分组」（groupId > 0）
  ///
  /// 由 SQL 计算得出：把所有用户分组 ID 求和后与 `group` 位与。
  /// 分组掩码是用 `or` 累积的，所以求和再位与仍然能判断出是否命中。
  final bool hasUserGroup;

  final int latestChapterTime;
  final int durChapterTime;
  final int order;

  /// 显示用封面：本地持久化封面优先，其次自定义封面，最后书源封面
  String? get displayCover {
    final persisted = persistedCoverUrl;
    if (persisted != null && persisted.isNotEmpty) return persisted;
    final custom = customCoverUrl;
    if (custom != null && custom.isNotEmpty) return custom;
    return coverUrl;
  }

  /// 与 [Book.getDisplayCover] 同名，便于书架映射代码平移。
  String? getDisplayCover() => displayCover;

  bool isType(int bookType) => (type & bookType) > 0;

  bool get isLocal {
    if (type == 0) {
      return origin == BookType.localTag ||
          origin.startsWith(BookType.webDavTag);
    }
    return isType(BookType.local);
  }

  /// 模拟总章节数（与 Book.simulatedTotalChapterNum 一致）
  int simulatedTotalChapterNum() {
    final config = _readConfig;
    if (config != null && config.readSimulating) {
      final startDate = config.startDate ?? DateTime.now().toIso8601String();
      try {
        final now = DateTime.now();
        final start = DateTime.parse(startDate);
        final daysPassed = now.difference(start).inDays + 1;
        final chaptersToUnlock =
            (config.startChapter ?? durChapterIndex) +
            (daysPassed * config.dailyChapters);
        return chaptersToUnlock < totalChapterNum
            ? chaptersToUnlock
            : totalChapterNum;
      } catch (_) {}
    }
    return totalChapterNum;
  }

  int compareName(String other) => name.cnCompare(other);
}
