import 'package:drift/native.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart'
    hide isNull, isNotNull, ReadRecord;
import 'package:legado_flutter/data/dao/read_record_dao.dart'
    hide isNull, isNotNull;
import 'package:legado_flutter/data/entities/read_record.dart';

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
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
}
