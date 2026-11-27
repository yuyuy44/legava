/// 输入法上方快捷输入栏。
///
/// 对齐原项目 KeyboardToolPop：快捷项横向滚动，并支持 1-5 行配置。
/// keyboard_actions footer 默认只在移动端显示；Windows 由调用方显式开启。
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'package:legava/data/entities/keyboard_assist.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:legava/utils/app_i18n.dart';

class KeyboardShortcutBar {
  const KeyboardShortcutBar._();

  /// 浏览器地址栏快捷输入（主流浏览器方案）
  static final List<KeyboardAssist> browserAssists = [
    KeyboardAssist(key: 'https://', value: 'https://', serialNo: 0),
    KeyboardAssist(key: 'www.', value: 'www.', serialNo: 1),
    KeyboardAssist(key: '.', value: '.', serialNo: 2),
    KeyboardAssist(key: '/', value: '/', serialNo: 3),
    KeyboardAssist(key: '.com', value: '.com', serialNo: 4),
    KeyboardAssist(key: '?', value: '?', serialNo: 5),
    KeyboardAssist(key: '=', value: '=', serialNo: 6),
    KeyboardAssist(key: '&', value: '&', serialNo: 7),
    KeyboardAssist(key: '#', value: '#', serialNo: 8),
    KeyboardAssist(key: ':', value: ':', serialNo: 9),
  ];

  /// 每个快捷项固定高度；行数配置直接决定工具栏高度。
  static const double itemHeight = 36;

  /// 浏览器地址栏快捷栏
  static PreferredSizeWidget browserFooter(
    TextEditingController controller,
    FocusNode focusNode,
  ) {
    return _footer(
      browserAssists,
      (value) => insertIntoTextField(controller, value),
      focusNode,
    );
  }

  /// 源规则编辑器快捷栏
  ///
  /// [assists] 来自原项目同款 KeyboardAssists 配置；为空时给出常用兜底项。
  static PreferredSizeWidget sourceEditorFooter(
    List<KeyboardAssist> assists,
    void Function(String value) insert,
    FocusNode focusNode,
  ) {
    return _footer(withRequiredSourceAssists(assists), insert, focusNode);
  }

  /// 原项目默认数据只有 @css:；@js: / ? 是本端高频写法，固定提供。
  static List<KeyboardAssist> withRequiredSourceAssists(
    List<KeyboardAssist> assists,
  ) {
    final items = [...(assists.isEmpty ? _fallbackSourceAssists : assists)];
    if (!items.any((item) => item.key == '@js:')) {
      items.add(KeyboardAssist(key: '@js:', value: '@js:', serialNo: -2));
    }
    if (!items.any((item) => item.key == '?')) {
      items.add(KeyboardAssist(key: '?', value: '?', serialNo: -1));
    }
    return items..sort((a, b) => a.serialNo.compareTo(b.serialNo));
  }

  static final List<KeyboardAssist> _fallbackSourceAssists = [
    KeyboardAssist(key: '@js:', value: '@js:', serialNo: 0),
    KeyboardAssist(key: '@css:', value: '@css:', serialNo: 1),
    KeyboardAssist(key: '<js>', value: '<js></js>', serialNo: 2),
    KeyboardAssist(key: '{{}}', value: '{{}}', serialNo: 3),
    KeyboardAssist(key: '@', value: '@', serialNo: 4),
    KeyboardAssist(key: r'$.', value: r'$.', serialNo: 5),
    KeyboardAssist(key: '//', value: '//', serialNo: 6),
    KeyboardAssist(key: '.', value: '.', serialNo: 7),
    KeyboardAssist(key: '/', value: '/', serialNo: 8),
  ];

  static PreferredSizeWidget _footer(
    List<KeyboardAssist> assists,
    void Function(String value) insert,
    FocusNode focusNode,
  ) {
    final items = [...assists]..sort((a, b) => a.serialNo.compareTo(b.serialNo));
    return _ShortcutBarFooter(
      items: items,
      insert: insert,
      focusNode: focusNode,
    );
  }

  /// 统一收起：通知旧式 KeyboardToolPop 立即隐藏，并精确失焦当前输入框。
  static void hideKeyboard(FocusNode focusNode) {
    AppConfig.instance.keyboardHideNotifier.value++;
    focusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  /// 构成横向滚动的多行网格：每列放 [rows] 个按钮，与原项目
  /// GridLayoutManager(horizontal, spanCount=rows) 行为一致。
  static Widget grid({
    required List<Widget> buttons,
    required void Function() onHide,
    bool showHideButton = true,
  }) {
    return ValueListenableBuilder<int>(
      valueListenable: AppConfig.instance.keyboardRowsNotifier,
      builder: (context, rows, _) {
        final chunked = <List<Widget>>[];
        for (var i = 0; i < buttons.length; i += rows) {
          chunked.add(
            buttons.sublist(i, math.min(i + rows, buttons.length)),
          );
        }
        return Row(
          children: [
            Expanded(
              child: SizedBox(
                height: itemHeight * rows,
                child: MouseWheelHorizontalScroll(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final column in chunked)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: column,
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (showHideButton)
              SizedBox(
                width: 40,
                height: itemHeight,
                child: IconButton(
                  tooltip: AppI18n.t('hide_keyboard'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.keyboard_hide, size: 20),
                  onPressed: onHide,
                ),
              ),
          ],
        );
      },
    );
  }

  /// 快捷项按钮
  static Widget button({
    required BuildContext context,
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: itemHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
      ),
    );
  }

  /// 在光标处插入文本，选中区会被替换。
  static void insertIntoTextField(
    TextEditingController controller,
    String value,
  ) {
    final selection = controller.selection;
    final start = selection.start < 0
        ? controller.text.length
        : selection.start;
    final end = selection.end < start ? start : selection.end;
    final next = controller.text.substring(0, start) +
        value +
        controller.text.substring(end);
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
  }
}

class _ShortcutBarFooter extends StatelessWidget implements PreferredSizeWidget {
  const _ShortcutBarFooter({
    required this.items,
    required this.insert,
    required this.focusNode,
  });

  final List<KeyboardAssist> items;
  final void Function(String value) insert;
  final FocusNode focusNode;

  @override
  Size get preferredSize => Size.fromHeight(
    KeyboardShortcutBar.itemHeight * AppConfig.instance.keyboardRows,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final buttons = [
      for (final assist in items)
        KeyboardShortcutBar.button(
          context: context,
          label: assist.key,
          onPressed: () => insert(assist.value),
        ),
    ];
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: KeyboardShortcutBar.grid(
            buttons: buttons,
            onHide: () => KeyboardShortcutBar.hideKeyboard(focusNode),
          ),
        ),
      ),
    );
  }
}
