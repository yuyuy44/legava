// 字体导入即时刷新 + 标点字形一致性回归
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String p) => File(p).readAsStringSync();

  test('目录为空时也加载应用字体目录，导入后立即显示', () {
    final src = read('lib/ui/font/font_select_dialog.dart');
    // 导入成功后必须重新加载
    expect(src.contains('await _loadFonts();'), isTrue);
    // fontFolder 为空不能只清空列表：导入落到 AppPaths.fontDir
    final start = src.indexOf('if (fontFolder == null || fontFolder.isEmpty)');
    final body = src.substring(start, start + 600);
    expect(body.contains('await _loadFontFiles(await AppPaths.fontDir)'), isTrue);
    // 目录不存在不应报「字体文件夹不存在」
    expect(src.contains("throw Exception('字体文件夹不存在"), isFalse);
  });

  test('分享接收窗口按内容给出导入按钮文案，无内容则隐藏', () {
    final src = read('lib/ui/association/shared_files_activity.dart');
    expect(src.contains('_importLabel'), isTrue);
    expect(src.contains("AppI18n.t('import_book_source')"), isTrue);
    expect(src.contains("AppI18n.t('import_rss_source')"), isTrue);
    expect(src.contains("AppI18n.t('import_book')"), isTrue);
    expect(src.contains("AppI18n.t('import_font')"), isTrue);
    expect(src.contains("AppI18n.t('restore_backup')"), isTrue);
    // 按钮按检测结果条件渲染，不再固定「导入并关闭」
    expect(src.contains('if (_importLabel != null)'), isTrue);
    expect(src.contains("AppI18n.t('import_and_close')"), isFalse);
  });

  test('类型检测只有一份规则，接收窗口与导入页共用', () {
    final helper = read('lib/ui/association/association_import_helper.dart');
    expect(helper.contains('static String? detectType('), isTrue);
    final mixin = read('lib/ui/association/base_association_view_model.dart');
    expect(mixin.contains('AssociationImportHelper.detectType(map)'), isTrue);
  });

  test('挤压/悬挂标点路径继承正文字体，避免回退系统字体', () {
    final src = read(
      'lib/view_models/read/page/entities/column/text_column.dart',
    );
    expect(src.contains('fontFamily: baseStyle?.fontFamily'), isTrue);
    expect(src.contains('fontFamilyFallback: baseStyle?.fontFamilyFallback'), isTrue);
    expect(src.contains('wordSpacing: baseStyle?.wordSpacing'), isTrue);
  });
}
