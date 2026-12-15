import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/data/entities/bookshelf_book.dart';

void main() {
  BookshelfBook book({
    String origin = 'https://example.com',
    int type = 0,
    String? coverUrl,
    String? customCoverUrl,
    String? persistedCoverUrl,
    int totalChapterNum = 100,
    int durChapterIndex = 2,
    String? readConfigRaw,
  }) {
    return BookshelfBook(
      bookUrl: 'book',
      origin: origin,
      name: '书名',
      author: '作者',
      coverUrl: coverUrl,
      customCoverUrl: customCoverUrl,
      persistedCoverUrl: persistedCoverUrl,
      type: type,
      group: 0,
      hasUserGroup: false,
      latestChapterTime: 0,
      durChapterTime: 0,
      order: 0,
      totalChapterNum: totalChapterNum,
      durChapterIndex: durChapterIndex,
      readConfigRaw: readConfigRaw,
    );
  }

  test('封面优先级与 Book 一致', () {
    expect(
      book(
        coverUrl: 'cover',
        customCoverUrl: 'custom',
        persistedCoverUrl: 'persisted',
      ).getDisplayCover(),
      'persisted',
    );
    expect(
      book(coverUrl: 'cover', customCoverUrl: 'custom').getDisplayCover(),
      'custom',
    );
    expect(book(coverUrl: 'cover').getDisplayCover(), 'cover');
  });

  test('本地与类型判定与 Book 一致', () {
    expect(book(type: BookType.local).isLocal, isTrue);
    expect(book(origin: BookType.localTag).isLocal, isTrue);
    expect(book(origin: '${BookType.webDavTag}host').isLocal, isTrue);
    expect(book().isLocal, isFalse);
    expect(book(type: BookType.audio).isType(BookType.audio), isTrue);
    expect(book(type: BookType.audio).isType(BookType.local), isFalse);
  });

  test('阅读模拟章节数按配置解锁', () {
    final today = DateTime.now().toIso8601String();
    final config =
        '{"read_simulating":true,"start_date":"$today","start_chapter":5,"daily_chapters":3}';
    final simulated = book(
      totalChapterNum: 1000,
      durChapterIndex: 7,
      readConfigRaw: config,
    ).simulatedTotalChapterNum();
    expect(simulated, 8);
    expect(book(totalChapterNum: 60).simulatedTotalChapterNum(), 60);
  });
}
