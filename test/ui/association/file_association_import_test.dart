import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/file_association_view_model.dart';

import '../../test_helper.dart';

void main() {
  setUp(() async => await setUpTestEnv());
  tearDown(() async => await tearDownTestEnv());

  test('普通本地路径可分发书源 JSON（含 BOM）', () async {
    final file = File(
      '${Directory.systemTemp.path}/legava_file_assoc_import.json',
    );
    await file.writeAsString(
      '\uFEFF[{"book_source_url":"https://file-assoc.test/source"}]',
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(fileAssociationViewModelProvider.notifier);

    await notifier.dispatchIntent(file.path);

    final state = container.read(fileAssociationViewModelProvider);
    expect(state.error, isNull);
    expect(state.importData, isNotNull);
    expect(state.importData!['bookSource'], contains('file-assoc.test'));

    notifier.clearImportData();
    expect(container.read(fileAssociationViewModelProvider).importData, isNull);
  });

  test('订阅源 JSON 分发为 rssSource 并可清理状态', () async {
    final file = File(
      '${Directory.systemTemp.path}/legava_file_assoc_rss.json',
    );
    await file.writeAsString(
      '[{"sourceName":"测试订阅","sourceUrl":"https://rss.test/feed"}]',
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    final container = ProviderContainer();
    addTearDown(container.dispose);
    final notifier = container.read(fileAssociationViewModelProvider.notifier);

    await notifier.dispatchIntent(file.path);

    final state = container.read(fileAssociationViewModelProvider);
    expect(state.error, isNull);
    expect(state.importData!['rssSource'], contains('rss.test/feed'));

    notifier.clearImportData();
    expect(container.read(fileAssociationViewModelProvider).importData, isNull);
  });
}
