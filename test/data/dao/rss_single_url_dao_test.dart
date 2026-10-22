import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/app_database_schema.dart' as schema;
import 'package:legava/data/dao/rss_source_dao.dart';
import 'package:legava/data/entities/rss_source.dart';

/// `single_url` 的读写链路
///
/// 单 URL 源（如「源仓库(官方纯净)」）打开时会走 `RssSingleUrlPage`
/// （直接显示网页）。如果这个标志在落库/读取时丢了，就会掉到
/// 「分类 → 列表解析」路径，表现为打开空白、调试显示 0 条。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late schema.AppDatabase db;
  late RssSourceDao dao;

  setUp(() {
    db = schema.AppDatabase(NativeDatabase.memory());
    dao = RssSourceDao(db);
  });
  tearDown(() async => db.close());

  RssSource buildSource() => RssSource(
        sourceUrl: 'http://yckceo.vip',
        sourceName: '源仓库(官方纯净)',
        singleUrl: true,
      );

  test('JSON 导入保留 single_url', () {
    final source = RssSource.fromJson(<String, dynamic>{
      'source_url': 'http://yckceo.vip',
      'source_name': '源仓库(官方纯净)',
      'single_url': true,
    });
    expect(source.singleUrl, isTrue);
  });

  test('DAO 写入后读回仍是单 URL 源', () async {
    await dao.insertRssSource(rssSource: buildSource());

    final loaded = await dao.getByKey('http://yckceo.vip');
    expect(loaded, isNotNull);
    expect(loaded!.singleUrl, isTrue);
    expect(loaded.enableJs, isTrue);
  });

  test('update 不丢 single_url', () async {
    await dao.insertRssSource(rssSource: buildSource());

    final loaded = await dao.getByKey('http://yckceo.vip');
    loaded!.sourceName = '改名';
    await dao.updateRssSource(rssSource: loaded);

    final again = await dao.getByKey('http://yckceo.vip');
    expect(again!.singleUrl, isTrue);
    expect(again.sourceName, '改名');
  });

  test('列表查询同样带出 single_url', () async {
    await dao.insertRssSource(rssSource: buildSource());

    final all = await dao.getRssSources(['http://yckceo.vip']);
    expect(all, hasLength(1));
    expect(all.first.singleUrl, isTrue);
  });
}
