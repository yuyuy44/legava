import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/utils/import_url_cache.dart';
import 'package:legava_flutter/ui/widget/dialog/import_url_dialog.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cacheKey = 'test_import_url';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
    // 用公开 API 预置历史记录，避免测试依赖内部存储格式
    ImportUrlCache.addUrl(cacheKey, 'http://a.com/1.json');
    ImportUrlCache.addUrl(cacheKey, 'http://b.com/2.json');
  });

  /// 通过 Navigator 打开对话框，以便捕获 pop 的返回值
  Future<_ResultHolder> _open(WidgetTester tester) async {
    final holder = _ResultHolder();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () async {
                holder.value = await Navigator.of(ctx).push<String>(
                      MaterialPageRoute(
                        builder: (_) => const ImportUrlDialog(
                          title: '导入书源',
                          hintText: '请输入 URL',
                          cacheKey: cacheKey,
                        ),
                      ),
                    );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return holder;
  }

  /// actions 中最后一个 TextButton 即「导入」按钮（顺序为 cancel → import）
  Finder _importButton() => find.byType(TextButton).last;

  group('ImportUrlDialog', () {
    testWidgets('渲染标题与输入框提示', (tester) async {
      await _open(tester);

      expect(find.text('导入书源'), findsOneWidget);
      expect(find.text('请输入 URL'), findsOneWidget);
    });

    testWidgets('展示预置的历史记录', (tester) async {
      await _open(tester);

      expect(find.text('http://a.com/1.json'), findsOneWidget);
      expect(find.text('http://b.com/2.json'), findsOneWidget);
    });

    testWidgets('输入内容按包含关系过滤历史', (tester) async {
      await _open(tester);

      await tester.enterText(find.byType(TextField), 'b.com');
      await tester.pump();

      expect(find.text('http://b.com/2.json'), findsOneWidget);
      expect(find.text('http://a.com/1.json'), findsNothing);
    });

    testWidgets('无匹配历史时隐藏历史区', (tester) async {
      await _open(tester);

      await tester.enterText(find.byType(TextField), 'zzz-not-match');
      await tester.pump();

      expect(find.text('http://a.com/1.json'), findsNothing);
      expect(find.text('http://b.com/2.json'), findsNothing);
    });

    testWidgets('清空输入后恢复全部历史', (tester) async {
      await _open(tester);

      await tester.enterText(find.byType(TextField), 'b.com');
      await tester.pump();
      expect(find.text('http://a.com/1.json'), findsNothing);

      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      expect(find.text('http://a.com/1.json'), findsOneWidget);
    });

    testWidgets('点击历史记录填入输入框', (tester) async {
      await _open(tester);

      await tester.tap(find.text('http://a.com/1.json'));
      await tester.pump();

      final textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.controller?.text, 'http://a.com/1.json');
    });

    testWidgets('删除单条历史同时移出缓存', (tester) async {
      await _open(tester);

      // 精确定位 a.com 所在 ListTile 的删除按钮：
      // 历史记录的排列顺序不由本测试保证，不能依赖 byIcon(...).first
      final tile = find.ancestor(
        of: find.text('http://a.com/1.json'),
        matching: find.byType(ListTile),
      );
      await tester.tap(
        find.descendant(of: tile, matching: find.byIcon(Icons.close)),
      );
      await tester.pump();

      expect(find.text('http://a.com/1.json'), findsNothing);
      expect(find.text('http://b.com/2.json'), findsOneWidget);
      expect(
        ImportUrlCache.getUrls(cacheKey),
        isNot(contains('http://a.com/1.json')),
        reason: '删除应同步持久化到缓存',
      );
    });

    testWidgets('点击导入返回输入的 URL', (tester) async {
      final holder = await _open(tester);

      await tester.enterText(find.byType(TextField), 'http://c.com/3.json');
      await tester.pump();

      await tester.tap(_importButton());
      await tester.pumpAndSettle();

      expect(holder.value, 'http://c.com/3.json');
    });

    testWidgets('空输入点击导入不关闭', (tester) async {
      final holder = await _open(tester);

      await tester.tap(_importButton());
      await tester.pumpAndSettle();

      expect(holder.value, isNull);
      expect(find.text('导入书源'), findsOneWidget, reason: '对话框应仍可见');
    });

    testWidgets('绝对 URL 会写入历史缓存', (tester) async {
      await _open(tester);

      await tester.enterText(find.byType(TextField), 'https://d.com/4.json');
      await tester.pump();
      await tester.tap(_importButton());
      await tester.pumpAndSettle();

      expect(
        ImportUrlCache.getUrls(cacheKey),
        contains('https://d.com/4.json'),
      );
    });

    testWidgets('非绝对 URL 不写入历史缓存', (tester) async {
      await _open(tester);

      await tester.enterText(find.byType(TextField), 'not-a-url');
      await tester.pump();
      await tester.tap(_importButton());
      await tester.pumpAndSettle();

      expect(
        ImportUrlCache.getUrls(cacheKey),
        isNot(contains('not-a-url')),
        reason: '非绝对 URL 属于无效输入，不应污染历史记录',
      );
    });
  });
}

/// 承载对话框 pop 返回值
class _ResultHolder {
  String? value;
}
