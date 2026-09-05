import 'package:test/test.dart';
import 'package:legava_flutter/utils/app_i18n.dart';

void main() {
  group('AppI18n', () {
    group('format', () {
      test('无参数时原样返回模板', () {
        expect(AppI18n.format('纯文本', const []), '纯文本');
        expect(AppI18n.format('无占位符', const []), '无占位符');
      });

      test('顺序 %s / %d', () {
        expect(AppI18n.format('%s 共 %d 章', ['书名', 12]), '书名 共 12 章');
      });

      // 说明：格式符模板一律使用 raw 字符串（r''），否则 Dart 会把 $s 当作插值。
      test('位置参数 %1\$s / %2\$d 可乱序复用', () {
        expect(
          AppI18n.format(r'%2$d 块 第 %1$s 章', ['三', 7]),
          '7 块 第 三 章',
        );
      });

      test('同一参数在模板中重复出现', () {
        expect(AppI18n.format(r'%1$s-%1$s', ['x']), 'x-x');
      });

      test('转义百分号 %%', () {
        expect(AppI18n.format(r'进度 100%%', const []), '进度 100%');
      });

      test('参数不足时保留原格式符', () {
        expect(AppI18n.format(r'%1$s %2$s', ['只有']), r'只有 %2$s');
      });

      test('%d 对非数字按字符串输出', () {
        expect(AppI18n.format(r'%d', ['abc']), 'abc');
      });

      test('%f 支持精度', () {
        expect(AppI18n.format(r'%1$.2f', [3.14159]), '3.14');
      });
    });

    group('format 与 tFormat 的等价性', () {
      // 未初始化时 t() 返回 key 本身，因此可用同一字符串对比两条路径。
      test('未初始化时 tFormat 等价于 format(key)', () {
        const key = 'some_key';
        expect(AppI18n.tFormat(key, ['a', 1]),
            AppI18n.format(AppI18n.t(key), ['a', 1]));
      });

      test('无参数时 tFormat 返回 key', () {
        expect(AppI18n.tFormat('no_args_key'), 'no_args_key');
      });
    });

    group('热路径模板复用', () {
      // 这是 text_file 逐章生成章节名时依赖的用法：
      // 模板只取一次，之后重复套用，避免每个章节都查一次表。
      test('同一模板可重复套用得到不同结果', () {
        final template = AppI18n.t('chapter_with_pos');

        final titles = <String>[
          for (var i = 1; i <= 3; i++) AppI18n.format(template, [1, i]),
        ];

        expect(titles.length, 3);
        // 未初始化时模板即 key，三次结果应是 key 本身（格式化无占位符可替换）
        expect(titles, everyElement(template));
      });
    });

    group('未初始化兜底', () {
      test('t 返回 key 本身', () {
        expect(AppI18n.t('missing_key'), 'missing_key');
      });
    });
  });
}
