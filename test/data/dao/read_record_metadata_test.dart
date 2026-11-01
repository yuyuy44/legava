// 阅读记录展示元数据的回归测试
//
// 背景：`bookName` / `author` 是身份键（合并、累计时长、恢复匹配都靠它们），
// 用户改书名只能写展示列；展示列要能落库、能在聚合列表里读到，
// 并且旧备份（没有这三列）不能把新编辑冲掉。
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart' hide ReadRecord;
import 'package:legava/data/dao/read_record_dao.dart';
import 'package:legava/data/entities/read_record.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late ReadRecordDao dao;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    dao = ReadRecordDao(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('默认展示名等于身份键', () {
    final record = ReadRecord(deviceId: 'dev', bookName: '原名', author: '原作者');
    expect(record.displayBookName, '原名');
    expect(record.displayAuthor, '原作者');
  });

  test('作者为空时展示名退回 resolvedAuthor', () {
    final record = ReadRecord(
      deviceId: 'dev',
      bookName: '书',
      author: '',
      resolvedAuthor: '补全作者',
    );
    expect(record.displayAuthor, '补全作者');
  });

  test('编辑展示名后列表读到新名字，身份键不变', () async {
    await dao.insertReadRecord(
      record: ReadRecord(
        deviceId: 'dev',
        bookName: '原名',
        author: '作者',
        readTime: 10,
        lastRead: 1000,
      ),
    );

    await dao.updateDisplayMetadata(
      bookName: '原名',
      author: '作者',
      displayBookName: '改过的名字',
      displayAuthor: '改过的作者',
    );

    final rows = await dao.allShow;
    expect(rows.length, 1);
    expect(rows.first.shownBookName, '改过的名字');
    expect(rows.first.shownAuthor, '改过的作者');
    // 身份键不动，否则同一条记录会被拆成两条
    expect(rows.first.bookName, '原名');
    expect(rows.first.author, '作者');
  });

  test('增量保存不会冲掉已编辑的展示名', () async {
    await dao.insertReadRecord(
      record: ReadRecord(
        deviceId: 'dev',
        bookName: '原名',
        author: '作者',
        readTime: 10,
        lastRead: 1000,
      ),
    );
    await dao.updateDisplayMetadata(
      bookName: '原名',
      author: '作者',
      displayBookName: '改过的名字',
      displayAuthor: '作者',
    );

    // 阅读器写回时用的是内存里的记录（展示名可能还是默认值）
    await dao.saveReadRecordDelta(
      ReadRecord(
        deviceId: 'dev',
        bookName: '原名',
        author: '作者',
        readTime: 0,
        lastRead: 2000,
      ),
      500,
    );

    final rows = await dao.allShow;
    expect(rows.first.shownBookName, '改过的名字', reason: '库里编辑时间较新，展示名应以库为准');
  });

  test('旧备份（无展示列）不覆盖较新的编辑', () {
    final current = ReadRecord(
      deviceId: 'dev',
      bookName: '原名',
      author: '作者',
      displayBookName: '新名字',
      metadataEditedAt: 2000,
    );
    final incoming = ReadRecord(
      deviceId: 'dev',
      bookName: '原名',
      author: '作者',
      displayBookName: '原名',
      metadataEditedAt: 0,
    );

    final merged = incoming.withDisplayMetadata(current);
    expect(merged.displayBookName, '新名字');
    expect(merged.metadataEditedAt, 2000);
  });

  test('更晚的编辑覆盖较早的编辑', () {
    final current = ReadRecord(
      deviceId: 'dev',
      bookName: '原名',
      author: '作者',
      displayBookName: '旧名字',
      metadataEditedAt: 1000,
    );
    final incoming = ReadRecord(
      deviceId: 'dev',
      bookName: '原名',
      author: '作者',
      displayBookName: '新名字',
      metadataEditedAt: 3000,
    );

    final merged = incoming.withDisplayMetadata(current);
    expect(merged.displayBookName, '新名字');
  });

  test('renameBook 只改展示列，身份键不变', () async {
    await dao.insertReadRecord(
      record: ReadRecord(
        deviceId: 'dev',
        bookName: '原名',
        author: '作者',
        readTime: 10,
        lastRead: 1000,
      ),
    );

    await dao.renameBook('原名', '作者', '新名', '新作者');

    final rows = await dao.allShow;
    expect(rows.length, 1);
    expect(rows.first.shownBookName, '新名');
    expect(rows.first.shownAuthor, '新作者');
    // 身份键不能动，否则时长会被拆成两条记录
    expect(rows.first.bookName, '原名');
    expect(rows.first.author, '作者');
  });

  test('renameBook 新书名为空时不动', () async {
    await dao.insertReadRecord(
      record: ReadRecord(
        deviceId: 'dev',
        bookName: '原名',
        author: '作者',
        readTime: 10,
        lastRead: 1000,
      ),
    );

    await dao.renameBook('原名', '作者', '   ', '新作者');

    final rows = await dao.allShow;
    expect(rows.first.shownBookName, '原名');
  });
}
