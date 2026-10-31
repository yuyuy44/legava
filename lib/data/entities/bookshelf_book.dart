/// 书架列表用的精简书籍（对应原项目 `BookshelfBook`）
///
/// 书架只需要封面、书名、进度这几项，但 `books` 表每行有 50+ 字段
///（含 `info_html`、`toc_url` 等大文本）。书架几百本书时，整行查询
/// 会产生大量无用的数据传输与反序列化开销。
///
/// 原项目为此单独建了这个精简实体（`flowBookshelfBooks`），
/// 本类与之字段一致。
class BookshelfBook {
  const BookshelfBook({
    required this.bookUrl,
    required this.origin,
    required this.name,
    required this.author,
    this.coverUrl,
    this.customCoverUrl,
    this.persistedCoverUrl,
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
}
