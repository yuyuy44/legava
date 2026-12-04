import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// iOS 真机换图标失败必须能给出可诊断原因，而不是笼统的「不支持」。
/// 同时锁住书源长按多选的区域分离与 detach 防护。
void main() {
  test('换图标失败时展示具体诊断原因', () {
    final help = File('lib/helpers/launcher_icon_help.dart').readAsStringSync();
    expect(help.contains('Future<String?> diagnoseSupport()'), isTrue);
    expect(help.contains('on MissingPluginException'), isTrue);
    expect(help.contains('CFBundleAlternateIcons'), isTrue);

    final dialog = File('lib/ui/config/theme_config_fragment_parts.dart')
        .readAsStringSync();
    expect(dialog.contains('diagnoseSupport()'), isTrue);
    // 失败分支：reason ?? 兜底文案，保证诊断结果优先展示
    expect(
      dialog.contains("reason ?? AppI18n.t('icon_change_failed')"),
      isTrue,
      reason: '失败分支应优先展示诊断原因',
    );
  });

  test('拖拽索引定位跳过已 detach 的 child', () {
    final helper = File('lib/ui/widget/recycler/drag_select_touch_helper.dart')
        .readAsStringSync();
    // 防护分散在三处：child 索引定位、sliver 清理、复合条件里的 child
    expect(helper.contains('if (child.hasSize && child.attached)'), isTrue);
    expect(helper.contains('!sliver.attached'), isTrue);
    expect(helper.contains('!child.hasSize || !child.attached'), isTrue);
  });
}
