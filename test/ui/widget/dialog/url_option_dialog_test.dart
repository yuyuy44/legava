import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/ui/widget/dialog/url_option_dialog.dart';
import '../../../helpers/i18n_test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    initTestI18n();
  });

  Widget buildDialog(UrlOptionDialog dialog) {
    return MaterialApp(home: Scaffold(body: dialog));
  }

  group('UrlOptionDialog', () {
    testWidgets('渲染标题与 useWebView 开关', (tester) async {
      await tester.pumpWidget(buildDialog(const UrlOptionDialog()));

      expect(find.text('Url parameter'), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsOneWidget);
    });

    testWidgets('useWebView 默认为关闭', (tester) async {
      await tester.pumpWidget(buildDialog(const UrlOptionDialog()));

      final checkbox =
          tester.widget<CheckboxListTile>(find.byType(CheckboxListTile));
      expect(checkbox.value, isFalse);
    });

    testWidgets('点击确定回传包含默认值的 JSON', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(buildDialog(UrlOptionDialog(callback: recorder)));

      // 首个 TextButton 即标题行的确定按钮
      await tester.tap(find.byType(TextButton).first);
      await tester.pumpAndSettle();

      expect(recorder.calls, 1);
      final map = jsonDecode(recorder.json!) as Map<String, dynamic>;
      expect(map['useWebView'], isFalse);
      expect(map['method'], 'GET', reason: 'method 默认应为 GET');
      expect(map['charset'], isEmpty);
    });

    testWidgets('切换 useWebView 后回传 true', (tester) async {
      final recorder = _Recorder();
      await tester.pumpWidget(buildDialog(UrlOptionDialog(callback: recorder)));

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();

      await tester.tap(find.byType(TextButton).first);
      await tester.pumpAndSettle();

      final map = jsonDecode(recorder.json!) as Map<String, dynamic>;
      expect(map['useWebView'], isTrue);
    });

    testWidgets('未传回调时点击确定不崩溃', (tester) async {
      await tester.pumpWidget(buildDialog(const UrlOptionDialog()));

      await tester.tap(find.byType(TextButton).first);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}

/// 记录回调 JSON 的测试用实现
class _Recorder implements UrlOptionCallback {
  String? json;
  int calls = 0;

  @override
  void onSuccess(String jsonOptions) {
    calls++;
    json = jsonOptions;
  }
}
