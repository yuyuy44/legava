import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/services/check_source_service.dart';
import 'package:legava/data/app_database.dart';

import '../test_helper.dart';

void main() {
  setUp(() async => setUpTestEnv());
  tearDown(() async => tearDownTestEnv());

  test('缺结果的书源按 NOT_COMPLETED 展示并剥掉消息时间戳', () async {
    await appDb.bookSourceDao.insertBookSource(
      bookSource: BookSource()
        ..bookSourceUrl = 'https://a'
        ..bookSourceName = '书源A',
    );
    final rows = await CheckSourceService.resultsFromSnapshot(
      const CheckSourceSnapshot(
        {'https://a': '[12:34.567] 校验中', 'https://b': '[12:34.567] 失败'},
        {
          'https://b': CheckSourceResult(
            CheckSourceStatus.failed,
            '搜索失效 | 解析失败|校验超时',
          ),
        },
      ),
    );

    final a = rows.singleWhere((row) => row['url'] == 'https://a');
    expect(a['name'], '书源A');
    expect(a['status'], 'NOT_COMPLETED');
    expect(a['error'], '校验中');

    final b = rows.singleWhere((row) => row['url'] == 'https://b');
    expect(b['name'], 'https://b');
    expect(b['status'], 'FAILED');
    expect(b['groups'], contains('搜索失效'));
    expect(b['groups'], contains('校验超时'));
    expect(b['error'], contains('解析失败'));
    expect(b['error'], isNot(contains('搜索失效')));
  });

  test('messages 为空时以 results 作为行集合', () async {
    final rows = await CheckSourceService.resultsFromSnapshot(
      const CheckSourceSnapshot({}, {
        'https://x': CheckSourceResult(CheckSourceStatus.uncheckable, '无法校验'),
      }),
    );
    expect(rows.single['url'], 'https://x');
    expect(rows.single['status'], 'UNCHECKABLE');
  });
}
