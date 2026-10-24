import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/file/file_manage_view_model.dart';
import 'package:path/path.dart' as path;

/// 文件管理：目录列表规则（对应原项目 FileManageViewModel.upFiles）
///
/// 上游要点：
/// - 根目录：直接列目录内容，按 `compareBy({it.isFile}, {it.name})`（文件夹在前）
/// - 非根目录：`list = arrayListOf(parentFile)` + 子项 —— 首项是当前目录本身，
///   界面据此渲染成 ".." 返回上级（本端通过 `withUpEntry: true` 实现）
///
/// 顺带锁死返回根目录时不会拿到空列表（上游 lastDir = subDocs.lastOrNull() ?: rootDoc）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory tempRoot;
  late Directory subDir;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('file_manage_test_');
    subDir = Directory(path.join(tempRoot.path, 'sub'));
    await subDir.create();
    await File(path.join(subDir.path, 'b.txt')).writeAsString('b');
    await Directory(path.join(subDir.path, 'inner')).create();

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, (call) async {
      // 上游：getExternalFilesDir(null)?.parentFile
      // 这里让 external 目录 = tempRoot/sub，其 parent 即 tempRoot（rootDoc）
      if (call.method == 'getExternalStorageDirectory') {
        return subDir.path;
      }
      return null;
    });
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(pathProviderChannel, null);
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  /// 等待 rootDoc 初始化（initRootDoc 在 microtask 里执行）
  Future<void> waitRootDoc(ProviderContainer container) async {
    for (var i = 0; i < 100; i++) {
      if (container.read(fileManageViewModelProvider).rootDoc != null) return;
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  test('根目录：不插入返回上级项，文件夹排在文件前', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(fileManageViewModelProvider.notifier);
    await waitRootDoc(container);

    await notifier.upFiles(tempRoot);
    final files = container.read(fileManageViewModelProvider).files;

    expect(files.map((f) => path.basename(f.path)), ['sub']);
    expect(files.first is Directory, isTrue);
  });

  test('子目录：首项是当前目录本身（渲染为 ".."）', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notifier = container.read(fileManageViewModelProvider.notifier);
    await waitRootDoc(container);

    await notifier.upFiles(subDir, withUpEntry: true);
    final files = container.read(fileManageViewModelProvider).files;

    // 首项 = 当前目录（界面显示为 ".."）
    expect(files.first.path, subDir.path);
    // 其后再按「文件夹在前、名称排序」
    final names = files.skip(1).map((f) => path.basename(f.path)).toList();
    expect(names, ['inner', 'b.txt']);
  });

  group('目录导航历史（对应原项目 FileManageViewModel.subDocs）', () {
    test('进入子目录 → 返回上级 → 回到根的 subDocs 变化', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(fileManageViewModelProvider.notifier);
      await waitRootDoc(container);

      // 进入子目录（对应 FileAdapter: subDocs.add(item)）
      notifier.addSubDoc(subDir);
      expect(container.read(fileManageViewModelProvider).subDocs, [subDir]);
      expect(notifier.lastDir, subDir);

      // 返回上级（对应 gotoLastDir: subDocs.removeLastOrNull()）
      notifier.removeLastSubDoc();
      expect(container.read(fileManageViewModelProvider).subDocs, isEmpty);

      // 路径栏 root 项（对应 subDocs.clear()）
      notifier.addSubDoc(subDir);
      notifier.clearSubDocs();
      expect(container.read(fileManageViewModelProvider).subDocs, isEmpty);
    });

    test('路径栏点击：截断到该层（对应 subDocs.subList(0, position)）', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(fileManageViewModelProvider.notifier);
      await waitRootDoc(container);

      final inner = Directory(path.join(subDir.path, 'inner'));
      notifier.addSubDoc(subDir);
      notifier.addSubDoc(inner);
      expect(container.read(fileManageViewModelProvider).subDocs.length, 2);

      // 点击第 1 层（index=1）→ 保留 [subDir]
      notifier.setSubDocs(
        container.read(fileManageViewModelProvider).subDocs.take(1).toList(),
      );
      final subDocs = container.read(fileManageViewModelProvider).subDocs;
      expect(subDocs, [subDir]);
      expect(notifier.lastDir, subDir);
    });

    test('upLastDir 加载当前目录，并带 ".." 首项', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(fileManageViewModelProvider.notifier);
      await waitRootDoc(container);

      notifier.addSubDoc(subDir);
      await notifier.upLastDir();

      final files = container.read(fileManageViewModelProvider).files;
      expect(files.first.path, subDir.path, reason: '首项应为当前目录（".."）');
    });
  });

}
