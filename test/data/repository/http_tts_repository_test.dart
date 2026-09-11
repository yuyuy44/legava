import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide HttpTTS;
import 'package:legava_flutter/data/dao/http_tts_dao.dart';
import 'package:legava_flutter/data/entities/http_tts.dart';
import 'package:legava_flutter/data/repository/http_tts_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late HttpTtsRepository repo;

  setUp(() {
    db = createTestDb();
    repo = HttpTtsRepository(dao: HttpTTSDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  // 显式传入 id：实体默认 id 由 DateTime.now() 生成，批量构造同毫秒会主键碰撞。
  HttpTTS t(String name, int id) => HttpTTS(id: id, name: name, url: 'https://tts/$name');

  group('查询', () {
    test('all / count / findById / getName', () async {
      await repo.insert(tts: t('a', 1));
      final id = (await repo.all()).first.id;
      expect(await repo.count(), 1);
      expect((await repo.findById(id))?.name, 'a');
      expect(await repo.getName(id), 'a');
    });

    test('watchAll 在数据变更后推送新值', () async {
      final emitted = <int>[];
      final sub = repo.watchAll().listen((list) => emitted.add(list.length));

      await repo.insert(tts: t('a', 2));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted, contains(1));
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      await repo.insert(tts: t('a', 3));
      await repo.insert(ttsList: [t('b', 4), t('c', 5)]);
      expect(await repo.count(), 3);
    });

    test('update 修改引擎', () async {
      await repo.insert(tts: t('a', 6));
      await repo.update(tts: t('a', 6).copyWith(name: 'renamed'));
      expect((await repo.findById(6))?.name, 'renamed');
    });

    test('remove 删除引擎', () async {
      await repo.insert(tts: t('a', 7));
      await repo.remove(tts: t('a', 7).copyWith(id: 7));
      expect(await repo.count(), 0);
    });

    test('deleteDefault 仅删除 id < 0 的记录', () async {
      await repo.insert(ttsList: [t('def', -1), t('keep', 10)]);
      await repo.deleteDefault();
      expect(await repo.count(), 1);
      expect((await repo.findById(10))?.name, 'keep');
    });
  });
}
