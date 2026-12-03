import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/ui/book/read/config/padding_config_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 阅读菜单 → 界面 → 边距 面板
///
/// 回归两个真机问题：
/// - 面板之前用 showModalBottomSheet + 移动端不限高度，结果**占满整页**；
/// - 面板里没有可见的关闭/收起入口。
///
/// 现在：高度上限 85% 屏幕，并带显式关闭按钮（点外部也仍可关闭）。
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
  });

  Future<void> pump(WidgetTester tester, Size surface) async {
    // Flutter 3.9+ 用 tester.view 取代已废弃的 tester.binding.window
    tester.view.physicalSize = surface;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SafeArea(child: PaddingConfigDialog())),
      ),
    );
  }

  testWidgets('有可见的关闭按钮', (tester) async {
    await pump(tester, const Size(400, 800));
    expect(find.byIcon(Icons.close), findsOneWidget);
  });

  testWidgets('有预览按钮且绑定预览入口', (tester) async {
    await pump(tester, const Size(400, 800));
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);

    // 预览弹窗需要 ProviderScope + 真实排版环境，此处只验证按钮确实绑定了
    // showReadStylePreview（弹窗行为由 read_style_preview_test 覆盖）。
    final source = File('lib/ui/book/read/config/padding_config_dialog.dart')
        .readAsStringSync();
    expect(source.contains('showReadStylePreview(context)'), isTrue);
  });

  testWidgets('内容高度不超过屏幕的 85%（不再占满整页）', (tester) async {
    const surface = Size(400, 800);
    await pump(tester, surface);
    final panel = tester.getSize(find.byType(SingleChildScrollView));
    expect(panel.height, lessThanOrEqualTo(surface.height * 0.85 + 0.5));
  });

  testWidgets('面板宽度不超过屏幕的 90%（上游 setLayout(0.9f)）', (tester) async {
    const surface = Size(400, 800);
    await pump(tester, surface);
    final panel = tester.getSize(find.byType(SingleChildScrollView));
    expect(panel.width, lessThanOrEqualTo(surface.width * 0.9 + 0.5));
  });

  testWidgets('点关闭按钮会退出', (tester) async {
    await pump(tester, const Size(400, 800));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    // MaterialApp 的 home 仍在，说明弹窗已被 pop 掉
    expect(find.byType(PaddingConfigDialog), findsNothing);
  });
}
