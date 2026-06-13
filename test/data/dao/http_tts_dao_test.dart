import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:legado_flutter/data/app_database.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/app_database_schema.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/dao/http_tts_dao.dart' hide isNull, isNotNull;
import 'package:legado_flutter/data/entities/http_tts.dart' as ht;

AppDatabase createTestDb() {
  return AppDatabase(NativeDatabase.memory());
}

void main() {
  late AppDatabase db;
  late HttpTTSDao httpTTSDao;

  setUp(() {
    db = createTestDb();
    httpTTSDao = HttpTTSDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // =========================================================================
  // Helper: create a test HttpTTS entity
  // =========================================================================
  ht.HttpTTS createTestTTS({
    int? id,
    String name = 'TestTTS',
    String url = 'https://tts.example.com',
    String? contentType,
    String? concurrentRate,
    String? loginUrl,
    String? loginUi,
    String? header,
    String? jsLib,
    bool enabledCookieJar = false,
    String? loginCheckJs,
    int? lastUpdateTime,
  }) {
    return ht.HttpTTS(
      id: id,
      name: name,
      url: url,
      contentType: contentType,
      concurrentRate: concurrentRate,
      loginUrl: loginUrl,
      loginUi: loginUi,
      header: header,
      jsLib: jsLib,
      enabledCookieJar: enabledCookieJar,
      loginCheckJs: loginCheckJs,
      lastUpdateTime: lastUpdateTime,
    );
  }

  // =========================================================================
  // insertHttpTTS
  // =========================================================================
  group('insertHttpTTS', () {
    test('insert a single HttpTTS', () async {
      final tts = createTestTTS(id: 1, name: 'TTS1');
      await httpTTSDao.insertHttpTTS(tts: tts);

      final result = await httpTTSDao.get(1);
      expect(result, isNotNull);
      expect(result!.id, 1);
      expect(result.name, 'TTS1');
      expect(result.url, 'https://tts.example.com');
    });

    test('insert multiple HttpTTS via ttsList', () async {
      final List<ht.HttpTTS> ttsList = [
        createTestTTS(id: 1, name: 'Alpha'),
        createTestTTS(id: 2, name: 'Beta'),
        createTestTTS(id: 3, name: 'Gamma'),
      ];
      await httpTTSDao.insertHttpTTS(ttsList: ttsList);

      final all = await httpTTSDao.all;
      expect(all.length, 3);
    });

    test('insert both single and list at the same time', () async {
      final single = createTestTTS(id: 10, name: 'Single');
      final List<ht.HttpTTS> list = [
        createTestTTS(id: 20, name: 'ListA'),
        createTestTTS(id: 30, name: 'ListB'),
      ];
      await httpTTSDao.insertHttpTTS(tts: single, ttsList: list);

      expect((await httpTTSDao.get(10))!.name, 'Single');
      expect((await httpTTSDao.get(20))!.name, 'ListA');
      expect((await httpTTSDao.get(30))!.name, 'ListB');
    });

    test('insert with null tts and null ttsList does nothing', () async {
      await httpTTSDao.insertHttpTTS();
      final all = await httpTTSDao.all;
      expect(all, isEmpty);
    });

    test('insert with empty ttsList does nothing', () async {
      await httpTTSDao.insertHttpTTS(ttsList: <ht.HttpTTS>[]);
      final all = await httpTTSDao.all;
      expect(all, isEmpty);
    });

    test('insert replaces existing HttpTTS with same id', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'Old'),
      );
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'New'),
      );

      final result = await httpTTSDao.get(1);
      expect(result!.name, 'New');
    });
  });

  // =========================================================================
  // all (query all ordered by name)
  // =========================================================================
  group('all', () {
    test('returns empty list when no data', () async {
      final all = await httpTTSDao.all;
      expect(all, isEmpty);
    });

    test('returns all items ordered by name', () async {
      await httpTTSDao.insertHttpTTS(ttsList: <ht.HttpTTS>[
        createTestTTS(id: 1, name: 'Charlie'),
        createTestTTS(id: 2, name: 'Alpha'),
        createTestTTS(id: 3, name: 'Bravo'),
      ]);

      final all = await httpTTSDao.all;
      expect(all.length, 3);
      expect(all[0].name, 'Alpha');
      expect(all[1].name, 'Bravo');
      expect(all[2].name, 'Charlie');
    });
  });

  // =========================================================================
  // flowAll
  // =========================================================================
  group('flowAll', () {
    test('emits empty list initially', () async {
      final stream = httpTTSDao.flowAll();
      final firstEmission = await stream.first;
      expect(firstEmission, isEmpty);
    });

    test('emits updated list after insert', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'StreamTTS'),
      );

      final stream = httpTTSDao.flowAll();
      final emission = await stream.first;
      expect(emission.length, 1);
      expect(emission[0].name, 'StreamTTS');
    });
  });

  // =========================================================================
  // count
  // =========================================================================
  group('count', () {
    test('returns 0 when no data', () async {
      final count = await httpTTSDao.count;
      expect(count, 0);
    });

    test('returns correct count after inserts', () async {
      await httpTTSDao.insertHttpTTS(ttsList: <ht.HttpTTS>[
        createTestTTS(id: 1, name: 'A'),
        createTestTTS(id: 2, name: 'B'),
        createTestTTS(id: 3, name: 'C'),
      ]);

      final count = await httpTTSDao.count;
      expect(count, 3);
    });
  });

  // =========================================================================
  // get (by id)
  // =========================================================================
  group('get', () {
    test('returns null for non-existent id', () async {
      final result = await httpTTSDao.get(999);
      expect(result, isNull);
    });

    test('returns correct HttpTTS by id', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 42, name: 'Found'),
      );

      final result = await httpTTSDao.get(42);
      expect(result, isNotNull);
      expect(result!.id, 42);
      expect(result.name, 'Found');
    });

    test('maps all fields correctly', () async {
      final tts = ht.HttpTTS(
        id: 100,
        name: 'FullFields',
        url: 'https://full.example.com',
        contentType: 'audio/mp3',
        concurrentRate: '10',
        loginUrl: 'https://login.example.com',
        loginUi: '{"user":"text"}',
        header: '{"Authorization":"Bearer x"}',
        jsLib: 'lib.js',
        enabledCookieJar: true,
        loginCheckJs: 'check()',
        lastUpdateTime: 1700000000,
      );
      await httpTTSDao.insertHttpTTS(tts: tts);

      final result = await httpTTSDao.get(100);
      expect(result, isNotNull);
      expect(result!.id, 100);
      expect(result.name, 'FullFields');
      expect(result.url, 'https://full.example.com');
      expect(result.contentType, 'audio/mp3');
      expect(result.concurrentRate, '10');
      expect(result.loginUrl, 'https://login.example.com');
      expect(result.loginUi, '{"user":"text"}');
      expect(result.header, '{"Authorization":"Bearer x"}');
      expect(result.jsLib, 'lib.js');
      expect(result.enabledCookieJar, true);
      expect(result.loginCheckJs, 'check()');
      expect(result.lastUpdateTime, 1700000000);
    });
  });

  // =========================================================================
  // getName
  // =========================================================================
  group('getName', () {
    test('returns null for non-existent id', () async {
      final name = await httpTTSDao.getName(999);
      expect(name, isNull);
    });

    test('returns correct name for existing id', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 5, name: 'NamedTTS'),
      );

      final name = await httpTTSDao.getName(5);
      expect(name, 'NamedTTS');
    });
  });

  // =========================================================================
  // updateHttpTTS
  // =========================================================================
  group('updateHttpTTS', () {
    test('update a single HttpTTS', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'Before'),
      );
      await httpTTSDao.updateHttpTTS(
        tts: createTestTTS(id: 1, name: 'After'),
      );

      final result = await httpTTSDao.get(1);
      expect(result!.name, 'After');
    });

    test('update non-existent HttpTTS does not insert it', () async {
      await httpTTSDao.updateHttpTTS(
        tts: createTestTTS(id: 999, name: 'Ghost'),
      );

      final result = await httpTTSDao.get(999);
      expect(result, isNull);
    });

    test('update multiple HttpTTS via ttsList', () async {
      await httpTTSDao.insertHttpTTS(ttsList: <ht.HttpTTS>[
        createTestTTS(id: 1, name: 'Old1'),
        createTestTTS(id: 2, name: 'Old2'),
      ]);
      await httpTTSDao.updateHttpTTS(ttsList: <ht.HttpTTS>[
        createTestTTS(id: 1, name: 'New1'),
        createTestTTS(id: 2, name: 'New2'),
      ]);

      expect((await httpTTSDao.get(1))!.name, 'New1');
      expect((await httpTTSDao.get(2))!.name, 'New2');
    });

    test('update with null tts and null ttsList does nothing', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'Unchanged'),
      );
      await httpTTSDao.updateHttpTTS();

      expect((await httpTTSDao.get(1))!.name, 'Unchanged');
    });
  });

  // =========================================================================
  // deleteHttpTTS
  // =========================================================================
  group('deleteHttpTTS', () {
    test('delete a single HttpTTS', () async {
      final tts = createTestTTS(id: 1, name: 'ToDelete');
      await httpTTSDao.insertHttpTTS(tts: tts);
      await httpTTSDao.deleteHttpTTS(tts: tts);

      final result = await httpTTSDao.get(1);
      expect(result, isNull);
    });

    test('delete multiple HttpTTS via ttsList', () async {
      final List<ht.HttpTTS> ttsList = [
        createTestTTS(id: 1, name: 'A'),
        createTestTTS(id: 2, name: 'B'),
        createTestTTS(id: 3, name: 'C'),
      ];
      await httpTTSDao.insertHttpTTS(ttsList: ttsList);
      await httpTTSDao.deleteHttpTTS(ttsList: [ttsList[0], ttsList[2]]);

      expect(await httpTTSDao.get(1), isNull);
      expect((await httpTTSDao.get(2))!.name, 'B');
      expect(await httpTTSDao.get(3), isNull);
    });

    test('delete with null tts and null ttsList does nothing', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'Keep'),
      );
      await httpTTSDao.deleteHttpTTS();

      expect((await httpTTSDao.get(1))!.name, 'Keep');
    });
  });

  // =========================================================================
  // deleteDefault
  // =========================================================================
  group('deleteDefault', () {
    test('deletes only HttpTTS with id < 0', () async {
      await httpTTSDao.insertHttpTTS(ttsList: <ht.HttpTTS>[
        createTestTTS(id: -1, name: 'Default1'),
        createTestTTS(id: -2, name: 'Default2'),
        createTestTTS(id: 1, name: 'User1'),
        createTestTTS(id: 2, name: 'User2'),
      ]);

      await httpTTSDao.deleteDefault();

      final all = await httpTTSDao.all;
      expect(all.length, 2);
      expect(all.every((t) => t.id > 0), isTrue);
    });

    test('does nothing when no default entries exist', () async {
      await httpTTSDao.insertHttpTTS(
        tts: createTestTTS(id: 1, name: 'OnlyUser'),
      );

      await httpTTSDao.deleteDefault();

      final all = await httpTTSDao.all;
      expect(all.length, 1);
      expect(all[0].name, 'OnlyUser');
    });

    test('deletes all entries with negative ids', () async {
      await httpTTSDao.insertHttpTTS(ttsList: <ht.HttpTTS>[
        createTestTTS(id: -10, name: 'Neg1'),
        createTestTTS(id: -5, name: 'Neg2'),
        createTestTTS(id: -1, name: 'Neg3'),
      ]);

      await httpTTSDao.deleteDefault();

      final count = await httpTTSDao.count;
      expect(count, 0);
    });
  });
}
