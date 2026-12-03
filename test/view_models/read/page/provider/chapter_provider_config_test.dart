// 排版配置来源回归：shareLayout 关闭时读 durConfig，开启时读 shareConfig
//
// 此前排版代码硬读 shareConfig，未开共享排版时 shareConfig 为 null，
// 导致标题位置/字号/间距等设置不起作用（详见 tip_config 设置项）。
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

import '../../../../test_helper.dart';

void main() {
  setUp(() async {
    await setUpTestEnv();
  });

  tearDown(() async {
    ReadBookConfig.shareConfig = null;
    await tearDownTestEnv();
  });

  test('shareLayout=false 时排版读当前样式配置 durConfig', () async {
    ReadBookConfig.shareConfig = null;
    final dur = ReadBookConfig.durConfig;
    dur.titleTopSpacing = 33;
    dur.paddingLeft = 27;
    dur.lineSpacingExtra = 15;
    // 确保 shareLayout 关闭（setUpTestEnv 的默认值）
    ReadBookConfig.instance.shareLayout = false;

    ChapterProvider.upStyle();
    ChapterProvider.upViewSize(400, 800);

    expect(ChapterProvider.titleTopSpacing, 33);
    expect(ChapterProvider.paddingLeft, 27);
    expect(ChapterProvider.lineSpacingExtra, 1.5);
  });

  test('预览静默初始化：未打开书时也能准备好排版且尺寸生效', () async {
    // 模拟「没打开过任何书」：引擎未初始化
    ChapterProvider.contentPaint = null;
    ChapterProvider.viewWidth = 0;
    ChapterProvider.viewHeight = 0;

    ChapterProvider.ensureInitializedForPreview(
      360,
      720,
      textScaleFactor: 1.25,
    );

    expect(ChapterProvider.contentPaint, isNotNull);
    expect(ChapterProvider.contentPaintTextHeight, greaterThan(0));
    expect(ChapterProvider.viewWidth, 360);
    expect(ChapterProvider.viewHeight, 720);
    expect(ChapterProvider.textScaleFactor, 1.25);
  });

  test('预览静默初始化不覆盖已初始化状态', () async {
    ChapterProvider.upStyle();
    ChapterProvider.upViewSize(400, 800);
    final width = ChapterProvider.viewWidth;
    final scale = ChapterProvider.textScaleFactor;

    ChapterProvider.ensureInitializedForPreview(
      999,
      999,
      textScaleFactor: 4.0,
    );

    expect(ChapterProvider.viewWidth, width);
    expect(ChapterProvider.textScaleFactor, scale);
  });

  test('shareLayout=true 时排版读 shareConfig', () async {
    final shared = Config(titleTopSpacing: 44, paddingLeft: 12);
    ReadBookConfig.shareConfig = shared;
    ReadBookConfig.instance.shareLayout = true;

    ChapterProvider.upStyle();
    ChapterProvider.upViewSize(400, 800);

    expect(ChapterProvider.titleTopSpacing, 44);
    expect(ChapterProvider.paddingLeft, 12);
  });
}
