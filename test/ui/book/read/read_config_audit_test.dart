import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 阅读页设置模块六维度审查：i18n / tipTextSize / reader_menu / 模板 / 强调色
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('21 个阅读设置文案在 8 语言齐备', () {
    const keys = [
      'reader_menu_select_all',
      'reader_menu_select_none',
      'review_icon_color_reset',
      'review_icon_color_title',
      'review_icon_size_hint',
      'review_icon_size_invalid',
      'review_icon_size_title',
      'review_icon_svg_edit',
      'review_icon_svg_hint',
      'review_icon_svg_invalid',
      'review_icon_svg_title',
      'review_icon_template_default_name',
      'review_icon_template_deleted',
      'review_icon_template_name',
      'review_icon_template_name_empty',
      'review_icon_template_no_svg',
      'review_icon_template_renamed',
      'review_icon_template_save',
      'review_icon_template_saved',
      'review_icon_template_unnamed',
      'review_icon_templates_title',
    ];
    for (final locale in ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi']) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });

  test('tipTextSize：Config 字段 + 序列化 + 代理 + 渲染两侧同源', () {
    final config = read('lib/helpers/config/read_book_config.dart');
    expect(config.contains('int tipTextSize;'), isTrue);
    expect(config.contains("json['tipTextSize']"), isTrue);
    expect(config.contains("'tipTextSize': tipTextSize"), isTrue);
    expect(config.contains('int get tipTextSize'), isTrue);

    final tip = read('lib/helpers/config/read_tip_config.dart');
    expect(tip.contains('minTextSize = 5'), isTrue);
    expect(tip.contains('maxTextSize = 50'), isTrue);
    expect(tip.contains('static int get tipTextSize'), isTrue);

    final pageView = read('lib/ui/book/read/page/page_view.dart');
    final delegate = read(
      'lib/ui/book/read/page/delegate/horizontal_page_delegate.dart',
    );
    expect(
      pageView.contains('fontSize: ReadTipConfig.tipTextSize.toDouble()'),
      isTrue,
    );
    expect(
      delegate.contains('fontSize: ReadTipConfig.tipTextSize.toDouble()'),
      isTrue,
    );
  });

  test('reader_menu：三项批量操作 + 阅读页入口', () {
    final dialog = read(
      'lib/ui/book/read/config/reader_menu_config_dialog.dart',
    );
    for (final key in ['select_all', 'select_none', 'reset']) {
      expect(dialog.contains("case '$key':"), isTrue, reason: key);
    }
    expect(dialog.contains('ReaderMenuConfig.defaultConfig()'), isTrue);

    final menu = read('lib/ui/book/read/read_menu.dart');
    expect(menu.contains("value: 'reader_all_features'"), isTrue);
    expect(menu.contains("case 'reader_all_features':"), isTrue);
    expect(menu.contains('showReaderMenuConfigDialog(context)'), isTrue);
  });

  test('段评 SVG 模板管理：UI 入口 + 数据 API', () {
    final dialog = read('lib/ui/book/read/config/bg_text_config_dialog.dart');
    expect(dialog.contains('_showReviewIconTemplates'), isTrue);
    expect(dialog.contains("'apply:'"), isTrue);
    expect(dialog.contains("'delete:'"), isTrue);
    expect(dialog.contains("action == 'save'"), isTrue);

    final config = read('lib/helpers/config/read_book_config.dart');
    expect(config.contains('void putReviewIconSvgTemplate('), isTrue);
    expect(config.contains('void removeReviewIconSvgTemplate('), isTrue);
  });

  test('textAccentColor 三态字段 + 当前色 + 渲染接入', () {
    final config = read('lib/helpers/config/read_book_config.dart');
    for (final field in [
      'textAccentColor',
      'textAccentColorNight',
      'textAccentColorEInk',
    ]) {
      expect(config.contains('String $field;'), isTrue, reason: field);
      expect(config.contains("'$field':"), isTrue, reason: field);
    }
    expect(config.contains('int curTextAccentColor()'), isTrue);
    expect(config.contains('void setCurTextAccentColor('), isTrue);

    final column = read(
      'lib/view_models/read/page/entities/column/text_column.dart',
    );
    expect(column.contains('config.textAccentColor'), isTrue);
    final codeLines = column
        .split('\n')
        .where((line) => !line.trimLeft().startsWith('//'))
        .join('\n');
    expect(codeLines.contains('ThemeConfig.getAccentColor()'), isFalse);
  });
}
