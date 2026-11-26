import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P1-B 书源登录脚本能力护栏（4 项）
void main() {
  test('登录 ViewModel 支持 autoTask 源', () {
    final src = File('lib/ui/login/source_login_view_model.dart')
        .readAsStringSync();
    expect(src.contains("case 'autoTask':"), isTrue);
    expect(src.contains('AutoTask.buildSource(task)'), isTrue);
  });

  test('定时任务单项菜单有登录入口', () {
    final src = File('lib/ui/auto_task/auto_task_manage_page.dart')
        .readAsStringSync();
    expect(src.contains("value: 'login'"), isTrue);
    expect(src.contains("case 'login':"), isTrue);
    expect(src.contains("sourceType: 'autoTask'"), isTrue);
  });

  test('音视频登录统一走 SourceLoginActivity 分派', () {
    for (final path in [
      'lib/ui/book/audio/audio_play_activity.dart',
      'lib/ui/video/video_player_activity.dart',
    ]) {
      final src = File(path).readAsStringSync();
      expect(src.contains('SourceLoginActivity('), isTrue, reason: '$path 未分派');
      expect(
        src.contains('SourceLoginV2Dialog('),
        isFalse,
        reason: '$path 仍直接弹 V2Dialog',
      );
    }
  });

  test('v1 登录脚本注入 book/chapter 绑定', () {
    final src = File('lib/ui/login/source_login_dialog.dart')
        .readAsStringSync();
    const binds = 'var book = {}; var chapter = {};';
    expect(src.contains(binds), isTrue);
    // 至少在 UI 求值与动作执行两处都注入
    expect(src.split(binds).length - 1, greaterThanOrEqualTo(2));
  });

  test('动态 @js: loginUi 有求值入口', () {
    final dialog = File('lib/ui/login/source_login_dialog.dart')
        .readAsStringSync();
    expect(dialog.contains('_loadDynamicLoginUi('), isTrue);
    expect(dialog.contains('getLoginUiJs()'), isTrue);
    expect(dialog.contains('_dynamicRows ?? source.parseLoginUi()'), isTrue);

    final base = File('lib/data/entities/base_source.dart').readAsStringSync();
    expect(base.contains('List<RowUi>? parseLoginUiText('), isTrue);
  });
}
