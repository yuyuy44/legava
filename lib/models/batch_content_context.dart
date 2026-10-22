/// 批量正文下载上下文（对应原项目 `model/BatchContentContext.kt`）
///
/// 书源在 `contentBatch` 规则（或 JS 源的 `getContentBatch` 函数）里拿到
/// 本批章节数组后，每处理完一章就调用 `java.cacheContent(chapter, content)`
/// 主动回存。
///
/// **章节身份一律用 `BookChapter.index` 判定，不用 url**：目录允许多章共用
/// 同一 url（靠序号/标题/tag 区分），缓存文件名也是按 index + 标题生成的。
/// 按 url 认章会把正文写到错误章节，并让同 url 的其余章节被误判为已完成。
///
/// 保存动作由调用方通过 [onSave] 提供（上游是 `BookHelp.saveContent`），
/// 这样本类不依赖正文缓存的具体实现，便于在测试里替换。
library;

import 'package:legava/data/entities/book_chapter.dart';

class BatchContentContext {
  BatchContentContext({
    required this.chapters,
    required this.onSave,
  });

  /// 本批章节
  final List<BookChapter> chapters;

  /// 回存正文（返回是否成功）
  final Future<bool> Function(BookChapter chapter, String content) onSave;

  /// 已回存的章节序号
  final Set<int> _savedIndexes = <int>{};

  bool _closed = false;

  /// 解析书源回传的章节标识
  ///
  /// - 章节对象：按 index 在本批中查找（重复 url 也不会认错）；
  /// - url 字符串：仅接受**唯一命中**；多章共用该 url 时返回 null
  ///   （上游此时抛错，提示书源传章节对象）。
  ///
  /// 刻意不接受纯数字：书源循环里传数组下标和传 `chapter.index` 无法区分。
  BookChapter? resolveChapter(Object? identifier) {
    if (identifier is BookChapter) {
      for (final chapter in chapters) {
        if (chapter.index == identifier.index) return chapter;
      }
      return null;
    }
    if (identifier is String) {
      final url = identifier.trim();
      if (url.isEmpty) return null;
      final matched = <BookChapter>[];
      for (final chapter in chapters) {
        if (chapter.url == url) matched.add(chapter);
      }
      final unique = <int>{};
      for (final chapter in matched) {
        unique.add(chapter.index);
      }
      if (unique.length == 1) return matched.first;
      return null;
    }
    return null;
  }

  /// 解析 + 回存，并记录已保存的章节
  Future<bool> saveContent(Object? identifier, String content) async {
    if (_closed) return false;
    final chapter = resolveChapter(identifier);
    if (chapter == null) {
      throw Exception(
        'java.cacheContent 未唯一匹配到本批次章节（重复 URL 请传章节对象）: $identifier',
      );
    }
    if (content.trim().isEmpty) return false;
    final saved = await onSave(chapter, content);
    if (saved) _savedIndexes.add(chapter.index);
    return saved;
  }

  /// 本批中书源**没有**回存的章节，交由调用方按普通单章流程重试
  List<BookChapter> missingChapters() => chapters
      .where((chapter) => !_savedIndexes.contains(chapter.index))
      .toList();

  bool isSaved(BookChapter chapter) => _savedIndexes.contains(chapter.index);

  int savedCount() => _savedIndexes.length;

  void close() => _closed = true;
}
