// 阅读样式预览回归：复用真实 PageView，走与阅读页完全相同的初始化路径
//
// 预览曾自己复制一套渲染逻辑，导致字号/页眉/背景等反复与阅读页对不上。
// 现在 PageView(previewMode) 的 ContentTextView 用 LayoutBuilder 上报内容区
// 尺寸并走 upViewSize，与阅读页同源；previewMode 只禁交互/IO 副作用。
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/ui/book/read/config/read_style_preview.dart';
import 'package:legava/ui/book/read/page/page_view.dart' as read_page;
import 'package:legava/ui/book/read/page/view/content_text_view.dart';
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

  testWidgets('预览浮层有预览模式标签和关闭按钮', (tester) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: makeReadBookContainer(),
        child: const MaterialApp(home: Scaffold(body: ReadStylePreviewDialog())),
      ),
    );

    expect(find.byIcon(Icons.close), findsOneWidget);
    // 标签文案由 i18n 提供；测试环境用 key 兜底检查绑定关系
    final source = File(
      'lib/ui/book/read/config/read_style_preview.dart',
    ).readAsStringSync();
    expect(source.contains("'preview_mode'.getString(context)"), isTrue);
    // 浮层随深浅主题取色，不能写死黑白
    expect(source.contains('Theme.of(context).brightness'), isTrue);
  });

  test('预览模式页脚用示例值，不泄漏真实书名/章节/进度', () {
    final source = File(
      'lib/ui/book/read/page/page_view.dart',
    ).readAsStringSync();
    // _buildTipWidget 有 previewMode 分支，且章节标题/书名取示例文案
    expect(source.contains('if (widget.previewMode) {'), isTrue);
    expect(
      source.contains("'read_style_preview_title'.getString(context)"),
      isTrue,
    );
    expect(source.contains("'example'.getString(context)"), isTrue);
    // 模板替换同样按 previewMode 切换
    expect(source.contains('final preview = widget.previewMode;'), isTrue);
  });

  test('阅读页背景优先用当前 drawable 色，不依赖静态缓存', () {
    final pageView = File(
      'lib/ui/book/read/page/page_view.dart',
    ).readAsStringSync();
    final paragraph = File(
      'lib/ui/book/read/paragraph/paragraph_read_view.dart',
    ).readAsStringSync();
    expect(pageView.contains('bgDrawable.color != null'), isTrue);
    expect(paragraph.contains('bg.color != null'), isTrue);
    for (final source in [pageView, paragraph]) {
      expect(source.contains('MediaQuery.platformBrightnessOf(context)'), isTrue);
    }
  });

  testWidgets('预览的 ContentTextView 允许上报内容区尺寸', (tester) async {
    await pumpPreview(tester);

    final view = tester.widget<ContentTextView>(
      find.byType(ContentTextView),
    );
    expect(view.previewMode, isTrue);
  });

  testWidgets('预览渲染后排版引擎按内容区尺寸初始化', (tester) async {
    // 模拟「没打开过书」：引擎未初始化
    ChapterProvider.contentPaint = null;
    ChapterProvider.viewWidth = 0;
    ChapterProvider.viewHeight = 0;
    addTearDown(() => ChapterProvider.contentPaint = null);

    await pumpPreview(tester);
    await tester.pumpAndSettle();

    // ContentTextView 的 LayoutBuilder 应已走 upViewSize 完成初始化，
    // 内容区尺寸由布局约束决定（非全屏 MediaQuery）。
    expect(ChapterProvider.viewWidth, greaterThan(0));
    expect(ChapterProvider.viewHeight, greaterThan(0));
    expect(ChapterProvider.contentPaint, isNotNull);
    expect(ChapterProvider.textScaleFactor, closeTo(1.0, 0.01));
  });
}
