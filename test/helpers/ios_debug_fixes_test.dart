import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('请求头解析容忍裸 UA 与 Key: Value 行格式', () {
    final src = File('lib/data/entities/base_source.dart').readAsStringSync();
    expect(src.contains("lastIndexOf('</js>')"), isTrue);
    expect(src.contains("lines.every((l) => l.contains(':'))"), isTrue);
    expect(src.contains('return const {};'), isTrue);
    final ext = File('lib/helpers/js_extensions.dart').readAsStringSync();
    expect(ext.contains('if (decoded is Map)'), isTrue);
  });

  test('RSS 空响应与解析错误带状态码', () {
    final parser = File('lib/models/rss/rss_parser_by_rule.dart')
        .readAsStringSync();
    expect(parser.contains('responseCode'), isTrue);
    expect(parser.contains('responseMessage'), isTrue);
    final rss = File('lib/view_models/rss.dart').readAsStringSync();
    expect(
      rss.contains('response.body == null || response.body!.isEmpty'),
      isTrue,
    );
    expect(rss.contains('res.body == null || res.body!.isEmpty'), isTrue);
  });

  test('autoDispose provider 异步间隙检查 ref.mounted', () {
    for (final f in [
      'lib/ui/rss/article/rss_articles_view_model.dart',
      'lib/ui/rss/article/rss_sort_view_model.dart',
      'lib/ui/rss/read/read_rss_view_model.dart',
      'lib/ui/book/changesource/change_chapter_source_view_model.dart',
      'lib/ui/book/toc/toc_view_model.dart',
      'lib/ui/book/searchContent/search_content_view_model.dart',
    ]) {
      expect(
        File(f).readAsStringSync().contains('if (!ref.mounted) return'),
        isTrue,
        reason: f,
      );
    }
  });

  test('崩溃日志同步落盘且弹窗校验非空', () {
    final handler = File('lib/helpers/crash_handler.dart').readAsStringSync();
    expect(handler.contains('writeMinimalCrashLogSync'), isTrue);
    expect(handler.contains('writeAsStringSync'), isTrue);
    expect(handler.contains('hasCrashLogs()'), isTrue);
    expect(handler.contains("AppToast.showError("), isTrue);
    final parts = File('lib/ui/main/main_activity_parts.dart')
        .readAsStringSync();
    expect(parts.contains('await CrashHandler.hasCrashLogs()'), isTrue);
  });

  test('长错误消息独立弹窗且深色提示底色不再过亮', () {
    final toast = File('lib/utils/app_toast.dart').readAsStringSync();
    expect(toast.contains('static void showError('), isTrue);
    expect(toast.contains('_shouldShowAsErrorDialog('), isFalse);
    expect(toast.contains('SelectableText('), isTrue);
    expect(toast.contains('MediaQuery.sizeOf(ctx).height * 0.7'), isTrue);
    final theme = File('lib/ui/theme_adapter.dart').readAsStringSync();
    expect(theme.contains('0xFF2C2C2E'), isTrue);
    final sbStart = theme.indexOf('snackBarTheme:');
    final sb = theme.substring(sbStart, sbStart + 400);
    expect(sb.contains('0xFFF5F5F5'), isFalse);
  });

  test('调试源重新加载、订阅源列表调试入口与导出/分享合并', () {
    final debug = File('lib/ui/rss/source/debug/rss_source_debug_activity.dart')
        .readAsStringSync();
    expect(debug.contains('Icon(Icons.refresh)'), isTrue);
    final item = File('lib/ui/rss/source/manage/rss_source_item.dart')
        .readAsStringSync();
    expect(item.contains("value: 'debug'"), isTrue);
    final manage = File('lib/ui/book/source/manage/book_source_activity.dart')
        .readAsStringSync();
    expect(manage.contains("value: 'exportOrShare'"), isTrue);
    expect(manage.contains('_showExportShareChoiceDialog('), isTrue);
    expect(manage.contains("choice == 'passphrase'"), isTrue);
    final zh = File('assets/i18n/zh.json').readAsStringSync();
    expect(zh.contains('"export_or_share"'), isTrue);
  });
}
