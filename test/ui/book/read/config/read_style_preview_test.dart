// 阅读样式预览回归：显隐与内容必须跟随当前配置
//
// 此前预览把页眉/页脚做成恒显示，用户关闭页眉后预览仍显示，与真实阅读页不符。
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/read_tip_config.dart';
import 'package:legava/ui/book/read/config/read_style_preview.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
  });

  setUp(() {
    // 固定初始状态
    ReadTipConfig.headerMode = 2; // 始终隐藏
    ReadTipConfig.footerMode = 1; // 始终隐藏
    ReadTipConfig.tipHeaderLeft = ReadTipConfig.none;
    ReadTipConfig.tipHeaderMiddle = ReadTipConfig.none;
    ReadTipConfig.tipHeaderRight = ReadTipConfig.none;
    ReadTipConfig.tipFooterLeft = ReadTipConfig.none;
    ReadTipConfig.tipFooterMiddle = ReadTipConfig.none;
    ReadTipConfig.tipFooterRight = ReadTipConfig.none;
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ReadStylePreview())),
    );
  }

  testWidgets('headerMode=2 且 footerMode=1 时不显示页眉页脚', (tester) async {
    await pump(tester);
    expect(find.byKey(const Key('read_style_preview_header')), findsNothing);
    expect(find.byKey(const Key('read_style_preview_footer')), findsNothing);
  });

  testWidgets('headerMode=1 显示页眉，内容按提示类型渲染', (tester) async {
    ReadTipConfig.headerMode = 1;
    ReadTipConfig.tipHeaderLeft = ReadTipConfig.time;
    await pump(tester);

    expect(find.byKey(const Key('read_style_preview_header')), findsOneWidget);
    expect(find.text('12:30'), findsOneWidget);
    expect(find.byKey(const Key('read_style_preview_footer')), findsNothing);
  });

  testWidgets('footerMode=0 显示页脚', (tester) async {
    ReadTipConfig.footerMode = 0;
    await pump(tester);
    expect(find.byKey(const Key('read_style_preview_footer')), findsOneWidget);
  });

  testWidgets('headerMode=0 且隐藏状态栏时显示页眉', (tester) async {
    ReadTipConfig.headerMode = 0;
    ReadBookConfig.instance.hideStatusBar = true;
    await pump(tester);
    expect(find.byKey(const Key('read_style_preview_header')), findsOneWidget);
  });

  testWidgets('splitChapterTitle 开启时标题可拆分且正常渲染', (tester) async {
    ReadBookConfig.durConfig.splitChapterTitle = true;
    await pump(tester);

    // 拆分模式下标题区渲染为编号 + 名称两行，且无异常
    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('read_style_preview_title')), findsOneWidget);
  });

  testWidgets('正文字号含平台缩放，与真实排版同源', (tester) async {
    final config = ReadBookConfig.durConfig;
    config.textSize = 24;
    await pump(tester);

    final body = tester.widget<RichText>(
      find.byKey(const Key('read_style_preview_body')),
    );
    final expected = 24.0 * ChapterProvider.platformScaleFactor;
    final spans = (body.text as TextSpan).children!;
    final span = spans.last as TextSpan;
    expect(span.style?.fontSize, closeTo(expected, 0.01));
  });
}
