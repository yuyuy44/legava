import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  String read(String path) => File(path).readAsStringSync();

  test('移动端快捷输入栏已接入浏览器与源编辑器', () {
    final pubspec = read('pubspec.yaml');
    expect(pubspec.contains('keyboard_actions:'), isTrue);

    final shortcuts = read('lib/ui/widget/keyboard/keyboard_shortcut_bar.dart');
    for (final value in [
      'https://',
      'www.',
      '.',
      '/',
      '.com',
      '?',
      '=',
      '&',
      '#',
      ':',
    ]) {
      expect(shortcuts.contains("value: '$value'"), isTrue, reason: value);
    }
    expect(shortcuts.contains("key: '@js:'"), isTrue);
    expect(shortcuts.contains("value: '<js></js>'"), isTrue);
    expect(shortcuts.contains("key: '@'"), isTrue);
    expect(shortcuts.contains('Width = double.infinity'), isFalse);
    expect(shortcuts.contains('width: double.infinity'), isTrue);
    expect(shortcuts.contains('Row('), isTrue);
    expect(shortcuts.contains('keyboardRowsNotifier'), isTrue);
    expect(shortcuts.contains('KeyboardShortcutBar.grid('), isTrue);

    final browserHome = read('lib/ui/browser/browser_home_page.dart');
    expect(browserHome.contains('KeyboardActions('), isTrue);
    expect(browserHome.contains('enabled: true'), isTrue);
    expect(browserHome.contains('KeyboardShortcutBar.browserFooter'), isTrue);
    expect(browserHome.contains('showBar: false'), isTrue);

    final chromeBar = read('lib/ui/widget/browser/browser_chrome_bar.dart');
    expect(chromeBar.contains('KeyboardShortcutBar.browserFooter'), isTrue);
    expect(chromeBar.contains('showBar: false'), isTrue);

    final codeView = read('lib/ui/widget/code/code_view.dart');
    expect(codeView.contains('KeyboardShortcutBar.sourceEditorFooter'), isTrue);
    expect(codeView.contains('showBar: false'), isTrue);
    expect(codeView.contains('KeyboardAssistsRepository().all()'), isTrue);

    // 源编辑列表里的 CodeView 不再重复挂 footer，页面级 KeyboardToolPop 统一负责。
    final bookAdapter = read(
      'lib/ui/book/source/edit/book_source_edit_adapter.dart',
    );
    expect(bookAdapter.contains('enableKeyboardShortcuts: false'), isTrue);

    // 源编辑普通输入框复用 KeyboardToolPop，焦点跟随全局主焦点。
    final toolPop = read('lib/ui/widget/keyboard/keyboard_tool_pop.dart');
    expect(toolPop.contains('FocusManager.instance.addListener'), isTrue);
    expect(toolPop.contains('KeyboardShortcutBar.grid('), isTrue);
    expect(toolPop.contains("item.key == '@js:'"), isFalse);
    expect(toolPop.contains('withRequiredSourceAssists'), isTrue);
    expect(toolPop.contains("const Text('❓'"), isFalse);
    expect(toolPop.contains("Icons.help_outline"), isTrue);
    expect(toolPop.contains("Icons.keyboard_hide"), isTrue);
    expect(toolPop.contains('findAncestorWidgetOfExactType<CodeView>'), isTrue);
    for (final path in [
      'lib/ui/book/source/edit/book_source_edit_activity.dart',
      'lib/ui/rss/source/edit/rss_source_edit_activity.dart',
      'lib/ui/replace/edit/replace_edit_activity.dart',
    ]) {
      expect(
        read(path).contains('KeyboardToolPop(callback: this)'),
        isTrue,
        reason: path,
      );
    }
  });

  test('快捷栏支持 1-5 行配置', () {
    final preferKey = read('lib/constants/prefer_key.dart');
    expect(preferKey.contains("showBoardLine = 'showBoardLine'"), isTrue);

    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('keyboardRowsNotifier'), isTrue);
    expect(config.contains('int get keyboardRows'), isTrue);
    expect(config.contains('.clamp(1, 5)'), isTrue);
    expect(config.contains('keyboardHideNotifier'), isTrue);

    final shortcuts = read('lib/ui/widget/keyboard/keyboard_shortcut_bar.dart');
    expect(shortcuts.contains('hideKeyboard('), isTrue);
    expect(shortcuts.contains('keyboardHideNotifier.value++'), isTrue);

    final toolPop = read('lib/ui/widget/keyboard/keyboard_tool_pop.dart');
    expect(toolPop.contains('keyboardHideNotifier.addListener'), isTrue);
    expect(toolPop.contains('_onKeyboardHide'), isTrue);
    for (final path in [
      'lib/ui/book/source/edit/book_source_edit_activity.dart',
      'lib/ui/rss/source/edit/rss_source_edit_activity.dart',
    ]) {
      expect(read(path).contains('_onTabChanged'), isTrue, reason: path);
    }
    expect(toolPop.contains('enableKeyboardShortcuts'), isTrue);
    expect(toolPop.contains('findAncestorWidgetOfExactType<CodeView>'), isTrue);
    expect(
      shortcuts.contains('MouseWheelHorizontalScroll('),
      isTrue,
      reason: 'Windows 滚轮横向滚动',
    );
    final mouseScroll = read('lib/ui/widget/mouse_drag_scroll.dart');
    expect(mouseScroll.contains('class MouseWheelHorizontalScroll'), isTrue);
    expect(mouseScroll.contains('PointerScrollEvent'), isTrue);

    final assistsConfig = read(
      'lib/ui/widget/keyboard/keyboard_assists_config.dart',
    );
    expect(assistsConfig.contains('_showRowsDialog'), isTrue);
    expect(assistsConfig.contains('setMinValue(1)'), isTrue);
    expect(assistsConfig.contains('setMaxValue(5)'), isTrue);

    for (final key in [
      'setting_show_line_number',
      'show_line_number',
      'hide_keyboard',
    ]) {
      final data = jsonDecode(
        File('assets/i18n/zh.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(data[key], isA<String>(), reason: key);
    }
  });
}
