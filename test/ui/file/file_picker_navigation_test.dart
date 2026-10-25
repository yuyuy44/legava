import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/file/file_picker_view_model.dart';
import 'package:path/path.dart' as path;

/// 文件选择器：目录导航（对应原项目 FilePickerViewModel / FilePickerDialog）
///
/// 上游规则：
/// - `lastDir = subDocs.lastOrNull() ?: rootDoc`
/// - 进入目录：`subDocs.add(item); upFiles(item)`
/// - 点 ".."：`subDocs.removeLastOrNull(); upFiles(subDocs.lastOrNull() ?: rootDoc)`
/// - 路径栏点击：`subDocs = subDocs.subList(0, position)` —— 点击的那一层
///   成为新的最后一层（本端此前多砍了一层，会加载它的父目录）
/// - 非根目录时列表首项是当前目录本身（渲染为 ".."）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late Directory subDir;
  late Directory inner;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('file_picker_test_');
    subDir = await Directory(path.join(root.path, 'sub')).create();
    inner = await Directory(path.join(subDir.path, 'inner')).create();
    await File(path.join(subDir.path, 'a.txt')).writeAsString('a');
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  /// 建立容器并保持监听（该 provider 是 autoDispose，仅 read 会被立即释放）
  ProviderContainer newContainer() {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(filePickerViewModelProvider(root.path), (_, _) {});
    return container;
  }

  FilePickerViewModel newNotifier(ProviderContainer container) {
    return container.read(filePickerViewModelProvider(root.path).notifier);
  }

  /// 等待异步列目录完成（enterDirectory / jumpToPosition 等方法内部是
  /// unawaited 的，测试里必须显式等一拍再断言）
  Future<void> settle(ProviderContainer container) async {
    for (var i = 0; i < 200; i++) {
      if (!container.read(filePickerViewModelProvider(root.path)).isLoading) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test('进入子目录：subDocs 增长，列表首项是 ".."', () async {
    final container = newContainer();

    final notifier = newNotifier(container);
    await notifier.initData();
    expect(
      container.read(filePickerViewModelProvider(root.path)).rootDoc?.path,
      root.path,
    );

    notifier.enterDirectory(subDir);
    await settle(container);
    final state = container.read(filePickerViewModelProvider(root.path));
    expect(state.subDocs.map((d) => d.path), [subDir.path]);
    expect(notifier.lastDir?.path, subDir.path);
    // 首项是当前目录（界面显示 ".."），其后文件夹在前
    expect(state.files.first.path, subDir.path);
    expect(
      state.files.skip(1).map((f) => path.basename(f.path)).toList(),
      ['inner', 'a.txt'],
    );
  });

  test('路径栏点击：加载被点击的那一层（不是它的父目录）', () async {
    final container = newContainer();

    final notifier = newNotifier(container);
    await notifier.initData();
    notifier.enterDirectory(subDir);
    await settle(container);
    notifier.enterDirectory(inner);
    await settle(container);
    expect(notifier.subDocs.length, 2);

    // 点击第 0 层（sub）→ 保留 [sub]，并加载 sub（修复前会加载它的父目录）
    notifier.jumpToPosition(0);
    await settle(container);
    expect(notifier.subDocs.map((d) => d.path), [subDir.path]);
    expect(notifier.lastDir?.path, subDir.path);
    expect(
      container.read(filePickerViewModelProvider(root.path)).files.first.path,
      subDir.path,
    );
  });

  test('返回上级 / 回到根目录', () async {
    final container = newContainer();

    final notifier = newNotifier(container);
    await notifier.initData();
    notifier.enterDirectory(subDir);
    await settle(container);
    notifier.enterDirectory(inner);
    await settle(container);

    // 点 ".." → 回到 sub
    notifier.gotoLastDir();
    await settle(container);
    expect(notifier.subDocs.map((d) => d.path), [subDir.path]);
    expect(notifier.lastDir?.path, subDir.path);

    // 路径栏 root → 回到根（且列表不为空：根目录也要列出内容）
    notifier.goToRoot();
    await settle(container);
    expect(notifier.subDocs, isEmpty);
    expect(notifier.lastDir?.path, root.path);
    expect(
      container.read(filePickerViewModelProvider(root.path)).files,
      isNotEmpty,
    );
  });
}
