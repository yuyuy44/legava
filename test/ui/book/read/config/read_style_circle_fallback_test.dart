import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/ui/book/read/config/read_style_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 界面面板里的样式圆圈必须**永远可见**
///
/// 真机问题：某个样式的背景是图片（bgType=2）且图片已丢失时，圆圈既没有
/// 底色（color 为 null）也画不出图 → 整个圆圈空白、文字看不见；
/// 阅读页同样拿不到图片，背景看起来「换主题不生效」。
///
/// 根因有两点：
/// 1. `_getConfigBgImage` 解析失败时返回 `AssetImage('')`（非法资源）；
/// 2. `bgStr` 只存文件名，`File(bgStr)` / `FileImage(File(bgStr))` 用的是
///    相对路径，图片永远「不存在」。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
  });

  /// 收集 48x48 的圆形样式圆圈
  List<Container> circles(WidgetTester tester) {
    return tester
        .widgetList<Container>(find.byType(Container))
        .where((c) {
          final d = c.decoration;
          return d is BoxDecoration &&
              d.shape == BoxShape.circle &&
              c.constraints?.maxWidth == 48;
        })
        .toList();
  }

  testWidgets('背景图丢失时圆圈仍有底色（不会空白）', (tester) async {
    // 界面面板很高：给一个足够高的测试面，避免 RenderFlex 溢出掩盖断言
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final broken = Config()
      ..bgType = 2
      ..bgStr = 'definitely-missing-bg-file.jpg';
    ReadBookConfig.configList
      ..clear()
      ..add(broken)
      ..add(Config());

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: ReadStyleDialog())),
    );
    await tester.pump(const Duration(milliseconds: 50));
    // 测试环境没有加载 i18n，文案是 "xxx not found" 这种超长串，
    // 横向必然溢出；这里只关心圆圈装饰，忽略布局溢出异常
    while (tester.takeException() != null) {}

    final items = circles(tester);
    expect(items, isNotEmpty);

    final decoration = items.first.decoration as BoxDecoration;
    expect(decoration.color, isNotNull, reason: '必须有纯色兜底');
    expect(
      decoration.image,
      isNull,
      reason: '图片解析不出来时不能挂一个非法 ImageProvider',
    );
  });

  test('curBgDrawable：图片文件缺失时回退纯色', () {
    final broken = Config()
      ..bgType = 2
      ..bgStr = 'definitely-missing-bg-file.jpg';
    final info = broken.curBgDrawable();
    expect(info.isImage, isFalse);
    expect(info.color, ReadBookConfig.defaultBgColor);
  });

  test('resolveBgFilePath：纯文件名的拼接规则', () {
    // 含分隔符（用户手填的完整路径）原样返回
    expect(
      ReadBookConfig.resolveBgFilePath('/tmp/bg.png'),
      '/tmp/bg.png',
    );
    // 纯文件名：目录可用时拼到 bg 目录下；测试环境无目录时原样返回
    final resolved = ReadBookConfig.resolveBgFilePath('bg.png');
    expect(resolved.endsWith('bg.png'), isTrue);
  });
}
