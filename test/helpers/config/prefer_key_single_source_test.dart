import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppConfig 的静态 preference key 不再使用裸字符串', () {
    final src = File('lib/helpers/config/app_config.dart').readAsStringSync();
    final literal = RegExp(r"prefs\.(?:get|set)[A-Za-z]*\(\s*'[^'$]+'\)");
    expect(literal.allMatches(src), isEmpty);
    expect(src.contains('PreferKey.tocFoldedVolumesPrefix'), isTrue);
  });

  test('新增配置 key 在 PreferKey 中有值', () {
    const keys = {
      'manualReplaceRule',
      'updateToVariant',
      'readAloudWakeLock',
      'bookMetadataSync',
      'editFontScale',
      'editAutoWrap',
      'editAutoComplete',
      'editTheme',
      'contentEditPlainText',
      'editThemeDark',
      'coverKeepPunctuation',
      'showExploreCategories',
      'mangaLongClickSaveImage',
      'clickImgWay',
      'longPressSelectParagraph',
      'readRecordSimpleLayout',
      'readRecordFixedCard',
      'readRecordUseDays',
      'changeSourcePinCurrentSource',
      'exportBookPath',
      'defaultBookTreeUri',
      'importBookPath',
      'showReadTitleChapterNameOnly',
      'recordHttpLog',
      'jsErrorDetail',
      'showDiscoveryFastScroller',
      'browserSearchHistory',
      'downloadPath',
      'tocFoldedVolumes_',
    };
    final src = File('lib/constants/prefer_key.dart').readAsStringSync();
    for (final key in keys) {
      expect(src.contains("'$key'"), isTrue, reason: key);
    }
  });
}
