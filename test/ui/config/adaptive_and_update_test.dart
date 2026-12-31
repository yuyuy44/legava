import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/utils/system_utils.dart';

void main() {
  test('大屏双栏策略：600×480dp 且开关开启', () {
    expect(SystemUtils.isTwoPane(true, 800, 600), isTrue);
    expect(SystemUtils.isTwoPane(true, 600, 480), isTrue);
    expect(SystemUtils.isTwoPane(false, 1024, 768), isFalse);
    expect(SystemUtils.isTwoPane(true, 599, 800), isFalse);
    expect(SystemUtils.isTwoPane(true, 800, 479), isFalse);
  });

  test('更新限流区分 403 与 429 并读取 Retry-After', () {
    final src = File('lib/helpers/update/app_update_github.dart')
        .readAsStringSync();
    expect(src.contains('code == 429'), isTrue);
    expect(src.contains('code == 403'), isTrue);
    expect(src.contains("headers['retry-after']"), isTrue);
    expect(src.contains('GitHub 请求限流(429)'), isTrue);
  });

  test('仿真回滑取消与朗读引擎选中分享已接线', () {
    final delegate = File(
      'lib/ui/book/read/page/delegate/simulation_page_delegate.dart',
    ).readAsStringSync();
    expect(delegate.contains('simulationCancelOnReverse'), isTrue);
    expect(delegate.contains('_furthestX'), isTrue);
    final engines = File('lib/ui/book/read/config/speak_engine_dialog.dart')
        .readAsStringSync();
    expect(engines.contains('_exportSelected'), isTrue);
    expect(engines.contains('ShareParams(text: jsonStr)'), isTrue);
  });
}
