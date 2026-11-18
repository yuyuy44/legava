import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 边距面板大号调节控件（上游 #1404 `readPaddingLargeControls`）
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('配置键与默认值对齐上游（false）', () {
    final key = read('lib/constants/prefer_key.dart');
    expect(key.contains('readPaddingLargeControls = '), isTrue);

    final config = read('lib/helpers/config/app_config.dart');
    expect(config.contains('bool get readPaddingLargeControls'), isTrue);
    expect(
      config.contains('prefs.getBool(PreferKey.readPaddingLargeControls) ?? false'),
      isTrue,
    );
  });

  test('滑块提供 −/+ 步进并按配置放大', () {
    final source = read('lib/ui/book/read/config/padding_config_dialog.dart');
    expect(source.contains('_toggleLargeControls'), isTrue);
    // 上游 updateControlSizes：按钮 28→48dp；图标按 Flutter 绘制方式略小于按钮
    expect(source.contains('large ? 48.0 : 28.0'), isTrue);
    expect(source.contains('large ? 26.0 : 16.0'), isTrue);
    expect(source.contains('Icons.remove'), isTrue);
    expect(source.contains('Icons.add'), isTrue);
    // 步进必须夹在 0..max 内，不能越界
    expect(source.contains('.clamp(0, max.toInt())'), isTrue);
  });

  test('长按入口绑定在正文分区标题上（替代上游长按分区按钮）', () {
    final source = read('lib/ui/book/read/config/padding_config_dialog.dart');
    expect(source.contains('onLongPress: _toggleLargeControls'), isTrue);
    expect(source.contains("'main_body'.getString(context)"), isTrue);
  });
}
