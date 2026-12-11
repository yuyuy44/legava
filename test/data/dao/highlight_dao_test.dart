import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart';
import 'package:legava/data/dao/highlight_dao.dart';
import 'package:legava/data/entities/book_highlight.dart' as bh;
import 'package:legava/helpers/storage/backup.dart'; // Backup

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late HighlightDao dao;

  setUp(() {
    db = createTestDb();
    dao = HighlightDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  bh.BookHighlight hl({
    int time = 1,
    String bookUrl = 'b',
    String chapterUrl = 'c',
    int chapterPos = 0,
    int chapterPosEnd = 1,
    int chapterIndex = 0,
    String bookText = 't',
  }) => bh.BookHighlight(
    time: time,
    bookUrl: bookUrl,
    chapterUrl: chapterUrl,
    chapterIndex: chapterIndex,
    chapterPos: chapterPos,
    chapterPosEnd: chapterPosEnd,
    bookText: bookText,
  );

  group('getByChapter', () {
    test('只返回当前书的指定章节标注', () async {
      await dao.insertHighlights([
        hl(time: 1, bookUrl: 'b', chapterIndex: 2, bookText: '目标'),
        hl(time: 2, bookUrl: 'b', chapterIndex: 3, bookText: '其它章'),
        hl(time: 3, bookUrl: 'other', chapterIndex: 2, bookText: '其它书'),
      ]);

      final rows = await dao.getByChapter('b', 2);
      expect(rows.length, 1);
      expect(rows.single.bookText, '目标');
    });
  });

  group('批量插入（恢复备份用）', () {
    test('空列表不报错', () async {
      await dao.insertHighlights(const []);
      expect(await dao.getByBook('b'), isEmpty);
    });

    test('同 time 重复恢复按主键覆盖，不产生重复项', () async {
      await dao.insertHighlights([hl(time: 7, bookText: '旧')]);
      await dao.insertHighlights([hl(time: 7, bookText: '新')]);

      final all = await dao.getByBook('b');
      expect(all.length, 1, reason: '主键是 time，重复恢复必须覆盖');
      expect(all.single.bookText, '新');
    });

    test('不同 time 正常共存', () async {
      await dao.insertHighlights([
        hl(time: 1, bookText: 'a'),
        hl(time: 2, bookText: 'b'),
      ]);
      final all = await dao.getByBook('b');
      expect(all.length, 2);
      expect(all.map((e) => e.bookText).toSet(), {'a', 'b'});
    });

    test('超过 500 条也能恢复（IN 参数分块）', () async {
      final list = List.generate(600, (i) => hl(time: 1000 + i, chapterPos: i));
      await dao.insertHighlights(list);
      final all = await dao.getByBook('b');
      expect(all.length, 600, reason: 'IN 参数上限约 999，必须分块删除');
    });
  });

  group('备份文件清单', () {
    test('包含高亮的两张表', () {
      // 对应原项目 Backup.kt Line 57：bookmark.json / highlight.json /
      // highlightRule.json。缺了它们，换机或重装后规则与标注就全丢了。
      expect(
        Backup.backupFileNames.contains('highlight.json'),
        isTrue,
        reason: '备份必须包含正文标注',
      );
      expect(
        Backup.backupFileNames.contains('highlightRule.json'),
        isTrue,
        reason: '备份必须包含高亮规则',
      );
    });
  });
}
