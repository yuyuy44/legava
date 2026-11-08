import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/about/read_record_cover.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 阅读记录统计卡片背景（对应上游 readRecordCover / readRecordCoverDark）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  group('配置读写', () {
    test('默认未设置，写入与清除都生效', () {
      expect(AppConfig.instance.readRecordCover, isEmpty);
      expect(AppConfig.instance.readRecordCoverDark, isEmpty);

      AppConfig.instance.readRecordCover = '/tmp/day.png';
      AppConfig.instance.readRecordCoverDark = '/tmp/night.png';
      expect(AppConfig.instance.readRecordCover, '/tmp/day.png');
      expect(AppConfig.instance.readRecordCoverDark, '/tmp/night.png');

      AppConfig.instance.readRecordCover = '';
      expect(AppConfig.instance.readRecordCover, isEmpty);
      expect(AppConfig.instance.readRecordCoverDark, '/tmp/night.png',
          reason: '日/夜两个配置互不影响');
    });
  });

  group('按日夜选择背景', () {
    test('日间用日间图，夜间用夜间图', () {
      expect(
        readRecordCoverPath(
          isNight: false,
          dayPath: 'day',
          nightPath: 'night',
        ),
        'day',
      );
      expect(
        readRecordCoverPath(
          isNight: true,
          dayPath: 'day',
          nightPath: 'night',
        ),
        'night',
      );
    });

    test('只设置一张时两种模式都用它', () {
      expect(
        readRecordCoverPath(isNight: true, dayPath: 'day', nightPath: ''),
        'day',
      );
      expect(
        readRecordCoverPath(isNight: false, dayPath: '', nightPath: 'night'),
        'night',
      );
    });

    test('都未设置时返回空串（不画背景）', () {
      expect(
        readRecordCoverPath(isNight: false, dayPath: '', nightPath: ''),
        isEmpty,
      );
      expect(
        readRecordCoverPath(isNight: true, dayPath: '', nightPath: ''),
        isEmpty,
      );
    });
  });
}
