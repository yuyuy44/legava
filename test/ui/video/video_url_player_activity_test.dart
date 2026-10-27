import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/video/video_url_player_activity.dart';

/// 直链播放页（对应上游 openVideoPlayer）
///
/// 只做「页面不崩 + 状态可见」的冒烟验证：
/// 播放器的实际初始化依赖平台插件，单测环境必然失败，
/// 这时页面必须显示错误而不是卡在加载或抛异常。
void main() {
  testWidgets('直链无效时显示错误、不卡在加载', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: VideoUrlPlayerActivity(
          url: 'not-a-real-video',
          title: '测试标题',
        ),
      ),
    );

    // 等待异步初始化（创建控制器 → 失败）
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('测试标题'), findsOneWidget);
    // 不能停在「一直转圈」
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
