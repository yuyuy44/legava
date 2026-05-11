/// MOBI元数据
///
/// 对应原项目: lib/mobi/entities/MobiMetadata.kt
///
/// 存储书籍的元数据信息
class MobiMetadata {
  /// 标识符
  final String identifier;

  /// 标题
  final String title;

  /// 作者列表
  final List<String> author;

  /// 出版商
  final String publisher;

  /// 语言
  final String language;

  /// 出版日期
  final String published;

  /// 描述
  final String description;

  /// 主题列表
  final List<String> subject;

  /// 版权信息
  final String rights;

  const MobiMetadata({
    required this.identifier,
    required this.title,
    required this.author,
    required this.publisher,
    required this.language,
    required this.published,
    required this.description,
    required this.subject,
    required this.rights,
  });

  @override
  String toString() {
    return 'MobiMetadata(title: $title, author: $author, language: $language)';
  }
}
