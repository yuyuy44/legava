import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 章节编号样式：titleNumberSize/Color/Spacing 从「只序列化」接通到排版、
/// 绘制与设置 UI（对应上游 ChapterProvider.titleNumberPaint / TextLine.isTitleNumber
/// / TipConfigDialog 的 dsb 与颜色行）。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('ChapterProvider 建立编号专用画笔/度量/测量器并读取间距配置', () {
    final source = read(
      'lib/view_models/read/page/provider/chapter_provider.dart',
    );
    expect(source.contains('static TextPainter? titleNumberPaint;'), isTrue);
    expect(
      source.contains('static double titleNumberPaintTextHeight = 0.0;'),
      isTrue,
    );
    expect(
      source.contains('static FontMetrics? titleNumberPaintFontMetrics;'),
      isTrue,
    );
    expect(
      source.contains('static TextMeasure? titleNumberTextMeasure;'),
      isTrue,
    );
    // 字号是「正文字号 + 偏移」，对应上游 textSize + titleNumberSize
    expect(source.contains('titleNumberFontSize'), isTrue);
    final calc = source.substring(
      source.indexOf('final titleNumberFontSize'),
      source.indexOf('final titleNumberFontSize') + 400,
    );
    expect(calc.contains('textSize +'), isTrue);
    expect(calc.contains('titleNumberSize'), isTrue);
    // 间距取自共享排版感知的 config（shareLayout 关闭时为当前样式配置），
    // 与上游 ReadBookConfig.titleNumberSpacing 同源
    expect(
      source.contains('titleNumberSpacing = config.titleNumberSpacing;'),
      isTrue,
    );
  });

  test('分行时编号段走独立样式，且编号行后追加间距', () {
    final source = read(
      'lib/view_models/read/page/provider/chapter_provider.dart',
    );
    final start = source.indexOf('final titles = splitTitle == null');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 2400);
    expect(body.contains('isTitleNumber: true'), isTrue);
    expect(body.contains('isTitleNumber: false'), isTrue);
    expect(body.contains('titleNumberPaintTextHeight'), isTrue);
    expect(body.contains('titleNumberPaintFontMetrics'), isTrue);
    expect(body.contains('titleNumberTextMeasure'), isTrue);
    expect(body.contains('durY += titleNumberSpacing'), isTrue);
    // 编号行用正文行距，不能用标题行距系数（上游 Line 1149）
    final spacing = source.substring(
      source.indexOf('final effectiveLineSpacing'),
      source.indexOf('final effectiveLineSpacing') + 300,
    );
    expect(spacing.contains('isTitle && !isTitleNumber'), isTrue);
    // 非中文断行路径也不能把编号行当成普通标题行去 layout
    final layoutPainter = source.indexOf('_layoutWithTextPainter(');
    expect(
      RegExp(
        r'isTitleNumber\s*\?\s*titleNumberPaint!',
      ).hasMatch(source.substring(layoutPainter, layoutPainter + 400)),
      isTrue,
    );
  });

  test('TextLine 编号色为 0 时跟随正文色，且 copy 保留标记', () {
    final source = read('lib/view_models/read/page/entities/text_line.dart');
    expect(source.contains('bool isTitleNumber;'), isTrue);
    final color = source.indexOf('int resolvedTextColor(ReadBookConfig cfg)');
    expect(color, greaterThan(0));
    final body = source.substring(color, color + 700);
    expect(body.contains('cfg.titleNumberColor != 0 ? cfg.titleNumberColor : cfg.textColor'), isTrue);
    // 编号色优先于标题色，顺序不能反
    expect(
      body.indexOf('titleNumberColor'),
      lessThan(body.indexOf('cfg.titleColor')),
    );
    final paint = source.indexOf('TextPainter? get effectivePaint');
    expect(
      source
          .substring(paint, paint + 400)
          .contains('ChapterProvider.titleNumberPaint'),
      isTrue,
    );
    final metrics = source.indexOf('FontMetrics? get effectiveFontMetrics');
    expect(
      source
          .substring(metrics, metrics + 400)
          .contains('ChapterProvider.titleNumberPaintFontMetrics'),
      isTrue,
    );
    final copy = source.indexOf('TextLine copy()');
    expect(
      source
          .substring(copy, (copy + 900).clamp(0, source.length))
          .contains('isTitleNumber: isTitleNumber'),
      isTrue,
    );
  });

  test('逐列绘制也使用编号画笔与颜色', () {
    final source = read(
      'lib/view_models/read/page/entities/column/text_column.dart',
    );
    expect(source.contains('textLine.effectivePaint'), isTrue);
    expect(source.contains('textLine.effectiveFontMetrics'), isTrue);
    expect(
      source.contains('textLine.resolvedTextColor(config)'),
      isTrue,
    );
  });

  test('设置 UI 仅在分行开启时显示三项，且保存后触发重排重载', () {
    final source = read('lib/ui/book/read/config/tip_config_dialog.dart');
    expect(
      source.contains('if (ReadBookConfig.durConfig.splitChapterTitle) ...['),
      isTrue,
    );
    for (final key in [
      'title_number_font_size',
      'title_number_spacing',
      'title_number_color',
    ]) {
      // label 可能因格式化换行，用正则匹配 key 存在即可
      expect(
        source.contains("'$key'"),
        isTrue,
        reason: key,
      );
    }
    // 编号字号/间距范围（不依赖缩进，滑块封装改动时仍稳定）
    expect(RegExp(r'min:\s*0,\s*max:\s*20,').hasMatch(source), isTrue);
    expect(RegExp(r'min:\s*-50,\s*max:\s*100,').hasMatch(source), isTrue);
    final start = source.indexOf("label: 'title_number_font_size'");
    final body = source.substring(start, start + 2200);
    expect(body.contains('_saveTitleConfig()'), isTrue);
    // _saveTitleConfig 必须发 [8,5]（重建 paint + 重新排版）
    final save = source.indexOf('void _saveTitleConfig()');
    expect(
      source
          .substring(save, save + 300)
          .contains('postEvent(EventBus.upConfig, [8, 5])'),
      isTrue,
    );
  });

  test('8 语言齐备且中文文案与上游一致', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    for (final locale in locales) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in [
        'title_number_font_size',
        'title_number_spacing',
        'title_number_color',
      ]) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
        expect((data[key] as String).isNotEmpty, isTrue, reason: '$locale/$key');
      }
    }
    final zh = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(zh['title_number_font_size'], '编号字号');
    expect(zh['title_number_spacing'], '编号下边距');
    expect(zh['title_number_color'], '编号颜色');
  });

  test('配置字段仍可序列化，老配置迁移不受影响', () {
    final config = read('lib/helpers/config/read_book_config.dart');
    for (final key in [
      'titleNumberSize',
      'titleNumberColor',
      'titleNumberSpacing',
    ]) {
      expect(config.contains("'$key': $key"), isTrue, reason: key);
      expect(config.contains("$key: json['$key']"), isTrue, reason: key);
    }
    // 共享排版时的配置导出也要带上编号样式（对应上游 getExportConfig）
    final export = read(
      'lib/ui/book/read/config/bg_text_config_dialog.dart',
    );
    expect(export.contains('exportConfig.splitChapterTitle'), isTrue);
    expect(export.contains('exportConfig.titleNumberSize'), isTrue);
    expect(export.contains('exportConfig.titleNumberColor'), isTrue);
    expect(export.contains('exportConfig.titleNumberSpacing'), isTrue);
  });
}
