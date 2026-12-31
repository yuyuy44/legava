import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/text_select_menu_config.dart';
import 'package:legava/ui/book/read/text_action_menu.dart';
import 'package:legava/ui/dict/color_dict_protocol.dart';

void main() {
  test('ColorDict / GoldenDict URL scheme 查询编码正确', () {
    final c = ColorDictProtocol.uriFor(ExternalDictApp.colorDict, '你好 world');
    expect(c!.scheme, 'colordict');
    expect(c.host, 'search');
    expect(c.queryParameters['q'], '你好 world');

    final g = ColorDictProtocol.uriFor(ExternalDictApp.goldenDict, 'test');
    expect(g!.scheme, 'goldendict');
    expect(g.queryParameters['word'], 'test');

    expect(ColorDictProtocol.uriFor(ExternalDictApp.auto, 'x'), isNull);
    expect(ColorDictProtocol.uriFor(ExternalDictApp.colorDict, '  '), isNull);
  });

  test('默认应用设置解析与回写', () {
    expect(ColorDictProtocol.appFromSetting(''), ExternalDictApp.auto);
    expect(
      ColorDictProtocol.appFromSetting('colordict'),
      ExternalDictApp.colorDict,
    );
    expect(
      ColorDictProtocol.appFromSetting('goldendict'),
      ExternalDictApp.goldenDict,
    );
    expect(
      ColorDictProtocol.settingFor(ExternalDictApp.colorDict),
      'colordict',
    );
  });

  test('应用辞典进入默认更多菜单并映射为 TextAction', () {
    final cfg = TextSelectMenuConfig.defaultConfig();
    expect(cfg.more.contains(TextSelectMenuConfig.keyExternalDict), isTrue);
    expect(
      cfg.more.indexOf(TextSelectMenuConfig.keyExternalDict),
      cfg.more.indexOf(TextSelectMenuConfig.keyDict) + 1,
    );
    expect(
      keyToAction[TextSelectMenuConfig.keyExternalDict],
      TextAction.externalDict,
    );
    expect(
      allMenuItems.any((e) => e.action == TextAction.externalDict),
      isTrue,
    );
  });
}
