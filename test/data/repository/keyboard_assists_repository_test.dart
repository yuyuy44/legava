import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava_flutter/data/app_database_schema.dart' hide KeyboardAssist;
import 'package:legava_flutter/data/dao/keyboard_assists_dao.dart';
import 'package:legava_flutter/data/entities/keyboard_assist.dart';
import 'package:legava_flutter/data/repository/keyboard_assists_repository.dart';

AppDatabase createTestDb() => AppDatabase(NativeDatabase.memory());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late KeyboardAssistsRepository repo;

  setUp(() {
    db = createTestDb();
    repo = KeyboardAssistsRepository(dao: KeyboardAssistsDao(db));
  });

  tearDown(() async {
    await db.close();
  });

  // 注：AppDatabase 创建时会预置若干键盘辅助，测试以相对增量 + 唯一 type 断言。
  KeyboardAssist a(
    int type,
    String key, {
    String value = 'v',
    int serial = 0,
  }) =>
      KeyboardAssist(type: type, key: key, value: value, serialNo: serial);

  group('查询', () {
    test('all / getByType（唯一 type 避免预置数据）', () async {
      final base = (await repo.all()).length;
      await repo.insert(assistList: [a(99, 'k1'), a(98, 'k2')]);
      expect((await repo.all()).length, base + 2);
      expect(await repo.getByType(99), hasLength(1));
    });

    test('maxSerialNo 反映最大序号', () async {
      await repo.insert(assist: a(99, 'k1', serial: 99));
      expect(await repo.maxSerialNo, 99);
    });

    test('watchByType 过滤对应类型', () async {
      final emitted = <int>[];
      final sub = repo.watchByType(99).listen((list) => emitted.add(list.length));

      await repo.insert(assist: a(99, 'k1'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await sub.cancel();

      expect(emitted.last, 1);
    });
  });

  group('写入', () {
    test('insert 单条与批量', () async {
      final base = (await repo.all()).length;
      await repo.insert(assist: a(99, 'k1'));
      await repo.insert(assistList: [a(98, 'k2'), a(97, 'k3')]);
      expect((await repo.all()).length, base + 3);
    });

    test('update 修改值', () async {
      await repo.insert(assist: a(99, 'k1', value: 'old'));
      await repo.update(assist: a(99, 'k1', value: 'new'));
      expect((await repo.getByType(99)).first.value, 'new');
    });

    test('remove 删除配置', () async {
      await repo.insert(assist: a(99, 'k1'));
      await repo.remove(assist: a(99, 'k1'));
      expect(await repo.getByType(99), isEmpty);
    });
  });
}
