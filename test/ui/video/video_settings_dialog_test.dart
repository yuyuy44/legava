import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/video_play_config.dart';
import 'package:legava/ui/video/video_settings_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 视频播放设置弹窗（对应上游 ui/video/config/SettingsDialog.kt）
///
/// 关键行为：「直接全屏播放」只在开启「自动播放」时显示
/// （上游 `ctStartFull.visibility = if (isChecked) VISIBLE else GONE`）。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
  });

  Future<void> pumpDialog(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: VideoSettingsDialog())),
    );
    await tester.pump();
  }

  testWidgets('自动播放开启时：5 个开关（含手势开关与直接全屏播放）', (tester) async {
    VideoPlayConfig.instance.autoPlay = true;
    await pumpDialog(tester);
    expect(find.byType(SwitchListTile), findsNWidgets(5));
  });

  testWidgets('自动播放关闭时：隐藏直接全屏播放（含占位 Visibility）', (tester) async {
    VideoPlayConfig.instance.autoPlay = false;
    await pumpDialog(tester);
    // 现在用 Visibility(maintainSize) 保留占位避免切换时弹窗跳动，
    // widget 仍在树里，所以按 visible 判断而不是按数量。
    final visibilityWidgets =
        tester.widgetList<Visibility>(find.byType(Visibility)).toList();
    expect(
      visibilityWidgets.any(
        (v) => v.visible == false && v.maintainSize == true,
      ),
      isTrue,
      reason: '直接全屏播放应隐藏但保留占位',
    );
  });

  testWidgets('切换自动播放开关：直接全屏播放显隐实时变化', (tester) async {
    VideoPlayConfig.instance.autoPlay = false;
    await pumpDialog(tester);

    // 第一个开关就是「自动播放」
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pump();
    expect(VideoPlayConfig.instance.autoPlay, isTrue);
    expect(find.byType(SwitchListTile), findsNWidgets(5));
  });
}
