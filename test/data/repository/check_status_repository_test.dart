import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/repository/check_status_repository.dart';

void main() {
  test('CheckStatusRepository 解析状态快照', () {
    const url = 'https://example.com';
    final values = {
      CheckStatusRepository.statusKey(url): 'FAILED|搜索失效 | boom',
      CheckStatusRepository.statusAtKey(url): '123',
      CheckStatusRepository.revisionKey(url): 'rev',
      CheckStatusRepository.logKey(url): 'log',
    };
    final snapshot = CheckStatusRepository.parse(url, values);
    expect(snapshot.status, 'FAILED');
    expect(snapshot.detail, contains('搜索失效'));
    expect(snapshot.detail, contains('boom'));
    expect(snapshot.checkedAt, 123);
    expect(snapshot.revision, 'rev');
    expect(snapshot.log, 'log');
  });

  test('buildCaches 按可选字段生成 cache 行', () {
    final rows = CheckStatusRepository.buildCaches(
      url: 'u',
      status: 'passed',
      checkedAt: 1,
      sourceRevision: 'rev',
      fullLog: 'log',
    );
    final keys = rows.map((row) => row.key.value).toList();
    expect(keys, contains(CheckStatusRepository.statusKey('u')));
    expect(keys, contains(CheckStatusRepository.statusAtKey('u')));
    expect(keys, contains(CheckStatusRepository.revisionKey('u')));
    expect(keys, contains(CheckStatusRepository.logKey('u')));
  });
}
