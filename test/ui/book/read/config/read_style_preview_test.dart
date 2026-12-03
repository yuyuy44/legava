// 阅读样式预览回归：复用真实 PageView，且预览模式不得污染全局排版状态
//
// 预览曾自己复制一套渲染逻辑，导致字号/页眉/背景等反复与阅读页对不上。
// 现在改为 PageView(previewMode)，这些测试锁住「只读不写」的核心契约。
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/ui/book/read/config/read_style_preview.dart';
import 'package:legava/ui/book/read/page/page_view.dart' as read_page;
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
  });

  Future<void> pumpPreview(WidgetTester tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: makeReadBookContainer(),
        child: const MaterialApp(home: Scaffold(body: ReadStylePreview())),
      ),
    );
  }

  testWidgets('ReadStylePreview 用预览模式的 PageView 渲染', (tester) async {
    await pumpPreview(tester);

    final pageView = tester.widget<read_page.PageView>(
      find.byType(read_page.PageView),
    );
    expect(pageView.previewMode, isTrue);
    expect(pageView.isMainView, isFalse);
  });

  testWidgets('预览模式渲染不改写全局 textScaleFactor', (tester) async {
    // 设一个与 MediaQuery 不同的值，若预览写入就会被覆盖
    ChapterProvider.textScaleFactor = 3.75;
    addTearDown(() => ChapterProvider.textScaleFactor = 1.0);

    await pumpPreview(tester);
    await tester.pumpAndSettle();

    expect(ChapterProvider.textScaleFactor, 3.75);
  });

  testWidgets('预览模式渲染不触发全局尺寸变化', (tester) async {
    final width = ChapterProvider.viewWidth;
    final height = ChapterProvider.viewHeight;
    addTearDown(() {
      ChapterProvider.viewWidth = width;
      ChapterProvider.viewHeight = height;
    });

    await pumpPreview(tester);
    await tester.pumpAndSettle();

    expect(ChapterProvider.viewWidth, width);
    expect(ChapterProvider.viewHeight, height);
  });
}
