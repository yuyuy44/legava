import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/config/settings_anchor_list.dart';

/// 设置搜索结果定位回归：对应上游 scrollToPreference。
///
/// 之前点击结果只 pushReplacement 到整页顶部，用户还得自己找；
/// 现在由 SettingsAnchorList 按标题匹配并滚动 + 短暂高亮。
void main() {
  String read(String path) => File(path).readAsStringSync();

  setUp(SettingsScrollTarget.clearForTest);

  group('定位请求', () {
    test('按分类一次性消费，取完即清空', () {
      SettingsScrollTarget.request(
        configTag: 'backupConfig',
        title: '备份内容',
      );
      expect(SettingsScrollTarget.consume('themeConfig'), isNull,
          reason: '分类不符不能误消费');
      expect(SettingsScrollTarget.consume('backupConfig'), '备份内容');
      expect(SettingsScrollTarget.consume('backupConfig'), isNull);
    });
  });

  group('标题匹配', () {
    test('能穿透常见容器拿到 ListTile / SwitchListTile 的标题', () {
      expect(
        collectSettingsItemTexts(
          const ListTile(title: Text('记录日志'), subtitle: Text('写入文件')),
        ),
        containsAll(<String>['记录日志', '写入文件']),
      );
      expect(
        collectSettingsItemTexts(
          Padding(
            padding: const EdgeInsets.all(8),
            child: SwitchListTile(
              title: const Text('恢复缺失的本地书'),
              value: false,
              onChanged: (_) {},
            ),
          ),
        ),
        contains('恢复缺失的本地书'),
      );
      expect(
        collectSettingsItemTexts(
          const Column(children: [Text('封面预览'), Text('说明')]),
        ),
        contains('封面预览'),
      );
    });

    test('精确匹配优先，找不到时退化为包含匹配，都没有返回 -1', () {
      final children = <Widget>[
        const ListTile(title: Text('主题设置')),
        const ListTile(title: Text('备份内容')),
        const ListTile(title: Text('备份内容（高级）')),
      ];
      expect(findSettingsAnchorIndex(children, '备份内容'), 1);
      expect(findSettingsAnchorIndex(children, '没有的项'), -1);
      expect(findSettingsAnchorIndex(children, ''), -1);
      expect(
        findSettingsAnchorIndex(
          const [ListTile(title: Text('前缀-启动页显示时间-后缀'))],
          '启动页显示时间',
        ),
        0,
      );
    });
  });

  testWidgets('进入设置页后滚动到目标项并高亮', (tester) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final children = List<Widget>.generate(
      30,
      (i) => ListTile(title: Text('设置项 $i')),
    );
    SettingsScrollTarget.request(
      configTag: 'unitTestTag',
      title: '设置项 25',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsAnchorList(
            configTag: 'unitTestTag',
            controller: controller,
            children: children,
          ),
        ),
      ),
    );
    await tester.pump(); // 首帧，postFrame 回调里开始定位
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump(const Duration(milliseconds: 250));

    expect(controller.offset, greaterThan(0), reason: '应该滚动到靠后的目标项');
    final containers =
        tester.widgetList<AnimatedContainer>(find.byType(AnimatedContainer));
    expect(
      containers.any((c) {
        final d = c.decoration;
        return d is BoxDecoration &&
            d.color != null &&
            d.color != Colors.transparent;
      }),
      isTrue,
      reason: '目标项应短暂高亮',
    );

    // 2 秒后高亮自动消失
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    final after = tester.widgetList<AnimatedContainer>(
      find.byType(AnimatedContainer),
    );
    expect(
      after.every((c) {
        final d = c.decoration;
        return d is! BoxDecoration ||
            d.color == null ||
            d.color == Colors.transparent;
      }),
      isTrue,
    );
  });

  group('源码护栏', () {
    test('6 个设置页都接入了定位列表', () {
      for (final name in [
        'other_config_fragment',
        'theme_config_fragment',
        'backup_config_fragment',
        'cover_config_fragment',
        'welcome_config_fragment',
        'cover_font_config_fragment',
      ]) {
        final src = read('lib/ui/config/$name.dart');
        expect(src.contains('SettingsAnchorList('), isTrue, reason: name);
        expect(src.contains('configTag: ConfigTag.'), isTrue, reason: name);
      }
    });

    test('搜索页点击时登记定位目标', () {
      final src = read('lib/ui/config/settings_search_page.dart');
      expect(src.contains('SettingsScrollTarget.request('), isTrue);
    });

    test('封面字体子页条目已登记且指向子页分类', () {
      final index = read('lib/ui/config/settings_search_index.dart');
      expect(index.contains('ConfigTag.coverFontConfig'), isTrue);
      expect(index.contains("titleKey: 'cover_custom_font_size'"), isTrue);
    });
  });
}
