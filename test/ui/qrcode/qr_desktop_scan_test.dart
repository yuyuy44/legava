import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 桌面扫码按平台规则整改：不留「不支持」占位，改为全平台可用的
/// 「从图片识别二维码」主操作。
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('扫码 Fragment 桌面端提供可点击的图片识别入口', () {
    final src = read('lib/ui/qrcode/qrcode_fragment.dart');
    expect(src.contains('scan_not_supported'), isFalse,
        reason: '不允许再出现「不支持」占位');
    expect(src.contains('scan_from_image_hint'), isTrue);
    expect(src.contains('FilledButton.icon'), isTrue);
    expect(src.contains('_scanFromImage'), isTrue);
    expect(src.contains('QRCodeUtils.parseCodeFromFile'), isTrue);
    expect(src.contains('pickQrImagePath'), isTrue);
  });

  test('摄像头控制器仍只在移动平台创建', () {
    final src = read('lib/ui/qrcode/qrcode_fragment.dart');
    expect(src.contains('isQrScanSupported'), isTrue);
    expect(src.contains('Platform.isAndroid || Platform.isIOS'), isTrue);
  });

  test('两个扫码入口共用同一个全平台选图 helper', () {
    final helper = read('lib/ui/qrcode/qr_image_picker.dart');
    expect(helper.contains('ImagePicker()'), isTrue);
    expect(helper.contains('openFile('), isTrue);
    final activity = read('lib/ui/qrcode/qrcode_activity.dart');
    expect(activity.contains('pickQrImagePath()'), isTrue);
    expect(activity.contains('_pickImagePath'), isFalse,
        reason: '重复的私有选图实现应已删除');
  });

  test('8 语言文案：新引导齐全、旧占位清除', () {
    for (final name in [
      'zh.json',
      'zh_TW.json',
      'zh_HK.json',
      'en.json',
      'es.json',
      'pt.json',
      'vi.json',
      'ja.json',
    ]) {
      final map = jsonDecode(read('assets/i18n/$name')) as Map<String, dynamic>;
      expect(map.containsKey('scan_from_image_hint'), isTrue, reason: name);
      expect(map.containsKey('scan_not_supported'), isFalse, reason: name);
    }
  });
}
