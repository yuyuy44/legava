import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/image/cover_text_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 默认书名样式：配置必须真正作用于封面字号计算。
///
/// 关键约束：默认状态（未开启自定义字号/自适应/横排）下，所有字号
/// 必须退化为本端原有的 width/6 与 width/10，避免升级后封面视觉突变。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('新配置默认值：不改变原有封面外观', () {
    final config = AppConfig.instance;
    expect(config.coverHorizontal, isFalse);
    expect(config.coverTitleAdaptive, isFalse);
    expect(config.coverCustomFontSize, isFalse);
    expect(config.coverFont, isEmpty);
    expect(config.coverTitleLargeSize, 100);
    expect(config.coverTitleSmallSize, 100);
    expect(config.coverAuthorLargeSize, 100);
    expect(config.coverAuthorSmallSize, 100);

    final style = CoverTextStyle.current();
    expect(style.titleLargeSize(600), 100.0);
    expect(style.titleSmallSize(600), 60.0);
    expect(style.authorLargeSize(600), 60.0);
    expect(style.authorSmallSize(600), 60.0);
    expect(style.adaptiveFactor(30), 1.0);
  });

  test('开启自定义字号后按比例缩放，100% 等于原字号', () {
    final config = AppConfig.instance;
    config.coverCustomFontSize = true;
    config.coverTitleLargeSize = 150;
    config.coverTitleSmallSize = 50;
    config.coverAuthorLargeSize = 100;
    config.coverAuthorSmallSize = 80;

    final style = CoverTextStyle.current();
    expect(style.titleLargeSize(600), 150.0);
    expect(style.titleSmallSize(600), 30.0);
    expect(style.authorLargeSize(600), 60.0);
    expect(style.authorSmallSize(600), 48.0);
  });

  test('字号百分比被限制在 20–200，避免极端值把封面画坏', () {
    const style = CoverTextStyle(
      horizontal: false,
      titleAdaptive: false,
      customFontSize: true,
      titleLarge: 9999,
      titleSmall: -5,
      authorLarge: 100,
      authorSmall: 100,
    );
    expect(style.titleLargeSize(600), 200.0);
    expect(style.titleSmallSize(600), 12.0);
  });

  test('标题自适应：长标题缩小，关闭时恒为 1', () {
    const off = CoverTextStyle(
      horizontal: false,
      titleAdaptive: false,
      customFontSize: false,
      titleLarge: 100,
      titleSmall: 100,
      authorLarge: 100,
      authorSmall: 100,
    );
    const on = CoverTextStyle(
      horizontal: true,
      titleAdaptive: true,
      customFontSize: false,
      titleLarge: 100,
      titleSmall: 100,
      authorLarge: 100,
      authorSmall: 100,
    );
    expect(off.adaptiveFactor(30), 1.0);
    expect(on.adaptiveFactor(8), 1.0);
    expect(on.adaptiveFactor(18), lessThan(1.0));
    expect(on.adaptiveFactor(1000), greaterThanOrEqualTo(0.65));
  });

  test('配置写入可通过 current() 读回，并参与 == 比较（触发重绘）', () {
    final before = CoverTextStyle.current();
    AppConfig.instance.coverHorizontal = true;
    AppConfig.instance.coverTitleSmallSize = 80;

    final after = CoverTextStyle.current();
    expect(after.horizontal, isTrue);
    expect(after.titleSmall, 80);
    expect(after, isNot(before));
  });

  test('revision 通知可递增，供所有封面重建 painter', () {
    final before = CoverTextStyle.revision.value;
    CoverTextStyle.notifyChanged();
    expect(CoverTextStyle.revision.value, before + 1);
  });
}
