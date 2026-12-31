import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_group.dart';
import 'package:legava/services/book_list_import_coordinator.dart';

void main() {
  test('解析书单 JSON 并按 name+author 去重', () {
    final items = parseBookListJson(
      '[{"name":"甲","author":"A"},{"name":"甲","author":"A"},{"name":"乙","author":"B","intro":"简介"}]',
    );
    expect(items.length, 2);
    expect(items[1].intro, '简介');
  });

  test('导出书单跳过导入中/失败占位书并去重', () {
    final importing = Book(
      bookUrl: 'legava-importing://a',
      name: '甲',
      author: 'A',
    )..type = BookType.importing;
    final failed = Book(bookUrl: 'legava-importing://b', name: '乙', author: 'B')
      ..type = BookType.importFailed;
    final real = Book(bookUrl: 'https://x/1', name: '丙', author: 'C');
    final json = writeBookListJson([importing, failed, real, real]);
    final items = parseBookListJson(json);
    expect(items.length, 1);
    expect(items.single.name, '丙');
  });

  test('协调器并发导入、占位书与失败项统计', () async {
    final placeholders = <String, bool>{};
    final removed = <String>[];
    final callbacks = BookListImportCallbacks(
      createPlaceholder: (item, failed) async {
        placeholders[item.key] = failed;
        return 'legava-importing://${item.key}';
      },
      resolveAndSave: (item) async {
        if (item.name == '失败书') return null;
        return Book(
          bookUrl: 'https://x/${item.name}',
          name: item.name,
          author: item.author,
        );
      },
      removePlaceholder: (url) async => removed.add(url),
      onFinished: () async {},
    );
    final (id, session) = BookListImportCoordinator.instance.start(
      '[{"name":"成功书","author":"A"},{"name":"失败书","author":"B"}]',
      groupId: 0,
      callbacks: callbacks,
    );
    await BookListImportCoordinator.instance.wait(id);
    expect(session.successCount, 1);
    expect(session.failedKeys.length, 1);
    expect(removed.length, 2);
    expect(placeholders['失败书\u0000B'], isTrue);
  });

  test('系统分组 id 常量与上游一致', () {
    expect(BookGroup.idImporting, -12);
    expect(BookGroup.idImportFailed, -13);
    expect(BookType.importing, 2048);
    expect(BookType.importFailed, 4096);
  });
}
