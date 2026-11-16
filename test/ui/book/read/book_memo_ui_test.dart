import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 书籍备忘录 UI 接线护栏（对应上游 BookMemoDialog / ReadMenu.llMemo）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('showBookMemo 默认 false，键名与上游一致', () {
    expect(PreferKey.showBookMemo, 'showBookMemo');
    expect(AppConfig.instance.showBookMemo, isFalse);
    AppConfig.instance.showBookMemo = true;
    expect(AppConfig.instance.showBookMemo, isTrue);
  });

  test('底部菜单按开关渲染备忘按钮', () {
    final menu = File('lib/ui/book/read/read_menu.dart').readAsStringSync();
    expect(menu.contains('AppConfig.instance.showBookMemo'), isTrue);
    expect(menu.contains("'book_memo'.getString(context)"), isTrue);
    expect(menu.contains('widget.onBookMemo'), isTrue);
    expect(menu.contains('final VoidCallback? onBookMemo;'), isTrue);
  });

  test('阅读页把回调接到 showBookMemoDialog', () {
    final activity = File('lib/ui/book/read/read_book_activity.dart')
        .readAsStringSync();
    expect(activity.contains('void _showBookMemoDialog()'), isTrue);

    final parts = File('lib/ui/book/read/read_book_activity_parts.dart')
        .readAsStringSync();
    expect(parts.contains('onBookMemo: state._showBookMemoDialog'), isTrue);
    expect(
      parts.contains('showBookMemoDialog(state.context, book.bookUrl)'),
      isTrue,
    );
  });

  test('对话框具备上游的查看/编辑/清空/放弃语义', () {
    final dialog = File('lib/ui/book/read/book_memo_dialog.dart')
        .readAsStringSync();
    // 查看态 Markdown、编辑态输入框
    expect(dialog.contains('MarkdownBody('), isTrue);
    expect(dialog.contains('TextField('), isTrue);
    // 空态、更新时间、提示
    expect(dialog.contains("'book_memo_empty'.getString(context)"), isTrue);
    expect(
      dialog.contains("'book_memo_updated'") ||
          dialog.contains('I18nFmt.bookMemoUpdated('),
      isTrue,
    );
    expect(dialog.contains("'book_memo_hint'.getString(context)"), isTrue);
    // 清空二次确认、放弃草稿确认、保存失败提示
    expect(
      dialog.contains("'book_memo_clear_confirm'.getString(dialogContext)"),
      isTrue,
    );
    expect(
      dialog.contains("'book_memo_discard'.getString(dialogContext)"),
      isTrue,
    );
    expect(
      dialog.contains('I18nFmt.bookMemoSaveFailed(') ||
          dialog.contains("AppI18n.tFormat('book_memo_save_failed'"),
      isTrue,
    );
    // 上游 setLayout(MATCH_PARENT, 0.5f)：半屏
    expect(dialog.contains('heightFactor: 0.5'), isTrue);
  });

  test('备份导出与恢复都接入 bookMemo.json', () {
    final backup = File('lib/helpers/storage/backup.dart').readAsStringSync();
    expect(backup.contains("'bookMemo.json'"), isTrue);
    expect(backup.contains('appDb.bookMemoDao.all'), isTrue);
    // 空列表也写（上游 writeEmpty = true）
    expect(backup.contains('writeEmpty: true'), isTrue);

    final restore = File('lib/helpers/storage/restore.dart').readAsStringSync();
    expect(restore.contains("'bookMemo.json'"), isTrue);
    expect(restore.contains('appDb.bookMemoDao.restore'), isTrue);

    final config = File('lib/helpers/storage/backup_config.dart')
        .readAsStringSync();
    // 与 bookshelf/bookGroup 同组（对应上游 Backup.kt:54）
    expect(config.contains("case 'bookMemo.json':"), isTrue);
  });

  test('8 语言文案齐备，中文逐字对齐上游', () {
    const locales = ['zh', 'en', 'zh_TW', 'zh_HK', 'ja', 'pt', 'es', 'vi'];
    const keys = [
      'book_memo',
      'show_book_memo',
      'show_book_memo_summary',
      'book_memo_hint',
      'book_memo_empty',
      'book_memo_updated',
      'book_memo_save',
      'book_memo_clear_confirm',
      'book_memo_discard',
      'book_memo_save_failed',
    ];
    for (final locale in locales) {
      final map = jsonDecode(
        File('assets/i18n/$locale.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final key in keys) {
        expect(map[key], isA<String>(), reason: '$locale 缺 $key');
        expect((map[key] as String).trim(), isNotEmpty);
      }
    }

    final zh = jsonDecode(
      File('assets/i18n/zh.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    // 上游 values-zh/strings.xml 逐字一致
    expect(zh['book_memo'], '备忘');
    expect(zh['show_book_memo'], '显示备忘入口');
    expect(zh['show_book_memo_summary'], '在阅读底部菜单增加备忘按钮');
    expect(zh['book_memo_updated'], '更新时间：%1\$s');
    expect(zh['book_memo_save_failed'], '备忘保存失败：%1\$s');
  });
}
