import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/videoplayer/video_pip.dart';

/// 系统级浮窗（画中画）的 Dart 封装
///
/// 原生实现见 android/.../MainActivity.kt：
///   MethodChannel 'legava/pip'        → isSupported / isInPip / enter{width,height}
///   EventChannel  'legava/pip/events' → 进出画中画推送 bool
///
/// 通道缺失（iOS / 桌面 / 单测环境）时必须**静默降级**（返回 false），
/// 由页面退回页内小窗，而不是抛异常。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('legava/pip');
  const eventChannel = MethodChannel('legava/pip/events');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    VideoPip.resetForTest();
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(eventChannel, null);
  });

  test('通道不存在时 isSupported / enter 都返回 false（不抛异常）', () async {
    expect(await VideoPip.isSupported(), isFalse);
    expect(await VideoPip.enter(), isFalse);
    expect(await VideoPip.isInPip(), isFalse);
  });

  test('支持时 enter 会把宽高比传给原生', () async {
    Map<String, Object?>? received;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'isSupported':
          return true;
        case 'isInPip':
          return false;
        case 'enter':
          received = (call.arguments as Map).cast<String, Object?>();
          return true;
      }
      return null;
    });

    expect(await VideoPip.isSupported(), isTrue);
    final ok = await VideoPip.enter(width: 1600, height: 1000);
    expect(ok, isTrue);
    expect(received, {'width': 1600, 'height': 1000});
  });

  test('原生返回 false 时（系统拒绝）enter 返回 false', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'isSupported') return true;
      if (call.method == 'enter') return false;
      return null;
    });
    expect(await VideoPip.enter(), isFalse);
  });

  test('画中画状态流：原生推送 true/false', () async {
    messenger.setMockMethodCallHandler(eventChannel, (call) async => null);

    final events = <bool>[];
    final sub = VideoPip.stateStream.listen(events.add);
    addTearDown(sub.cancel);

    await messenger.handlePlatformMessage(
      'legava/pip/events',
      const StandardMethodCodec().encodeSuccessEnvelope(true),
      (_) {},
    );
    await messenger.handlePlatformMessage(
      'legava/pip/events',
      const StandardMethodCodec().encodeSuccessEnvelope(false),
      (_) {},
    );
    await Future<void>.delayed(Duration.zero);

    expect(events, [true, false]);
  });
}
