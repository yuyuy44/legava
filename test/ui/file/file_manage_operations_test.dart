// 文件管理器新增操作：新建文件 / 重命名 / 复制剪切粘贴 / 压缩解压
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/file/file_manage_view_model.dart';
import 'package:path/path.dart' as path;

class _RootedViewModel extends FileManageViewModel {
  _RootedViewModel(this.rootDir);
  final Directory rootDir;

  @override
  FileManageState build() => FileManageState(rootDoc: rootDir);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;
  late ProviderContainer container;

  String at(String name) => path.join(root.path, name);

  setUp(() async {
    root = await Directory.systemTemp.createTemp('file_manage_ops_');
    container = ProviderContainer(
      overrides: [
        fileManageViewModelProvider.overrideWith(() => _RootedViewModel(root)),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() async {
      if (await root.exists()) await root.delete(recursive: true);
    });
  });

  FileManageViewModel vm() =>
      container.read(fileManageViewModelProvider.notifier);

  test('createFile 建空文件并拒绝非法名与重名', () async {
    expect(await vm().createFile('note.txt'), isNull);
    expect(await File(at('note.txt')).exists(), isTrue);
    expect(await vm().createFile('note.txt'), isNotNull);
    expect(await vm().createFile('../bad'), isNotNull);
  });

  test('rename 改文件名并拒绝重名', () async {
    final file = await File(at('a.txt')).writeAsString('a');
    await File(at('b.txt')).writeAsString('b');
    expect(await vm().rename(file, 'c.txt'), isNull);
    expect(await File(at('c.txt')).exists(), isTrue);
    expect(await File(at('a.txt')).exists(), isFalse);
    expect(await vm().rename(File(at('c.txt')), 'b.txt'), isNotNull);
  });

  test('copy 与 cut 粘贴到当前目录，同名自动改名', () async {
    final sub = await Directory(at('sub')).create();
    await File(path.join(sub.path, 'a.txt')).writeAsString('content');
    final src = path.join(sub.path, 'a.txt');

    expect(await vm().pasteItems([src], cut: false), isNull);
    expect(await File(at('a.txt')).exists(), isTrue);
    expect(await File(src).exists(), isTrue, reason: 'copy 不删源');

    // 同名再粘贴一次 → 生成 a (1).txt
    expect(await vm().pasteItems([src], cut: false), isNull);
    expect(await File(at('a (1).txt')).exists(), isTrue);

    expect(await vm().pasteItems([src], cut: true), isNull);
    expect(await File(src).exists(), isFalse, reason: 'cut 删源');
  });

  test('zipItems 压缩单个文件，unzipFile 解压', () async {
    await File(at('a.txt')).writeAsString('hello');
    expect(await vm().zipItems([at('a.txt')], 'bundle'), isNull);
    expect(await File(at('bundle.zip')).exists(), isTrue);

    // 解压到当前目录下的同名子目录
    expect(await vm().unzipFile(File(at('bundle.zip'))), isNull);
    expect(await Directory(at('bundle')).exists(), isTrue);
  });
}
