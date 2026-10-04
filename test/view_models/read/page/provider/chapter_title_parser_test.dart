import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/provider/chapter_title_parser.dart';

void main() {
  group('ChapterTitleParser.split', () {
    ({String prefix, String name})? split(
      String title, {
      bool enabled = true,
      bool isVolume = false,
    }) =>
        ChapterTitleParser.split(title, enabled: enabled, isVolume: isVolume);

    test('「第一章 + 空格 + 名称」拆成序号与名称', () {
      final r = split('第一章 陨石降临');
      expect(r?.prefix, '第一章');
      expect(r?.name, '陨石降临');
    });

    test('阿拉伯数字序号', () {
      final r = split('第1章 序章');
      expect(r?.prefix, '第1章');
      expect(r?.name, '序章');
    });

    test('「回」字.', () {
      final r = split('第一百零八回 何事');
      expect(r?.prefix, '第一百零八回');
      expect(r?.name, '何事');
    });

    test('「番外」序号', () {
      final r = split('番外1 外传故事');
      expect(r?.prefix, '番外1');
      expect(r?.name, '外传故事');
    });

    test('带上卷前缀时整段作为第一部分', () {
      final r = split('第二卷第3章 夜话');
      expect(r?.prefix, '第二卷第3章');
      expect(r?.name, '夜话');
    });

    test('全角空格也能分隔', () {
      final r = split('第二章　标题');
      expect(r?.prefix, '第二章');
      expect(r?.name, '标题');
    });

    test('没有序号则不拆分', () {
      expect(split('引言'), isNull);
      expect(split('后记'), isNull);
    });

    test('只有序号没有名称则不拆分', () {
      expect(split('第一章'), isNull);
      expect(split('第一章 '), isNull);
    });

    test('名称前后多余空白被去掉', () {
      final r = split('第三章   标题  ');
      expect(r?.prefix, '第三章');
      expect(r?.name, '标题');
    });

    test('未开启时返回 null', () {
      expect(split('第一章 标题', enabled: false), isNull);
    });

    test('卷标题不拆分', () {
      expect(split('第一章 标题', isVolume: true), isNull);
    });

    test('含换行时不拆分', () {
      expect(split('第一章\n标题'), isNull);
      expect(split('第一章 标\r题'), isNull);
    });
  });
}
