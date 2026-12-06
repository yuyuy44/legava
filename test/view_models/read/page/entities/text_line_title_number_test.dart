import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    await ReadBookConfig.initConfigs();
    ReadBookConfig.durConfig = Config(
      textColor: '#111111',
      titleColor: 0x222222,
      titleNumberColor: 0x333333,
    );
  });

  test('编号颜色为 0 时跟随正文色而非标题色', () {
    final line = TextLine(isTitleNumber: true);
    ReadBookConfig.durConfig = Config(
      textColor: '#111111',
      titleColor: 0x222222,
      titleNumberColor: 0,
    );
    expect(line.resolvedTextColor(ReadBookConfig()), 0xFF111111);
  });

  test('编号色、标题色与正文色按优先级返回', () {
    ReadBookConfig.durConfig = Config(
      textColor: '#111111',
      titleColor: 0x222222,
      titleNumberColor: 0x333333,
    );
    expect(
      TextLine(isTitleNumber: true).resolvedTextColor(ReadBookConfig()),
      0x333333,
    );
    expect(
      TextLine(isTitle: true).resolvedTextColor(ReadBookConfig()),
      0x222222,
    );
    expect(TextLine().resolvedTextColor(ReadBookConfig()), 0xFF111111);
  });

  test('copy 保留章节编号标记', () {
    final line = TextLine(isTitleNumber: true);
    expect(line.copy().isTitleNumber, isTrue);
  });
}
