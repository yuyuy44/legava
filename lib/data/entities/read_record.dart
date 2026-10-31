import 'package:json_annotation/json_annotation.dart';

part 'read_record.g.dart';

/// 阅读记录实体类 - 对应原 Android 项目的 ReadRecord.kt
///
/// D1 阅读记录增强：
/// - 主键加入 [author]，同名不同作者分别累计
/// - [lastChapterTitle]/[lastChapterIndex]/[lastChapterPos]/[coverUrl] 为阅读快照，
///   书架删书后记录依然可读、可跳转
@JsonSerializable()
class ReadRecord {
  // 设备ID（联合主键）
  @JsonKey(name: 'deviceId', defaultValue: '')
  String deviceId;

  // 书名（联合主键）
  @JsonKey(name: 'bookName', defaultValue: '')
  String bookName;

  // 作者（联合主键）
  @JsonKey(name: 'author', defaultValue: '')
  String author;

  // 阅读时间（秒）
  @JsonKey(name: 'readTime', defaultValue: 0)
  int readTime;

  // 最后阅读时间（时间戳）
  @JsonKey(name: 'lastRead')
  int lastRead;

  // 最后阅读章节标题
  @JsonKey(name: 'lastChapterTitle')
  String? lastChapterTitle;

  // 最后阅读章节序号（-1 表示未知）
  @JsonKey(name: 'lastChapterIndex', defaultValue: -1)
  int lastChapterIndex;

  // 最后阅读位置（章节内偏移）
  @JsonKey(name: 'lastChapterPos', defaultValue: 0)
  int lastChapterPos;

  // 封面快照 URL
  @JsonKey(name: 'coverUrl')
  String? coverUrl;

  /// 旧版空作者行被首次真实阅读补齐的作者（对应上游 resolvedAuthor）
  ///
  /// 仅 author 为空的旧行会被回填；聚合查询据此把空作者行归并到
  /// 真实作者分组，避免同一本书拆成两行、时长被平分。
  @JsonKey(name: 'resolvedAuthor')
  String? resolvedAuthor;

  /// 展示用书名（用户手动改过则与 [bookName] 不同）
  ///
  /// [bookName]/[author] 是**身份键**：合并、累计时长、恢复匹配都靠它们，
  /// 一旦被用户改名就会把同一条记录拆成两条。所以编辑元数据只写这两列，
  /// 身份键保持不动。默认值等于 [bookName]。
  @JsonKey(name: 'displayBookName', defaultValue: '')
  String displayBookName;

  /// 展示用作者；默认取 [author]，作者为空时取 [resolvedAuthor]
  @JsonKey(name: 'displayAuthor', defaultValue: '')
  String displayAuthor;

  /// 元数据最后编辑时间（毫秒），0 表示从未编辑
  ///
  /// 恢复/合并时用它决定哪一侧的展示字段更新，避免旧备份覆盖新编辑。
  @JsonKey(name: 'metadataEditedAt', defaultValue: 0)
  int metadataEditedAt;

  ReadRecord({
    this.deviceId = '',
    String? bookName,
    String? author,
    this.readTime = 0,
    int? lastRead,
    this.lastChapterTitle,
    this.lastChapterIndex = -1,
    this.lastChapterPos = 0,
    this.coverUrl,
    String? resolvedAuthor,
    String? displayBookName,
    String? displayAuthor,
    this.metadataEditedAt = 0,
  })  : bookName = bookName ?? '',
        author = author ?? '',
        resolvedAuthor = resolvedAuthor,
        lastRead = lastRead ?? DateTime.now().millisecondsSinceEpoch,
        displayBookName = displayBookName ?? bookName ?? '',
        displayAuthor = displayAuthor ??
            (((author ?? '').isEmpty)
                ? (resolvedAuthor ?? '')
                : (author ?? ''));

  /// 取较新的展示字段（对应上游 `ReadRecord.withDisplayMetadata`）
  ///
  /// - [metadata] 编辑过（`metadataEditedAt > 0`）且不早于本记录 → 用它的展示字段
  /// - 否则用身份键推导：书名取 [bookName]，作者取 [author]（空则 [resolvedAuthor]）
  ///
  /// 旧备份没有这三列，反序列化后 `metadataEditedAt` 为 0，走推导分支，
  /// 不会把用户已经改过的展示名冲掉。
  ReadRecord withDisplayMetadata(ReadRecord? metadata) {
    final selected = (metadata != null &&
            metadata.metadataEditedAt > 0 &&
            metadata.metadataEditedAt >= metadataEditedAt)
        ? metadata
        : this;
    if (selected.metadataEditedAt > 0) {
      return copyWith(
        displayBookName: selected.displayBookName,
        displayAuthor: selected.displayAuthor,
        metadataEditedAt: selected.metadataEditedAt,
      );
    }
    return copyWith(
      displayBookName: bookName,
      displayAuthor: author.isEmpty ? (resolvedAuthor ?? '') : author,
    );
  }

  /// 是否有可用的阅读进度快照
  bool get hasSnapshot =>
      lastChapterIndex >= 0 || (lastChapterTitle?.isNotEmpty ?? false);

  factory ReadRecord.fromJson(Map<String, dynamic> json) =>
      _$ReadRecordFromJson(json);

  Map<String, dynamic> toJson() => _$ReadRecordToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ReadRecord &&
        other.deviceId == deviceId &&
        other.bookName == bookName &&
        other.author == author;
  }

  @override
  int get hashCode => Object.hash(deviceId, bookName, author);

  ReadRecord copyWith({
    String? deviceId,
    String? bookName,
    String? author,
    int? readTime,
    int? lastRead,
    String? lastChapterTitle,
    int? lastChapterIndex,
    int? lastChapterPos,
    String? coverUrl,
    String? resolvedAuthor,
    String? displayBookName,
    String? displayAuthor,
    int? metadataEditedAt,
  }) {
    return ReadRecord(
      deviceId: deviceId ?? this.deviceId,
      bookName: bookName ?? this.bookName,
      author: author ?? this.author,
      readTime: readTime ?? this.readTime,
      lastRead: lastRead ?? this.lastRead,
      lastChapterTitle: lastChapterTitle ?? this.lastChapterTitle,
      lastChapterIndex: lastChapterIndex ?? this.lastChapterIndex,
      lastChapterPos: lastChapterPos ?? this.lastChapterPos,
      coverUrl: coverUrl ?? this.coverUrl,
      resolvedAuthor: resolvedAuthor ?? this.resolvedAuthor,
      displayBookName: displayBookName ?? this.displayBookName,
      displayAuthor: displayAuthor ?? this.displayAuthor,
      metadataEditedAt: metadataEditedAt ?? this.metadataEditedAt,
    );
  }
}
