import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('浏览器地址栏清除与前往按钮仅有内容时显示', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    final start = source.indexOf('Widget _buildSearchBar');
    final body = source.substring(start);
    expect(body.contains('ValueListenableBuilder<TextEditingValue>('), isTrue);
    expect(body.contains('value.text.isEmpty'), isTrue);
    expect(body.contains("tooltip: 'clear'"), isTrue);
    expect(body.contains("tooltip: 'go'"), isTrue);
    expect(body.contains("tooltip: 'history'"), isTrue);
  });

  test('浏览器设置使用下拉框选择引擎、建议来源与搜索框位置', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    expect(source.contains('DropdownButtonFormField<T>'), isTrue);
    expect(
      source.contains("'suggestion_follow_engine'.getString(context)"),
      isTrue,
    );
    expect(
      source.contains("'suggestion_custom_endpoint'.getString(context)"),
      isTrue,
    );
    expect(source.contains("value: 'follow'"), isTrue);
    expect(source.contains("value: 'custom'"), isTrue);
    expect(source.contains("value: 'top'"), isTrue);
    expect(source.contains("value: 'bottom'"), isTrue);
    expect(source.contains('browserSearchSuggestions = true'), isTrue);
    expect(
      source.contains('browserSearchSuggestionUrl = customSuggestionUrl'),
      isTrue,
    );
    expect(source.contains('hintText: defaultSuggestionUrl'), isTrue);
    final settingsStart = source.indexOf('Future<void> _showSettings()');
    final settings = source.substring(
      settingsStart,
      source.indexOf('_suggestions.value = const [];', settingsStart),
    );
    expect(settings.contains('maintainSize: true'), isFalse);
    expect(settings.contains('SwitchListTile('), isFalse);

    for (final locale in [
      'zh',
      'en',
      'zh_TW',
      'zh_HK',
      'ja',
      'pt',
      'es',
      'vi',
    ]) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(data['suggestion_follow_engine'], isA<String>(), reason: locale);
      expect(data['suggestion_custom_endpoint'], isA<String>(), reason: locale);
    }

    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('browserSearchSuggestions'), isTrue);
    expect(config.contains('browserSearchSuggestionUrl'), isTrue);
    expect(config.contains('kSearchSuggestionUrls'), isTrue);
    expect(config.contains("contains('%s')"), isTrue);
    expect(config.contains('browserSearchSuggestionsMigrated'), isTrue);
  });

  test('搜索建议模式切换不回弹', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    expect(source.contains('var suggestionMode ='), isTrue);
    final start = source.indexOf('Future<void> _showSettings()');
    final end = source.indexOf('_suggestions.value = const [];', start);
    final body = source.substring(start, end);
    expect(body.contains("suggestionMode = value;"), isTrue);
    expect(body.contains("suggestionMode = 'follow';"), isTrue);
  });

  test('历史显示开关带文字标签', () {
    final source = read('lib/ui/widget/history_toggle.dart');
    expect(source.contains("AppI18n.t('show_search_history')"), isTrue);
    expect(source.contains('SwitchListTile('), isTrue);
  });

  test('输入时始终显示当前输入项作为即时候选', () {
    final source = read('lib/ui/browser/browser_home_page.dart');
    expect(source.contains('class _SuggestionItem'), isTrue);
    expect(source.contains('isSearchAction'), isFalse);
    expect(source.contains('final local = <_SuggestionItem>['), isTrue);
    expect(
      source.contains('_suggestions.value = local.take(8).toList();'),
      isTrue,
    );
    expect(
      source.contains('browserSearchSuggestionsMigrated'),
      isFalse,
      reason: '迁移标记属于 AppConfig，不应散落在页面',
    );
  });

  test('历史显示开关统一放在历史区域右侧', () {
    for (final path in [
      'lib/ui/browser/browser_home_page.dart',
      'lib/ui/book/search/book_search_activity.dart',
      'lib/ui/widget/dialog/import_url_dialog.dart',
      'lib/ui/book/read/config/speak_engine_dialog.dart',
      'lib/ui/book/read/config/speak_engine_list_dialog.dart',
    ]) {
      final source = read(path);
      expect(source.contains('HistoryToggle('), isTrue, reason: path);
    }

    final browser = read('lib/ui/browser/browser_home_page.dart');
    expect(browser.contains("'show_search_history'.getString"), isFalse);
    expect(browser.contains('search_engine_suggestions'), isTrue);
  });

  test('状态切换弹窗保留占位高度', () {
    final browser = read('lib/ui/browser/browser_home_page.dart');
    expect(browser.contains('height: dialogHeight'), isTrue);
    expect(browser.contains('height: dialogHeight'), isTrue);

    for (final path in [
      'lib/ui/widget/dialog/import_url_dialog.dart',
      'lib/ui/book/read/config/speak_engine_dialog.dart',
      'lib/ui/book/read/config/speak_engine_list_dialog.dart',
      'lib/ui/main/bookshelf/base_bookshelf_fragment.dart',
      'lib/ui/video/video_settings_dialog.dart',
    ]) {
      final source = read(path);
      expect(source.contains('maintainSize: true'), isTrue, reason: path);
    }
  });

  test('所有语言都有新增设置文案', () {
    for (final locale in [
      'zh',
      'en',
      'zh_TW',
      'zh_HK',
      'ja',
      'pt',
      'es',
      'vi',
    ]) {
      final data = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in [
        'show_search_history',
        'search_engine_suggestions',
        'search_suggestion_url',
      ]) {
        expect(data[key], isA<String>(), reason: '$locale/$key');
      }
    }
  });
}
