import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/video_play_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 视频播放配置（对应上游 model/VideoPlay.kt 的偏好部分）
///
/// 上游在独立 SharedPreferences `video_config` 里存 5 项，
/// key / 默认值都与这里保持一致：
/// autoPlay=true、startFull=false、defaultFloatWindow=false、
/// fullBottomProgressBar=true、longPressSpeed=30（5..60，单位 0.1x）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final config = VideoPlayConfig.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  test('默认值与上游一致', () {
    expect(config.autoPlay, isTrue);
    expect(config.startFull, isFalse);
    expect(config.defaultFloatWindow, isFalse);
    expect(config.fullBottomProgressBar, isTrue);
    expect(config.longPressSpeed, VideoPlayConfig.defaultLongPressSpeed);
    expect(config.longPressSpeedValue, 3.0);
  });

  test('读写后能持久化（key 与上游同名）', () async {
    config
      ..autoPlay = false
      ..startFull = true
      ..defaultFloatWindow = true
      ..fullBottomProgressBar = false
      ..longPressSpeed = 45;

    final prefs = AppConfig.instance.prefs;
    expect(prefs.getBool('autoPlay'), isFalse);
    expect(prefs.getBool('startFull'), isTrue);
    expect(prefs.getBool('defaultFloatWindow'), isTrue);
    expect(prefs.getBool('fullBottomProgressBar'), isFalse);
    expect(prefs.getInt('longPressSpeed'), 45);
    expect(config.longPressSpeedValue, 4.5);
  });

  test('长按倍速越界时收敛到 5..60（上游 NumberPicker 的范围）', () {
    config.longPressSpeed = 1;
    expect(config.longPressSpeed, VideoPlayConfig.minLongPressSpeed);

    config.longPressSpeed = 999;
    expect(config.longPressSpeed, VideoPlayConfig.maxLongPressSpeed);
  });
}
