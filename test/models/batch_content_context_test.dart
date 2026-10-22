import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/models/batch_content_context.dart';

/// 批量正文上下文（对应上游 model/BatchContentContext.kt）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  BookChapter chapter(int index, String url, {String title = ''}) =>
      BookChapter(
        url: url,
        title: title.isEmpty ? '第$index章' : title,
        index: index,
        bookUrl: 'https://a.com/book/1',
      );

  group('resolveChapter', () {
    test('传章节对象时按 index 匹配（重复 url 也不认错）', () {
      final a = chapter(1, 'https://a.com/c/1');
      final b = chapter(2, 'https://a.com/c/1'); // 同 url 不同章
      final context = BatchContentContext(
        chapters: [a, b],
        onSave: (_, __) async => true,
      );

      expect(context.resolveChapter(b), same(b));
      expect(context.resolveChapter(a), same(a));
    });

    test('url 唯一命中时可用；多章共用 url 时返回 null（书源必须传对象）', () {
      final only = chapter(3, 'https://a.com/c/3');
      final dup1 = chapter(4, 'https://a.com/c/x');
      final dup2 = chapter(5, 'https://a.com/c/x');

      final context = BatchContentContext(
        chapters: [only, dup1, dup2],
        onSave: (_, __) async => true,
      );

      expect(context.resolveChapter('https://a.com/c/3'), same(only));
      expect(context.resolveChapter('https://a.com/c/x'), isNull);
    });

    test('数字/其他类型一律不接受（避免下标与 index 混淆）', () {
      final c = chapter(0, 'https://a.com/c/0');
      final context = BatchContentContext(
        chapters: [c],
        onSave: (_, __) async => true,
      );
      expect(context.resolveChapter(0), isNull);
      expect(context.resolveChapter(null), isNull);
    });
  });

  group('saveContent', () {
    test('回存成功并记录，missingChapters 排除已存', () async {
      final a = chapter(1, 'https://a.com/c/1');
      final b = chapter(2, 'https://a.com/c/2');
      final saved = <int, String>{};

      final context = BatchContentContext(
        chapters: [a, b],
        onSave: (chapter, content) async {
          saved[chapter.index] = content;
          return true;
        },
      );

      expect(await context.saveContent(a, '正文1'), isTrue);
      expect(saved[1], '正文1');
      expect(context.savedCount(), 1);
      expect(context.isSaved(a), isTrue);
      expect(context.missingChapters().map((e) => e.index), [2]);
    });

    test('重复 url 且未传对象时抛错（提示传章节对象）', () async {
      final dup1 = chapter(4, 'https://a.com/c/x');
      final dup2 = chapter(5, 'https://a.com/c/x');
      final context = BatchContentContext(
        chapters: [dup1, dup2],
        onSave: (_, __) async => true,
      );

      expect(
        () => context.saveContent('https://a.com/c/x', '正文'),
        throwsA(isA<Exception>()),
      );
    });

    test('空白正文不回存；close 后一律返回 false', () async {
      final a = chapter(1, 'https://a.com/c/1');
      var calls = 0;
      final context = BatchContentContext(
        chapters: [a],
        onSave: (_, __) async {
          calls++;
          return true;
        },
      );

      expect(await context.saveContent(a, '   '), isFalse);
      expect(calls, 0);

      context.close();
      expect(await context.saveContent(a, '正文'), isFalse);
      expect(calls, 0);
    });
  });
}
