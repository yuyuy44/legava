import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/provider/width_layout.dart';

/// 按自定义字宽断行（WidthLayout）的测试
///
/// 重点：中文逐字断、英文单词不被劈开、悬挂时首行多排。
void main() {
  List<String> chars(String s) => s.split('');

  group('纯中文逐字断行', () {
    test('每行按行宽容纳的字数断开', () {
      final words = chars('你好世界你好');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 30.0);

      // 行宽 30、每字 10 → 每行 3 字
      expect(r.length, 2);
      expect(r[0].lineStart, 0);
      expect(r[1].lineStart, 3);
      expect(r[0].lineWidth, 30.0);
    });

    test('空文本返回空结果', () {
      expect(WidthLayout.layout(<String>[], <double>[], 30.0), isEmpty);
    });
  });

  group('英文单词边界保护', () {
    test('不在单词中间断开', () {
      final words = chars('hello world');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 60.0);

      // "hello " 正好 60；若不做单词保护会断成 "hello w" + "orld"
      expect(r.length, 2);
      expect(r[0].lineStart, 0);
      expect(r[1].lineStart, 6); // 'w' 的下标，world 保持完整
    });

    test('空格留在行尾，下一行从单词开头起排', () {
      final words = chars('ab cd');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 25.0);

      // a(10) b(20) 空(30>25) → 空格处可断，第一行 "ab"
      expect(r[0].lineStart, 0);
      expect(r[1].lineStart, 3); // 'c' 的下标（跳过空格）
    });

    test('超长单词无处可断时强制断', () {
      final words = chars('abcde');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 25.0);

      // 整段没有安全断点（全是拉丁字母），不能被卡住，必须产出多行
      expect(r.length, greaterThan(1));
      expect(r.first.lineStart, 0);
    });
  });

  group('中英混排', () {
    test('中文逐字断且不劈开英文单词', () {
      final words = chars('你好hello世界');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 50.0);

      // 每行 5 字宽 50；断点落在 CJK 处可断，落在 hello 内部则回退
      for (final line in r) {
        expect(line.lineStart, lessThan(words.length));
      }
      expect(r.first.lineStart, 0);
      expect(r.length, greaterThanOrEqualTo(2));
    });
  });

  group('段首标点悬挂', () {
    test('首行可多排一个悬挂宽度', () {
      final words = chars('你好世界你好');
      final widths = List<double>.filled(words.length, 10.0);
      // 行宽 30，首行多 10 → 首行 4 字
      final r = WidthLayout.layout(words, widths, 30.0, hangingWidth: 10.0);

      expect(r[0].lineStart, 0);
      expect(r[0].lineWidth, 40.0);
      expect(r[1].lineStart, 4);
    });

    test('不悬挂时与常规断行一致', () {
      final words = chars('你好世界你好');
      final widths = List<double>.filled(words.length, 10.0);
      final plain = WidthLayout.layout(words, widths, 30.0);
      final noHang = WidthLayout.layout(words, widths, 30.0, hangingWidth: 0.0);

      expect(noHang.length, plain.length);
      expect(noHang[1].lineStart, plain[1].lineStart);
    });
  });

  group('中文避头尾', () {
    test('后置标点不会被排到行首', () {
      // 行宽 20、每字 10 → 每行 2 字。不做避头尾时，"你好，世界" 会断成
      // 你好 / ，世 / 界，逗号落在行首。
      final words = chars('你好，世界');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 20.0);

      for (final line in r) {
        final first = words[line.lineStart];
        expect(
          first,
          isNot(anyOf('，', '。', '、', '：', '？', '！')),
          reason: '行首不能是后置标点，实际为「$first」',
        );
      }
    });

    test('前置标点不会被留在行尾', () {
      // "你好“世界" → 不做避头尾时可能断成 你好 / “世 / 界，左引号在行尾
      final words = chars('你好“世界');
      final widths = List<double>.filled(words.length, 10.0);
      final r = WidthLayout.layout(words, widths, 20.0);

      for (var i = 0; i < r.length; i++) {
        final end = i + 1 < r.length ? r[i + 1].lineStart : words.length;
        if (end <= r[i].lineStart) continue;
        final last = words[end - 1];
        expect(
          last,
          isNot(anyOf('“', '‘', '（', '《', '「')),
          reason: '行尾不能是前置标点，实际为「$last」',
        );
      }
    });
  });
}
