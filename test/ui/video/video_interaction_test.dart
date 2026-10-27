import 'package:flutter/services.dart' show DeviceOrientation;
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/video/video_interaction.dart';

/// 视频页纯计算逻辑
///
/// - 亮度 / 音量手势映射（左半屏亮度、右半屏音量，共用同一套灵敏度）
/// - 竖屏视频判定 + 全屏方向（对应上游 `VideoPlay.isPortraitVideo`）
void main() {
  group('VideoGestureMath.adjust', () {
    test('手指向上滑（deltaY<0）变大，向下滑变小', () {
      expect(VideoGestureMath.adjust(0.5, -150), closeTo(1.0, 1e-9));
      expect(VideoGestureMath.adjust(0.5, -75), closeTo(0.75, 1e-9));
      expect(VideoGestureMath.adjust(0.5, 75), closeTo(0.25, 1e-9));
      expect(VideoGestureMath.adjust(0.5, 150), closeTo(0.0, 1e-9));
    });

    test('结果钳制在 0~1（不会越界）', () {
      expect(VideoGestureMath.adjust(0.95, -1000), 1.0);
      expect(VideoGestureMath.adjust(0.05, 1000), 0.0);
      expect(VideoGestureMath.adjust(0.0, 500), 0.0);
      expect(VideoGestureMath.adjust(1.0, -500), 1.0);
    });

    test('灵敏度非法时保持原值', () {
      expect(VideoGestureMath.adjust(0.4, -100, sensitivity: 0), 0.4);
      expect(VideoGestureMath.adjust(0.4, -100, sensitivity: -1), 0.4);
    });

    test('百分比取整', () {
      expect(VideoGestureMath.percent(0.0), 0);
      expect(VideoGestureMath.percent(0.333), 33);
      expect(VideoGestureMath.percent(0.335), 34);
      expect(VideoGestureMath.percent(1.5), 100); // 越界钳制
    });
  });

  group('VideoDisplay.isPortrait', () {
    test('宽高比 < 1 视为竖屏视频', () {
      expect(VideoDisplay.isPortrait(9 / 16), isTrue);
      expect(VideoDisplay.isPortrait(3 / 4), isTrue);
    });

    test('横屏 / 正方形 / 未知都按横屏处理', () {
      expect(VideoDisplay.isPortrait(16 / 9), isFalse);
      expect(VideoDisplay.isPortrait(1.0), isFalse);
      expect(VideoDisplay.isPortrait(0), isFalse);
      expect(VideoDisplay.isPortrait(-1), isFalse);
    });
  });

  group('VideoDisplay.fullscreenOrientations', () {
    test('竖屏视频全屏保持竖屏（否则两侧全黑边）', () {
      expect(
        VideoDisplay.fullscreenOrientations(9 / 16),
        [DeviceOrientation.portraitUp],
      );
    });

    test('横屏视频全屏允许左右横屏', () {
      expect(
        VideoDisplay.fullscreenOrientations(16 / 9),
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight],
      );
    });
  });
}
