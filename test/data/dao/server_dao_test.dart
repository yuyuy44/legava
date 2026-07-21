import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart';
import 'package:legava_flutter/data/dao/server_dao.dart';
import 'package:legava_flutter/data/entities/server.dart' as s;

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late ServerDao dao;

  setUp(() {
    db = createTestDb();
    dao = ServerDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  // Helper to create a Server instance
  s.Server createServer({
    int? id,
    String name = 'TestServer',
    int type = 0,
    String? config,
    int sortNumber = 0,
  }) {
    return s.Server(
      id: id ?? DateTime.now().millisecondsSinceEpoch,
      name: name,
      type: type,
      config: config,
      sortNumber: sortNumber,
    );
  }

  group('ServerDao - insertServer', () {
    test('insert a single server', () async {
      final server = createServer(id: 1001, name: 'WebDAV1');
      await dao.insertServer(server: server);

      final result = await dao.get(1001);
      expect(result, isNotNull);
      expect(result!.id, equals(1001));
      expect(result.name, equals('WebDAV1'));
      expect(result.type, equals(0));
    });

    test('insert a list of servers', () async {
      final servers = [
        createServer(id: 2001, name: 'Server1', sortNumber: 1),
        createServer(id: 2002, name: 'Server2', sortNumber: 2),
      ];
      await dao.insertServer(serverList: servers);

      final all = await dao.all;
      expect(all.length, equals(2));
      expect(all[0].name, equals('Server1'));
      expect(all[1].name, equals('Server2'));
    });

    test('insert both single server and list simultaneously', () async {
      final single = createServer(id: 3001, name: 'Single');
      final list = [
        createServer(id: 3002, name: 'List1'),
        createServer(id: 3003, name: 'List2'),
      ];
      await dao.insertServer(server: single, serverList: list);

      final all = await dao.all;
      expect(all.length, equals(3));
    });

    test('insert with null server and null list does nothing', () async {
      await dao.insertServer();
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('insert with empty list does nothing for the list part', () async {
      final server = createServer(id: 4001, name: 'OnlyOne');
      await dao.insertServer(server: server, serverList: []);
      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].name, equals('OnlyOne'));
    });

    test('insert replaces on conflict', () async {
      final server1 = createServer(id: 5001, name: 'Original');
      await dao.insertServer(server: server1);

      final server2 = createServer(id: 5001, name: 'Replaced');
      await dao.insertServer(server: server2);

      final result = await dao.get(5001);
      expect(result!.name, equals('Replaced'));
    });
  });

  group('ServerDao - all', () {
    test('returns empty list when no servers', () async {
      final all = await dao.all;
      expect(all, isEmpty);
    });

    test('returns all servers sorted by sortNumber', () async {
      await dao.insertServer(
        serverList: [
          createServer(id: 6001, name: 'C', sortNumber: 3),
          createServer(id: 6002, name: 'A', sortNumber: 1),
          createServer(id: 6003, name: 'B', sortNumber: 2),
        ],
      );

      final all = await dao.all;
      expect(all.length, equals(3));
      expect(all[0].name, equals('A'));
      expect(all[1].name, equals('B'));
      expect(all[2].name, equals('C'));
    });
  });

  group('ServerDao - observeAll', () {
    test('emits updates when data changes', () async {
      final stream = dao.observeAll();

      // First emission should be empty
      final first = await stream.first;
      expect(first, isEmpty);

      // Insert a server and check next emission
      await dao.insertServer(
        server: createServer(id: 7001, name: 'StreamTest'),
      );

      final second = await stream.first;
      expect(second.length, equals(1));
      expect(second[0].name, equals('StreamTest'));
    });
  });

  group('ServerDao - get', () {
    test('returns server by id', () async {
      final server = createServer(
        id: 8001,
        name: 'FindMe',
        type: 0,
        config: '{"url":"http://example.com"}',
      );
      await dao.insertServer(server: server);

      final result = await dao.get(8001);
      expect(result, isNotNull);
      expect(result!.id, equals(8001));
      expect(result.name, equals('FindMe'));
      expect(result.config, equals('{"url":"http://example.com"}'));
    });

    test('returns null for non-existent id', () async {
      final result = await dao.get(99999);
      expect(result, isNull);
    });
  });

  group('ServerDao - updateServer', () {
    test('update a single server', () async {
      final server = createServer(id: 9001, name: 'BeforeUpdate');
      await dao.insertServer(server: server);

      final updated = server.copyWith(name: 'AfterUpdate');
      await dao.updateServer(server: updated);

      final result = await dao.get(9001);
      expect(result!.name, equals('AfterUpdate'));
    });

    test('update a list of servers', () async {
      final s1 = createServer(id: 10001, name: 'Old1', sortNumber: 1);
      final s2 = createServer(id: 10002, name: 'Old2', sortNumber: 2);
      await dao.insertServer(serverList: [s1, s2]);

      final u1 = s1.copyWith(name: 'New1');
      final u2 = s2.copyWith(name: 'New2');
      await dao.updateServer(serverList: [u1, u2]);

      final all = await dao.all;
      expect(all[0].name, equals('New1'));
      expect(all[1].name, equals('New2'));
    });

    test('update with null server and null list does nothing', () async {
      final server = createServer(id: 11001, name: 'Unchanged');
      await dao.insertServer(server: server);

      await dao.updateServer();

      final result = await dao.get(11001);
      expect(result!.name, equals('Unchanged'));
    });
  });

  group('ServerDao - deleteServer', () {
    test('delete a single server', () async {
      final server = createServer(id: 12001, name: 'ToDelete');
      await dao.insertServer(server: server);

      await dao.deleteServer(server: server);

      final result = await dao.get(12001);
      expect(result, isNull);
    });

    test('delete a list of servers', () async {
      final s1 = createServer(id: 13001, name: 'Del1');
      final s2 = createServer(id: 13002, name: 'Del2');
      final s3 = createServer(id: 13003, name: 'Keep');
      await dao.insertServer(serverList: [s1, s2, s3]);

      await dao.deleteServer(serverList: [s1, s2]);

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].name, equals('Keep'));
    });

    test('delete with null server and null list does nothing', () async {
      final server = createServer(id: 14001, name: 'Stay');
      await dao.insertServer(server: server);

      await dao.deleteServer();

      final result = await dao.get(14001);
      expect(result, isNotNull);
    });
  });

  group('ServerDao - deleteById', () {
    test('delete server by id', () async {
      final server = createServer(id: 15001, name: 'DeleteById');
      await dao.insertServer(server: server);

      await dao.deleteById(15001);

      final result = await dao.get(15001);
      expect(result, isNull);
    });

    test('delete by non-existent id does not throw', () async {
      // Should complete without error
      await dao.deleteById(99999);
    });
  });

  group('ServerDao - deleteDefault', () {
    test('delete only servers with id < 0', () async {
      final defaultServer = createServer(id: -1, name: 'Default');
      final normalServer = createServer(id: 16001, name: 'Normal');
      await dao.insertServer(serverList: [defaultServer, normalServer]);

      await dao.deleteDefault();

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].name, equals('Normal'));
    });

    test('delete multiple default servers', () async {
      await dao.insertServer(
        serverList: [
          createServer(id: -1, name: 'Default1'),
          createServer(id: -2, name: 'Default2'),
          createServer(id: 17001, name: 'Normal1'),
        ],
      );

      await dao.deleteDefault();

      final all = await dao.all;
      expect(all.length, equals(1));
      expect(all[0].name, equals('Normal1'));
    });
  });

  group('ServerDao - type mapping', () {
    test('type field is stored as text and parsed back to int', () async {
      final server = createServer(id: 18001, name: 'TypeTest', type: 0);
      await dao.insertServer(server: server);

      final result = await dao.get(18001);
      expect(result, isNotNull);
      expect(result!.type, equals(0));
    });

    test('config field stores and retrieves nullable string', () async {
      final withConfig = createServer(
        id: 19001,
        name: 'WithConfig',
        config: '{"url":"https://dav.example.com"}',
      );
      await dao.insertServer(server: withConfig);

      final result = await dao.get(19001);
      expect(result!.config, equals('{"url":"https://dav.example.com"}'));

      final withoutConfig = createServer(id: 19002, name: 'NoConfig');
      await dao.insertServer(server: withoutConfig);

      final result2 = await dao.get(19002);
      expect(result2!.config, isNull);
    });
  });
}
