/// 书籍备忘录 - 对应原项目 `data/entities/BookMemo.kt`
///
/// 上游用独立表 `book_memos` 而不是 Book 字段，理由见 BookMemo.kt 注释：
/// 导入时替换书架行必须保留备忘录，因此不设外键级联。
///
/// 主键是 `bookUrl`，`updatedAt` 用于恢复时判定「谁的版本更新」，
/// 清空备忘录时也会写一条空 content 的带时间戳记录，
/// 防止旧备份把旧文本恢复回来（上游 BookMemoDao.save 的语义）。
class BookMemo {
  const BookMemo({
    required this.bookUrl,
    this.content = '',
    required this.updatedAt,
  });

  final String bookUrl;

  final String content;

  /// 毫秒时间戳
  final int updatedAt;

  factory BookMemo.fromJson(Map<String, dynamic> json) => BookMemo(
    // 上游 GSON 输出 camelCase，本端备份历史上用 snake_case，两种都接受
    bookUrl: (json['bookUrl'] ?? json['book_url']) as String? ?? '',
    content: json['content'] as String? ?? '',
    updatedAt:
        ((json['updatedAt'] ?? json['updated_at']) as num?)?.toInt() ?? 0,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'bookUrl': bookUrl,
    'content': content,
    'updatedAt': updatedAt,
  };

  static BookMemo? maybeFromJson(Object? value) {
    if (value is Map) return BookMemo.fromJson(Map<String, dynamic>.from(value));
    return null;
  }

  BookMemo copyWith({String? bookUrl, String? content, int? updatedAt}) =>
      BookMemo(
        bookUrl: bookUrl ?? this.bookUrl,
        content: content ?? this.content,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  bool operator ==(Object other) =>
      other is BookMemo &&
      other.bookUrl == bookUrl &&
      other.content == content &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(bookUrl, content, updatedAt);

  @override
  String toString() =>
      'BookMemo(bookUrl: $bookUrl, contentLength: ${content.length}, '
      'updatedAt: $updatedAt)';
}
