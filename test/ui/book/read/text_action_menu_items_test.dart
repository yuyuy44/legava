import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/text_select_menu_config.dart';
import 'package:legava/ui/book/read/text_action_menu.dart';

void main() {
  /// 折叠模式（默认）实际会出现的动作 = bar 项 + more 项
  List<TextAction> collapsedActions() {
    return [
      ...TextSelectMenuConfig.DEFAULT_BAR
          .map((k) => keyToAction[k])
          .whereType<TextAction>(),
      ...TextSelectMenuConfig.DEFAULT_MORE
          .map((k) => keyToAction[k])
          .whereType<TextAction>(),
    ];
  }

  /// 浮动条（bar）动作
  List<TextAction> barActions() {
    return TextSelectMenuConfig.DEFAULT_BAR
        .map((k) => keyToAction[k])
        .whereType<TextAction>()
        .toList();
  }

  test('折叠模式覆盖全部动作（不能有入口只存在于展开模式）', () {
    // 曾经的问题：高亮只加进了 allMenuItems，而折叠模式用的是
    // visibleMenuItems + moreMenuItems，导致标准配置下找不到划线入口。
    final collapsed = collapsedActions();
    for (final a in TextAction.values) {
      expect(collapsed.contains(a), isTrue, reason: '折叠模式下缺少入口: $a');
    }
  });

  test('展开模式覆盖全部动作', () {
    final all = allMenuItems.map((e) => e.action).toList();
    for (final a in TextAction.values) {
      expect(all.contains(a), isTrue, reason: '展开模式下缺少入口: $a');
    }
  });

  test('高亮在一级菜单（不必展开更多）', () {
    expect(
      barActions().any((e) => e == TextAction.highlight),
      isTrue,
      reason: '划线是常用操作，必须在一级菜单',
    );
  });

  test('浮动条不超过 5 个（一级菜单容量）', () {
    expect(barActions().length, lessThanOrEqualTo(5));
  });

  test('折叠模式里动作不重复', () {
    final collapsed = collapsedActions();
    expect(collapsed.toSet().length, collapsed.length);
  });

  test('顺序对应原项目 content_select_action.xml', () {
    // 替换 → 复制 → 书签 → 高亮 → 朗读 → 字典 → 搜索 → 浏览器 → 分享
    expect(
      allMenuItems.map((e) => e.action).toList(),
      [
        TextAction.replace,
        TextAction.copy,
        TextAction.bookmark,
        TextAction.highlight,
        TextAction.aloud,
        TextAction.dict,
        TextAction.searchContent,
        TextAction.browser,
        TextAction.share,
      ],
    );
  });
}
