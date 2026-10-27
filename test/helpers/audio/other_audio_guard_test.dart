import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/audio/other_audio_guard.dart';

/// 其它 App 音频检测（进入画中画前的提示依赖它）
///
/// - iOS：AVAudioSession.isOtherAudioPlaying（原生通道 legava/audio）
/// - Android：AudioManager.isMusicActive（复用 com.legava.flutter/platform）
/// - 桌面/通道缺失：false，不打扰用户也不阻塞流程
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('legava/audio');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    OtherAudioGuard.debugForceMobile = true;
    OtherAudioGuard.debugChannel = channel;
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    OtherAudioGuard.debugForceMobile = false;
    OtherAudioGuard.debugChannel = null;
  });

  test('原生返回 true：说明其它 App 正在放音频', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'isOtherAudioPlaying');
      return true;
    });

    expect(await OtherAudioGuard.isOtherAudioPlaying(), isTrue);
  });

  test('原生返回 false：没有其它音频', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => false);
    expect(await OtherAudioGuard.isOtherAudioPlaying(), isFalse);
  });

  test('通道缺失（旧版本/未实现）时返回 false，不抛异常', () async {
    expect(await OtherAudioGuard.isOtherAudioPlaying(), isFalse);
  });

  test('非移动端直接返回 false，不触碰通道', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      called = true;
      return true;
    });
    OtherAudioGuard.debugForceMobile = false;

    expect(await OtherAudioGuard.isOtherAudioPlaying(), isFalse);
    expect(called, isFalse);
  });
}
