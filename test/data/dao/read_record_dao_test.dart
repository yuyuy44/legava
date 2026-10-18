import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart'
    hide ReadRecord;
import 'package:legava/data/dao/read_record_dao.dart';
import 'package:legava/data/entities/read_record.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late ReadRecordDao readRecordDao;

  setUp(() {
    db = createTestDb();
    readRecordDao = ReadRecordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // =========================================================================
  // Helper: insert sample records for reuse
  // =========================================================================
  Future<void> insertSampleRecords() async {
    await readRecordDao.insertReadRecord(
      recordList: <ReadRecord>[
        ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          readTime: 100,
          lastRead: 1000,
        ),
        ReadRecord(
          deviceId: 'dev2',
          bookName: 'BookA',
          readTime: 200,
          lastRead: 2000,
        ),
        ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookB',
          readTime: 300,
          lastRead: 3000,
        ),
      ],
    );
  }

  // =========================================================================
  // insertReadRecord
  // =========================================================================
  group('insertReadRecord', () {
    test('insert a single read record', () async {
      final record = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.insertReadRecord(record: record);

      final all = await readRecordDao.all;
      expect(all.length, 1);
      expect(all.first.deviceId, 'dev1');
      expect(all.first.bookName, 'BookA');
      expect(all.first.readTime, 50);
      expect(all.first.lastRead, 1000);
    });

    test('insert multiple read records via recordList', () async {
      final records = <ReadRecord>[
        ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          readTime: 10,
          lastRead: 100,
        ),
        ReadRecord(
          deviceId: 'dev2',
          bookName: 'BookB',
          readTime: 20,
          lastRead: 200,
        ),
      ];
      await readRecordDao.insertReadRecord(recordList: records);

      final all = await readRecordDao.all;
      expect(all.length, 2);
    });

    test('insert both single record and recordList at the same time', () async {
      final single = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 10,
        lastRead: 100,
      );
      final list = <ReadRecord>[
        ReadRecord(
          deviceId: 'dev2',
          bookName: 'BookB',
          readTime: 20,
          lastRead: 200,
        ),
        ReadRecord(
          deviceId: 'dev3',
          bookName: 'BookC',
          readTime: 30,
          lastRead: 300,
        ),
      ];
      await readRecordDao.insertReadRecord(record: single, recordList: list);

      final all = await readRecordDao.all;
      expect(all.length, 3);
    });

    test('insert with null record and null recordList does nothing', () async {
      await readRecordDao.insertReadRecord();
      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });

    test('insert with empty recordList does nothing', () async {
      await readRecordDao.insertReadRecord(recordList: <ReadRecord>[]);
      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });

    test('insert replaces existing record with same composite key', () async {
      final r1 = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.insertReadRecord(record: r1);

      final r2 = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 99,
        lastRead: 2000,
      );
      await readRecordDao.insertReadRecord(record: r2);

      final all = await readRecordDao.all;
      expect(all.length, 1);
      expect(all.first.readTime, 99);
      expect(all.first.lastRead, 2000);
    });
  });

  // =========================================================================
  // all
  // =========================================================================
  group('all', () {
    test('returns empty list when no records exist', () async {
      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });

    test('returns all inserted records', () async {
      await insertSampleRecords();
      final all = await readRecordDao.all;
      expect(all.length, 3);
    });
  });

  // =========================================================================
  // allShow
  // =========================================================================
  group('allShow', () {
    test('returns empty list when no records exist', () async {
      final shows = await readRecordDao.allShow;
      expect(shows, isEmpty);
    });

    test(
      'groups records by bookName with summed readTime and max lastRead',
      () async {
        await insertSampleRecords();
        final shows = await readRecordDao.allShow;

        // BookA: readTime = 100+200 = 300, lastRead = max(1000,2000) = 2000
        // BookB: readTime = 300, lastRead = 3000
        expect(shows.length, 2);

        final bookA = shows.firstWhere((s) => s.bookName == 'BookA');
        expect(bookA.readTime, 300);
        expect(bookA.lastRead, 2000);

        final bookB = shows.firstWhere((s) => s.bookName == 'BookB');
        expect(bookB.readTime, 300);
        expect(bookB.lastRead, 3000);
      },
    );

    test('results are ordered by bookName case-insensitively', () async {
      await readRecordDao.insertReadRecord(
        recordList: <ReadRecord>[
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'beta',
            readTime: 10,
            lastRead: 100,
          ),
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'Alpha',
            readTime: 20,
            lastRead: 200,
          ),
        ],
      );
      final shows = await readRecordDao.allShow;
      expect(shows.first.bookName, 'Alpha');
      expect(shows.last.bookName, 'beta');
    });
  });

  // =========================================================================
  // allTime
  // =========================================================================
  group('allTime', () {
    test('returns 0 when no records exist', () async {
      final total = await readRecordDao.allTime;
      expect(total, 0);
    });

    test('returns sum of all readTime values', () async {
      await insertSampleRecords();
      final total = await readRecordDao.allTime;
      expect(total, 600); // 100 + 200 + 300
    });
  });

  // =========================================================================
  // search
  // =========================================================================
  group('search', () {
    test('returns empty list when no records match', () async {
      await insertSampleRecords();
      final result = await readRecordDao.search('NonExistent');
      expect(result, isEmpty);
    });

    test('returns matching records grouped by bookName', () async {
      await insertSampleRecords();
      final result = await readRecordDao.search('BookA');
      expect(result.length, 1);
      expect(result.first.bookName, 'BookA');
      expect(result.first.readTime, 300); // 100 + 200
    });

    test('search is case-insensitive and partial match', () async {
      await insertSampleRecords();
      final result = await readRecordDao.search('booka');
      expect(result.length, 1);
      expect(result.first.bookName, 'BookA');
    });
  });

  // =========================================================================
  // getReadTime
  // =========================================================================
  group('getReadTime', () {
    test('single param mode returns summed readTime for a bookName', () async {
      await insertSampleRecords();
      final total = await readRecordDao.getReadTime(bookName: 'BookA');
      expect(total, 300); // 100 + 200
    });

    test('single param mode returns null for non-existent bookName', () async {
      await insertSampleRecords();
      final total = await readRecordDao.getReadTime(bookName: 'NonExistent');
      expect(total, isNull);
    });

    test(
      'dual param mode returns readTime for specific device and bookName',
      () async {
        await insertSampleRecords();
        final time = await readRecordDao.getReadTime(
          deviceId: 'dev1',
          bookName: 'BookA',
        );
        expect(time, 100);
      },
    );

    test(
      'dual param mode returns null for non-existent composite key',
      () async {
        await insertSampleRecords();
        final time = await readRecordDao.getReadTime(
          deviceId: 'dev99',
          bookName: 'BookA',
        );
        expect(time, isNull);
      },
    );
  });

  // =========================================================================
  // updateReadRecord
  // =========================================================================
  group('updateReadRecord', () {
    test('update a single read record', () async {
      final record = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.insertReadRecord(record: record);

      final updated = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 99,
        lastRead: 2000,
      );
      await readRecordDao.updateReadRecord(record: updated);

      final all = await readRecordDao.all;
      expect(all.length, 1);
      expect(all.first.readTime, 99);
      expect(all.first.lastRead, 2000);
    });

    test('update non-existent record does not insert it', () async {
      final record = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.updateReadRecord(record: record);

      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });

    test('update multiple records via recordList', () async {
      await readRecordDao.insertReadRecord(
        recordList: <ReadRecord>[
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'BookA',
            readTime: 10,
            lastRead: 100,
          ),
          ReadRecord(
            deviceId: 'dev2',
            bookName: 'BookB',
            readTime: 20,
            lastRead: 200,
          ),
        ],
      );

      await readRecordDao.updateReadRecord(
        recordList: <ReadRecord>[
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'BookA',
            readTime: 55,
            lastRead: 500,
          ),
          ReadRecord(
            deviceId: 'dev2',
            bookName: 'BookB',
            readTime: 66,
            lastRead: 600,
          ),
        ],
      );

      final all = await readRecordDao.all;
      final a = all.firstWhere((r) => r.bookName == 'BookA');
      final b = all.firstWhere((r) => r.bookName == 'BookB');
      expect(a.readTime, 55);
      expect(b.readTime, 66);
    });

    test('update with null record and null recordList does nothing', () async {
      final record = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.insertReadRecord(record: record);

      await readRecordDao.updateReadRecord();

      final all = await readRecordDao.all;
      expect(all.first.readTime, 50);
    });
  });

  // =========================================================================
  // deleteReadRecord
  // =========================================================================
  group('deleteReadRecord', () {
    test('delete a single read record', () async {
      final record = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.insertReadRecord(record: record);

      await readRecordDao.deleteReadRecord(record: record);

      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });

    test('delete multiple records via recordList', () async {
      final records = <ReadRecord>[
        ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          readTime: 10,
          lastRead: 100,
        ),
        ReadRecord(
          deviceId: 'dev2',
          bookName: 'BookB',
          readTime: 20,
          lastRead: 200,
        ),
        ReadRecord(
          deviceId: 'dev3',
          bookName: 'BookC',
          readTime: 30,
          lastRead: 300,
        ),
      ];
      await readRecordDao.insertReadRecord(recordList: records);

      await readRecordDao.deleteReadRecord(
        recordList: <ReadRecord>[records[0], records[2]],
      );

      final all = await readRecordDao.all;
      expect(all.length, 1);
      expect(all.first.bookName, 'BookB');
    });

    test('delete with null record and null recordList does nothing', () async {
      final record = ReadRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
        readTime: 50,
        lastRead: 1000,
      );
      await readRecordDao.insertReadRecord(record: record);

      await readRecordDao.deleteReadRecord();

      final all = await readRecordDao.all;
      expect(all.length, 1);
    });
  });

  // =========================================================================
  // clear
  // =========================================================================
  group('clear', () {
    test('clears all read records', () async {
      await insertSampleRecords();
      await readRecordDao.clear();
      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });

    test('clear on empty database does not throw', () async {
      await readRecordDao.clear();
      final all = await readRecordDao.all;
      expect(all, isEmpty);
    });
  });

  // =========================================================================
  // deleteByName
  // =========================================================================
  group('deleteByName', () {
    test('deletes all records with the given bookName', () async {
      await insertSampleRecords();
      // BookA has 2 records (dev1, dev2), BookB has 1 record
      await readRecordDao.deleteByName('BookA');

      final all = await readRecordDao.all;
      expect(all.length, 1);
      expect(all.first.bookName, 'BookB');
    });

    test('deleteByName for non-existent bookName does not throw', () async {
      await insertSampleRecords();
      await readRecordDao.deleteByName('NonExistent');

      final all = await readRecordDao.all;
      expect(all.length, 3);
    });
  });

  // =========================================================================
  // saveReadRecordDelta（对应上游 saveWithCover 增量语义）
  // =========================================================================
  group('saveReadRecordDelta', () {
    test('在库中当前值上累加间隔，不清空历史', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          readTime: 500,
          lastRead: 1000,
        ),
      );
      await readRecordDao.saveReadRecordDelta(
        ReadRecord(deviceId: 'dev1', bookName: 'BookA', lastRead: 2000),
        3000,
      );
      final record = await readRecordDao.getRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
      );
      // 500（历史）+ 3000（本次间隔），而非内存总值覆盖
      expect(record!.readTime, 3500);
      expect(record.lastRead, 2000);
    });

    test('无既有记录时按间隔新建', () async {
      await readRecordDao.saveReadRecordDelta(
        ReadRecord(deviceId: 'dev1', bookName: 'New', lastRead: 100),
        1500,
      );
      final record = await readRecordDao.getRecord(
        deviceId: 'dev1',
        bookName: 'New',
      );
      expect(record!.readTime, 1500);
    });

    test('负间隔按 0 处理', () async {
      await readRecordDao.saveReadRecordDelta(
        ReadRecord(deviceId: 'dev1', bookName: 'BookA', lastRead: 100),
        -500,
      );
      final record = await readRecordDao.getRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
      );
      expect(record!.readTime, 0);
    });

    test('库里快照更新时保留库里快照', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          readTime: 100,
          lastRead: 9000,
          lastChapterTitle: '库里的新章节',
          coverUrl: 'https://a.com/new.jpg',
        ),
      );
      await readRecordDao.saveReadRecordDelta(
        ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          lastRead: 1000,
          lastChapterTitle: '内存里的旧章节',
          coverUrl: 'https://a.com/old.jpg',
        ),
        500,
      );
      final record = await readRecordDao.getRecord(
        deviceId: 'dev1',
        bookName: 'BookA',
      );
      expect(record!.lastChapterTitle, '库里的新章节');
      expect(record.coverUrl, 'https://a.com/new.jpg');
      expect(record.readTime, 600);
    });
  });

  // =========================================================================
  // resolveUnknownAuthor（对应上游 resolveUnknownAuthor）
  // =========================================================================
  group('resolveUnknownAuthor', () {
    test('回填空作者行的 resolvedAuthor', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '',
          readTime: 100,
          lastRead: 1000,
        ),
      );
      await readRecordDao.resolveUnknownAuthor('BookA', '作者甲');

      final all = await readRecordDao.all;
      expect(all.single.resolvedAuthor, '作者甲');
    });

    test('已有 resolvedAuthor 的行不被重复覆盖', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '',
          readTime: 100,
          lastRead: 1000,
          resolvedAuthor: '作者甲',
        ),
      );
      await readRecordDao.resolveUnknownAuthor('BookA', '作者乙');

      final all = await readRecordDao.all;
      expect(all.single.resolvedAuthor, '作者甲');
    });

    test('作者为空串时不回填', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          readTime: 100,
          lastRead: 1000,
        ),
      );
      await readRecordDao.resolveUnknownAuthor('BookA', '   ');

      final all = await readRecordDao.all;
      expect(all.single.resolvedAuthor, isNull);
    });

    test('作者非空的行不受影响', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '作者甲',
          readTime: 100,
          lastRead: 1000,
        ),
      );
      await readRecordDao.resolveUnknownAuthor('BookA', '作者甲');

      final all = await readRecordDao.all;
      expect(all.single.resolvedAuthor, isNull);
    });
  });

  // =========================================================================
  // 聚合查询：作者归并 / 快照选取 / 搜索（对应上游 allShow/search）
  // =========================================================================
  group('allShow 作者归并与快照选取', () {
    test('空作者行回填后与真实作者行归并为一组、时长相加', () async {
      // 旧数据：空作者行
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '',
          readTime: 100,
          lastRead: 1000,
          lastChapterTitle: '旧章节',
        ),
      );
      // 首次以真实作者阅读：回填 + 增量保存
      await readRecordDao.resolveUnknownAuthor('BookA', '作者甲');
      await readRecordDao.saveReadRecordDelta(
        ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '作者甲',
          lastRead: 5000,
          lastChapterTitle: '新章节',
        ),
        200,
      );

      final shows = await readRecordDao.allShow;
      expect(shows.length, 1);
      expect(shows.single.readTime, 300); // 100 + 200，不拆分
      expect(shows.single.author, '作者甲');
      // 快照取 last_read 最大的行（新章节，lastRead 5000）
      expect(shows.single.lastChapterTitle, '新章节');
      expect(shows.single.lastRead, 5000);
    });

    test('快照取 last_read 最大行而非字典序最大', () async {
      await readRecordDao.insertReadRecord(
        recordList: <ReadRecord>[
          // lastRead 较小但标题字典序更大（'第9章' > '第10章'）
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'BookA',
            author: '作者甲',
            readTime: 100,
            lastRead: 100,
            lastChapterTitle: '第9章',
          ),
          ReadRecord(
            deviceId: 'dev2',
            bookName: 'BookA',
            author: '作者甲',
            readTime: 200,
            lastRead: 900,
            lastChapterTitle: '第10章',
            lastChapterPos: 345,
          ),
        ],
      );

      final shows = await readRecordDao.allShow;
      expect(shows.single.lastChapterTitle, '第10章');
      expect(shows.single.readTime, 300);
      // 快照位置同步带出（点击记录回到原位置）
      expect(shows.single.lastChapterPos, 345);
    });

    test('不同作者分为两组', () async {
      await readRecordDao.insertReadRecord(
        recordList: <ReadRecord>[
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'BookA',
            author: '作者甲',
            readTime: 100,
            lastRead: 100,
          ),
          ReadRecord(
            deviceId: 'dev1',
            bookName: 'BookA',
            author: '作者乙',
            readTime: 200,
            lastRead: 200,
          ),
        ],
      );

      final shows = await readRecordDao.allShow;
      expect(shows.length, 2);
    });
  });

  group('search 搜索条件', () {
    test('按书名可搜到作者非空的记录', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '作者甲',
          readTime: 100,
          lastRead: 100,
        ),
      );

      final shows = await readRecordDao.search('BookA');
      expect(shows.length, 1);
    });

    test('按作者可搜到记录', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '作者甲',
          readTime: 100,
          lastRead: 100,
        ),
      );

      final shows = await readRecordDao.search('作者');
      expect(shows.length, 1);
    });

    test('无匹配返回空', () async {
      await readRecordDao.insertReadRecord(
        record: ReadRecord(
          deviceId: 'dev1',
          bookName: 'BookA',
          author: '作者甲',
          readTime: 100,
          lastRead: 100,
        ),
      );

      final shows = await readRecordDao.search('不存在');
      expect(shows, isEmpty);
    });
  });
}
