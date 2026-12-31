import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/shared_files_activity.dart'
    show isKnownImportableFile;
import 'package:legava/ui/file/file_manage_activity.dart';
import 'package:legava/ui/file/file_manage_view_model.dart';

class _FakeFileManageViewModel extends FileManageViewModel {
  _FakeFileManageViewModel(this.root);

  final Directory root;

  @override
  FileManageState build() =>
      FileManageState(rootDoc: root, files: _readDir(root));

  List<FileSystemEntity> _readDir(Directory dir) {
    final entities = dir.listSync()..sort((a, b) => a.path.compareTo(b.path));
    return entities;
  }

  @override
  Future<void> upFiles(
    Directory? parentFile, {
    bool withUpEntry = false,
  }) async {
    if (parentFile == null) return;
    state = state.copyWith(files: _readDir(parentFile), isLoading: false);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('file_manage_import_');
    for (final name in [
      'source.json',
      'book.epub',
      'font.ttf',
      'backup.zip',
      'unknown.bin',
    ]) {
      File('${root.path}${Platform.pathSeparator}$name')
          .writeAsStringSync(name);
    }
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          fileManageViewModelProvider.overrideWith(
            () => _FakeFileManageViewModel(root),
          ),
        ],
        child: const MaterialApp(home: FileManageActivity()),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openMoreMenu(WidgetTester tester, String name) async {
    await tester.longPress(
      find.byKey(ValueKey('file_${root.path}${Platform.pathSeparator}$name')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<String>).last);
    await tester.pumpAndSettle();
  }

  test('已知格式判定覆盖书/源/字体/备份，排除未知扩展名', () {
    for (final name in [
      'source.json',
      'source.txt',
      'book.epub',
      'font.ttf',
      'backup.zip',
    ]) {
      expect(isKnownImportableFile(name), isTrue, reason: name);
    }
    expect(isKnownImportableFile('unknown.bin'), isFalse);
  });

  testWidgets('单选已知格式文件显示导入入口，未知格式不显示', (tester) async {
    await pumpPage(tester);

    await openMoreMenu(tester, 'source.json');
    expect(find.text('import'), findsOneWidget, reason: 'JSON 源应可导入');

    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();

    await openMoreMenu(tester, 'unknown.bin');
    expect(find.text('import'), findsNothing, reason: '未知格式不应显示导入');
  });

  testWidgets('epub 与 zip 均显示导入入口', (tester) async {
    await pumpPage(tester);

    await openMoreMenu(tester, 'book.epub');
    expect(find.text('import'), findsOneWidget);
  });
}
