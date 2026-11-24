import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/helpers/rule_big_data_help.dart';
import 'package:legava/ui/association/import_book_source_view_model.dart';

import '../../test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  RuleBigDataHelp.enableMemoryStorage();

  test('导出的书源数组可还原为书源', () {
    final source = BookSource(
      bookSourceUrl: 'https://export-import.test/source',
      bookSourceName: '测试书源',
    );
    final json = const JsonEncoder.withIndent('  ').convert([source.toJson()]);
    final decoded = jsonDecode(json) as List;
    final restored = decoded
        .map((e) => BookSource.fromJson(e as Map<String, dynamic>))
        .toList();

    expect(restored.single.bookSourceUrl, source.bookSourceUrl);
    expect(restored.single.bookSourceName, source.bookSourceName);
  });

  test('上游 camelCase 书源 JSON 也能导入', () {
    final source = BookSource.fromJson(<String, dynamic>{
      'bookSourceUrl': 'https://upstream.test/source',
      'bookSourceName': '上游书源',
    });
    expect(source.bookSourceUrl, 'https://upstream.test/source');
    expect(source.bookSourceName, '上游书源');
  });

  test('普通本地路径能导入书源（对齐上游，不使用 @ 前缀）', () async {
    await setUpTestEnv();
    addTearDown(tearDownTestEnv);

    final file = File(
      '${Directory.systemTemp.path}/legava_local_path_import_test.json',
    );
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert([
        {
          'book_source_url': 'https://local-path.test/source',
          'book_source_name': '本地路径书源',
        },
      ]),
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(importBookSourceViewModelProvider.notifier);
    await notifier.importSource(file.path);

    final state = container.read(importBookSourceViewModelProvider);
    expect(state.error, isNull);
    expect(state.sources, hasLength(1));
    expect(state.sources.single.source.bookSourceUrl,
        'https://local-path.test/source');
  });

  test('Windows 反斜杠本地路径能导入书源', () async {
    await setUpTestEnv();
    addTearDown(tearDownTestEnv);

    final file = File(
      '${Directory.systemTemp.path}/legava_backslash_import_test.json',
    );
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert([
        {'book_source_url': 'https://backslash.test/source'},
      ]),
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(importBookSourceViewModelProvider.notifier);
    final input = Platform.isWindows
        ? file.path.replaceAll('/', r'\')
        : file.path;
    await notifier.importSource(input);

    final state = container.read(importBookSourceViewModelProvider);
    expect(state.error, isNull);
    expect(state.sources, hasLength(1));
  });
}
