import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database_schema.dart'
    hide RssReadRecord;
import 'package:legado_flutter/data/dao/rss_read_record_dao.dart';
import 'package:legado_flutter/data/entities/rss_read_record.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late RssReadRecordDao dao;

  setUp(() {
    db = createTestDb();
    dao = RssReadRecordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create RssReadRecord instances
  RssReadRecord makeRecord({
    String record = 'https://example.com/article',
    String? title,
    int? readTime,
    bool read = true,
  }) {
    return RssReadRecord(
      record: record,
      title: title,
      readTime: readTime,
      read: read,
    );
  }

  group('RssReadRecordDao', () {
    // ==================== getRecords ====================

    test('getRecords returns empty list when no records exist', () async {
      final result = await dao.getRecords();
      expect(result, isEmpty);
    });

    test(
      'getRecords returns all records ordered by readTime descending',
      () async {
        final r1 = makeRecord(record: 'rec1', readTime: 100);
        final r2 = makeRecord(record: 'rec2', readTime: 300);
        final r3 = makeRecord(record: 'rec3', readTime: 200);

        await dao.insertRecord(recordList: [r1, r2, r3]);

        final result = await dao.getRecords();
        expect(result.length, 3);
        expect(result[0].record, 'rec2'); // readTime 300
        expect(result[1].record, 'rec3'); // readTime 200
        expect(result[2].record, 'rec1'); // readTime 100
      },
    );

    test('getRecords returns records with null readTime', () async {
      final r1 = makeRecord(record: 'rec1', readTime: 100);
      final r2 = makeRecord(record: 'rec2', readTime: null);

      await dao.insertRecord(recordList: [r1, r2]);

      final result = await dao.getRecords();
      expect(result.length, 2);
    });

    // ==================== countRecords ====================

    test('countRecords returns 0 when no records exist', () async {
      final count = await dao.countRecords;
      expect(count, 0);
    });

    test('countRecords returns correct count after inserts', () async {
      await dao.insertRecord(
        recordList: [
          makeRecord(record: 'rec1'),
          makeRecord(record: 'rec2'),
          makeRecord(record: 'rec3'),
        ],
      );

      final count = await dao.countRecords;
      expect(count, 3);
    });

    test('countRecords reflects deletions', () async {
      await dao.insertRecord(
        recordList: [
          makeRecord(record: 'rec1'),
          makeRecord(record: 'rec2'),
        ],
      );

      expect(await dao.countRecords, 2);

      await dao.deleteAllRecord();

      expect(await dao.countRecords, 0);
    });

    // ==================== insertRecord ====================

    test('insertRecord inserts a single record', () async {
      final record = makeRecord(
        record: 'single-rec',
        title: 'Single Article',
        readTime: 500,
        read: true,
      );
      await dao.insertRecord(record: record);

      final result = await dao.getRecords();
      expect(result.length, 1);
      expect(result.first.record, 'single-rec');
      expect(result.first.title, 'Single Article');
      expect(result.first.readTime, 500);
      expect(result.first.read, true);
    });

    test('insertRecord inserts a list of records', () async {
      final List<RssReadRecord> records = [
        makeRecord(record: 'list1', title: 'Item 1'),
        makeRecord(record: 'list2', title: 'Item 2'),
      ];
      await dao.insertRecord(recordList: records);

      final result = await dao.getRecords();
      expect(result.length, 2);
    });

    test(
      'insertRecord inserts both record and recordList when both provided',
      () async {
        final singleRecord = makeRecord(record: 'single', title: 'Single');
        final List<RssReadRecord> recordList = [
          makeRecord(record: 'list1', title: 'List 1'),
          makeRecord(record: 'list2', title: 'List 2'),
        ];
        await dao.insertRecord(record: singleRecord, recordList: recordList);

        final result = await dao.getRecords();
        expect(result.length, 3);
      },
    );

    test('insertRecord ignores duplicate record (same primary key)', () async {
      final record = makeRecord(
        record: 'dup-rec',
        title: 'Original Title',
        readTime: 100,
      );
      await dao.insertRecord(record: record);

      final duplicate = makeRecord(
        record: 'dup-rec',
        title: 'Updated Title',
        readTime: 200,
      );
      await dao.insertRecord(record: duplicate);

      final result = await dao.getRecords();
      // InsertOrIgnore keeps the original row
      expect(result.length, 1);
      expect(result.first.title, 'Original Title');
      expect(result.first.readTime, 100);
    });

    test('insertRecord with empty recordList does nothing extra', () async {
      await dao.insertRecord(recordList: []);

      final result = await dao.getRecords();
      expect(result, isEmpty);
    });

    test(
      'insertRecord with null record and null recordList does nothing',
      () async {
        await dao.insertRecord();

        final result = await dao.getRecords();
        expect(result, isEmpty);
      },
    );

    // ==================== deleteAllRecord ====================

    test('deleteAllRecord removes all records', () async {
      await dao.insertRecord(
        recordList: [
          makeRecord(record: 'rec1'),
          makeRecord(record: 'rec2'),
          makeRecord(record: 'rec3'),
        ],
      );

      await dao.deleteAllRecord();

      final result = await dao.getRecords();
      expect(result, isEmpty);
    });

    test('deleteAllRecord on empty database does not throw', () async {
      await dao.deleteAllRecord();

      final result = await dao.getRecords();
      expect(result, isEmpty);
    });

    // ==================== Nullable fields ====================

    test('inserted record preserves nullable fields correctly', () async {
      final record = makeRecord(
        record: 'full-rec',
        title: 'Full Article',
        readTime: 1234567890,
        read: false,
      );
      await dao.insertRecord(record: record);

      final result = await dao.getRecords();
      expect(result.length, 1);
      expect(result.first.record, 'full-rec');
      expect(result.first.title, 'Full Article');
      expect(result.first.readTime, 1234567890);
      expect(result.first.read, false);
    });

    test(
      'inserted record with null optional fields returns null for those fields',
      () async {
        final record = makeRecord(
          record: 'minimal-rec',
          title: null,
          readTime: null,
          read: true,
        );
        await dao.insertRecord(record: record);

        final result = await dao.getRecords();
        expect(result.length, 1);
        expect(result.first.record, 'minimal-rec');
        expect(result.first.title, isNull);
        expect(result.first.readTime, isNull);
        expect(result.first.read, true);
      },
    );
  });
}
