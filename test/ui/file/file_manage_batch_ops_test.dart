import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/file/file_manage_view_model.dart';
import 'package:path/path.dart' as path;

/// 文件管理批量操作的 ViewModel 行为（多选 / 新建文件夹的真实实现）
///
/// 用 rootDoc 固定的测试 ViewModel 顶掉 path_provider，其余方法全部走真实
/// 实现，验证磁盘副作用与列表刷新。
class _RootedViewModel extends FileManageViewModel {
  _RootedViewModel(this.root);

  final Directory root;

  @override
  FileManageState build() => FileManageState(rootDoc: root);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late ProviderContainer container;

  String at(String name) => path.join(root.path, name);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('file_manage_batch_');
    container = ProviderContainer(
      overrides: [
        fileManageViewModelProvider.overrideWith(
          () => _RootedViewModel(root),
        ),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
  });

  FileManageViewModel vm() =>
      container.read(fileManageViewModelProvider.notifier);

  test('delFiles 一次删多项并只刷新一次列表', () async {
    final a = await File(at('a.txt')).writeAsString('a');
    final b = await File(at('b.txt')).writeAsString('b');
    final c = await File(at('c.txt')).writeAsString('c');
    await vm().upFiles(root);

    final error = await vm().delFiles([a, b]);

    expect(error, isNull);
    expect(await a.exists(), isFalse);
    expect(await b.exists(), isFalse);
    expect(await c.exists(), isTrue);
    expect(
      container.read(fileManageViewModelProvider).files.map((f) => f.path),
      [c.path],
    );
  });

  test('delFiles 单项失败不影响其余项，并返回错误文本', () async {
    final a = await File(at('a.txt')).writeAsString('a');
    final missing = File(at('missing.txt'));
    await vm().upFiles(root);

    final error = await vm().delFiles([missing, a]);

    expect(error, isNotNull);
    expect(await a.exists(), isFalse, reason: '后面的项仍要继续删');
  });

  test('createFolder 在当前目录建文件夹并刷新列表', () async {
    await vm().upFiles(root);

    final error = await vm().createFolder('  新目录  ');

    expect(error, isNull);
    expect(await Directory(at('新目录')).exists(), isTrue);
    expect(
      container
          .read(fileManageViewModelProvider)
          .files
          .map((f) => path.basename(f.path)),
      contains('新目录'),
    );
  });

  test('createFolder 拒绝空名、非法名、重名，不覆盖已有文件', () async {
    final taken = await File(at('taken')).writeAsString('keep');
    await vm().upFiles(root);

    expect(await vm().createFolder('  '), isNotNull);
    expect(await vm().createFolder('.'), isNotNull);
    expect(await vm().createFolder('..'), isNotNull);
    expect(await vm().createFolder('../escape'), isNotNull);
    expect(await vm().createFolder('a\\b'), isNotNull);
    expect(await vm().createFolder('新目录'), isNull);
    expect(await vm().createFolder('新目录'), isNotNull, reason: '目录重名');
    expect(await vm().createFolder('taken'), isNotNull, reason: '文件重名');

    expect(await taken.readAsString(), 'keep');
    expect(await Directory(at('escape')).exists(), isFalse);
  });

  test('createFolder 跟随 lastDir 在子目录里创建', () async {
    final sub = await Directory(at('sub')).create();
    await vm().upFiles(root);
    vm().addSubDoc(sub);
    await vm().upFiles(sub, withUpEntry: true);

    final error = await vm().createFolder('inner');

    expect(error, isNull);
    expect(await Directory(path.join(sub.path, 'inner')).exists(), isTrue);
    expect(await Directory(at('inner')).exists(), isFalse);
  });
}
