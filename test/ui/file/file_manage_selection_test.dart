import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/file/file_manage_activity.dart';
import 'package:legava/ui/file/file_manage_view_model.dart';

/// 文件管理多选交互（上游只有「长按 → 弹单文件删除菜单」，多选是本端增强）
///
/// 锁住用户反馈的两个点：长按要有选中高亮、要能多选；
/// 顺带覆盖全选/取消、退出选择、批量删除确认、新建文件夹。
///
/// 用同步的测试 ViewModel 顶掉 path_provider 与异步目录 IO，
/// 这样 widget test 不依赖真实平台通道，断言只针对 UI 行为。
class _FakeFileManageViewModel extends FileManageViewModel {
  final Directory root;

  _FakeFileManageViewModel(this.root);

  @override
  FileManageState build() =>
      FileManageState(rootDoc: root, files: _readDir(root));

  List<FileSystemEntity> _readDir(Directory dir) {
    final entities = dir.listSync()
      ..sort((a, b) {
        final aDir = a is Directory;
        final bDir = b is Directory;
        if (aDir && !bDir) return -1;
        if (!aDir && bDir) return 1;
        return a.path.compareTo(b.path);
      });
    return entities;
  }

  @override
  Future<void> upFiles(
    Directory? parentFile, {
    bool withUpEntry = false,
  }) async {
    if (parentFile == null) return;
    final entities = _readDir(parentFile);
    if (withUpEntry) entities.insert(0, parentFile);
    state = state.copyWith(files: entities, isLoading: false);
  }

  @override
  Future<String?> delFiles(List<FileSystemEntity> files) async {
    for (final file in files) {
      if (file.existsSync()) file.deleteSync(recursive: true);
    }
    await upLastDir();
    return null;
  }

  @override
  Future<String?> createFolder(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'invalid';
    final target = Directory(
      '${lastDir!.path}${Platform.pathSeparator}$trimmed',
    );
    if (target.existsSync()) return 'exists';
    target.createSync();
    await upLastDir();
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late List<File> files;

  setUp(() {
    root = Directory.systemTemp.createTempSync('file_manage_sel_');
    files = [
      for (final name in ['a.txt', 'b.txt', 'c.txt'])
        File('${root.path}${Platform.pathSeparator}$name')
          ..writeAsStringSync(name),
    ];
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  Finder item(int index) => find.byKey(ValueKey('file_${files[index].path}'));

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

  testWidgets('长按进入多选：选中项高亮并显示勾选图标', (tester) async {
    await pumpPage(tester);

    expect(tester.widget<ListTile>(item(0)).selected, isFalse);
    await tester.longPress(item(0));
    await tester.pumpAndSettle();

    final tile = tester.widget<ListTile>(item(0));
    expect(tile.selected, isTrue, reason: '长按后必须有选中背景');
    expect(tile.selectedTileColor, isNotNull);
    expect(find.byIcon(Icons.check_circle), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget, reason: '出现退出选择按钮');
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('选择模式下点击可以增删多选，再点一次取消', (tester) async {
    await pumpPage(tester);
    await tester.longPress(item(0));
    await tester.pumpAndSettle();

    await tester.tap(item(1));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsNWidgets(2));

    await tester.tap(item(0));
    await tester.pumpAndSettle();
    expect(tester.widget<ListTile>(item(0)).selected, isFalse);
    expect(tester.widget<ListTile>(item(1)).selected, isTrue);
  });

  testWidgets('全选 / 取消全选 / 关闭按钮退出选择', (tester) async {
    await pumpPage(tester);
    await tester.longPress(item(0));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.select_all));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsNWidgets(3));

    await tester.tap(find.byIcon(Icons.deselect));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_circle), findsNothing);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.select_all), findsNothing);
    expect(find.byIcon(Icons.search), findsOneWidget, reason: '恢复搜索框');
    expect(tester.widget<ListTile>(item(0)).selected, isFalse);
  });

  testWidgets('批量删除需要二次确认，确认后删除选中文件', (tester) async {
    await pumpPage(tester);
    await tester.longPress(item(0));
    await tester.pumpAndSettle();
    await tester.tap(item(1));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    // 取消：文件都还在
    await tester.tap(find.byKey(const ValueKey('delete_confirm_cancel')));
    await tester.pumpAndSettle();
    expect(files[0].existsSync(), isTrue);
    expect(files[1].existsSync(), isTrue);

    // 确认：删除选中的两项，未选的第三项保留
    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('delete_confirm_yes')));
    await tester.pumpAndSettle();

    expect(files[0].existsSync(), isFalse);
    expect(files[1].existsSync(), isFalse);
    expect(files[2].existsSync(), isTrue);
    expect(find.byIcon(Icons.close), findsNothing, reason: '删除后退出选择模式');
  });

  testWidgets('顶部可新建文件夹，并出现在列表中', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.byIcon(Icons.create_new_folder_outlined));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('create_folder_name_field')),
      '新目录',
    );
    await tester.tap(find.byKey(const ValueKey('create_folder_confirm')));
    await tester.pumpAndSettle();

    expect(
      Directory('${root.path}${Platform.pathSeparator}新目录').existsSync(),
      isTrue,
    );
    expect(find.text('新目录'), findsOneWidget);
  });
}
