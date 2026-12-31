import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/audio/audio_cache_manager.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('自定义音频缓存目录优先，未设置时回退 AppPaths', () async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    final dir = await Directory.systemTemp.createTemp('legava_audio_cache_');
    addTearDown(() async {
      if (await dir.exists()) await dir.delete(recursive: true);
    });

    AppConfig.instance.audioCacheFolder = dir.path;
    expect(await AudioCacheManager.root, dir.path);

    AppConfig.instance.audioCacheFolder = null;
    expect(await AudioCacheManager.root, contains('audioCache'));
  });
}
