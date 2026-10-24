import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/clipboard_helper.dart';

/// 剪贴板探测（iOS 上不应触发系统「允许粘贴」提示）
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  test('通道返回 true → hasText 为 true', () async {
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      // 平台侧返回 {value: bool}（见 Flutter Clipboard.hasStrings）
      if (call.method == 'Clipboard.hasStrings') return {'value': true};
      return null;
    });
    expect(await ClipboardHelper.hasText(), isTrue);
  });

  test('通道返回 false → hasText 为 false', () async {
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.hasStrings') return {'value': false};
      return null;
    });
    expect(await ClipboardHelper.hasText(), isFalse);
  });

  test('通道异常时按「没有内容」处理（不误弹提示）', () async {
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      throw PlatformException(code: 'channel-error', message: 'unavailable');
    });
    expect(await ClipboardHelper.hasText(), isFalse);
  });

  test('必须使用 Clipboard.hasStrings（不读取内容）', () async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      calls.add(call.method);
      return {'value': true};
    });
    await ClipboardHelper.hasText();
    expect(calls, contains('Clipboard.hasStrings'));
    // 绝不能退化成读取内容（那会触发 iOS 系统粘贴提示）
    expect(calls, isNot(contains('Clipboard.getData')));
  });
}
