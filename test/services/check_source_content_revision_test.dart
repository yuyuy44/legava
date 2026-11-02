import 'package:flutter_test/flutter_test.dart';
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/services/check_source_service.dart';

/// 校验结果的内容指纹（对应上游 `BookSource.checkContent()`）
///
/// 语义：只有**影响抓取结果**的字段变了，上次校验结果才失效。
/// 改名、排序、启用开关、更新时间、响应耗时、权重都不算。
void main() {
  BookSource base() => BookSource(
    bookSourceUrl: 'https://example.com',
    bookSourceName: '示例源',
    bookSourceGroup: '分组A',
    searchUrl: 'https://example.com/search?q=\${key}',
  );

  group('checkContent 指纹', () {
    // 注意：上游 checkContent() 只归零 customOrder / enabled / enabledExplore /
    // lastUpdateTime / respondTime / weight 这 6 个字段，**名称和分组仍在
    // JSON 里**，所以改名同样会让指纹变化（上游如此，不额外"优化"）。
    test('改名称：指纹变化（上游只归零 6 个非规则字段）', () {
      final a = base();
      final b = base()..bookSourceName = '另一个名字';
      expect(CheckSourceService.isSameCheckContent(a, b), isFalse);
    });

    test('改分组：指纹变化', () {
      final a = base();
      final b = base()..bookSourceGroup = '分组B';
      expect(CheckSourceService.isSameCheckContent(a, b), isFalse);
    });

    test('启用开关不算内容变化', () {
      final a = base();
      final b = base()..enabled = false;
      expect(CheckSourceService.isSameCheckContent(a, b), isTrue);
    });

    test('排序 / 响应耗时 / 权重不算内容变化', () {
      final a = base();
      final b = base()
        ..customOrder = 99
        ..respondTime = 1234
        ..weight = 7;
      expect(CheckSourceService.isSameCheckContent(a, b), isTrue);
    });

    test('改搜索规则：内容变化（校验结果失效）', () {
      final a = base();
      final b = base()
        ..searchUrl = 'https://example.com/s?wd=\${key}';
      expect(CheckSourceService.isSameCheckContent(a, b), isFalse);
    });

    test('改 jsLib：内容变化', () {
      final a = base();
      final b = base()..jsLib = 'function f(){}';
      expect(CheckSourceService.isSameCheckContent(a, b), isFalse);
    });

    test('改请求头：内容变化', () {
      final a = base();
      final b = base()..header = '{"UA":"x"}';
      expect(CheckSourceService.isSameCheckContent(a, b), isFalse);
    });
  });
}
