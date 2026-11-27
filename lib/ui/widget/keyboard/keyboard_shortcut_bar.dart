/// 输入法上方快捷输入栏。
///
/// 使用 keyboard_actions 的自定义 footer 占满整行，按钮从左到右排列并可
/// 横向滚动；不放在 toolbarButtons 里，避免默认 Spacer 造成左侧空白和溢出。
/// 在所有平台显式启用：移动端显示在软键盘上方，Windows 显示在窗口底部。
library;

import 'package:material_ui/material_ui.dart';

import 'package:legava/data/entities/keyboard_assist.dart';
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

  /// 浏览器地址栏快捷栏
  static PreferredSizeWidget browserFooter(
    TextEditingController controller,
  ) {
    return _footer(
      browserAssists,
      (value) => insertIntoTextField(controller, value),
    );
  }

  /// 源规则编辑器快捷栏
  ///
  /// [assists] 来自原项目同款 KeyboardAssists 配置；为空时给出常用兜底项。
  static PreferredSizeWidget sourceEditorFooter(
    List<KeyboardAssist> assists,
    void Function(String value) insert,
  ) {
    final items = [...(assists.isEmpty ? _fallbackSourceAssists : assists)];
    // 上游默认数据只有 @css:；@js: 是本端规则编辑高频写法，固定提供。
    if (!items.any((item) => item.key == '@js:')) {
      items.insert(
        0,
        KeyboardAssist(key: '@js:', value: '@js:', serialNo: -1),
      );
    }
    return _footer(items, insert);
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
  ) {
    final items = [...assists]..sort((a, b) => a.serialNo.compareTo(b.serialNo));
    return _ShortcutBarFooter(items: items, insert: insert);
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
  const _ShortcutBarFooter({required this.items, required this.insert});

  final List<KeyboardAssist> items;
  final void Function(String value) insert;

  @override
  Size get preferredSize => const Size.fromHeight(44);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.colorScheme.surfaceContainerHighest,
      child: SizedBox(
        height: preferredSize.height,
        width: double.infinity,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final assist in items)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: SizedBox(
                    height: 32,
                    child: OutlinedButton(
                      onPressed: () => insert(assist.value),
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        assist.key,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ),
              IconButton(
                tooltip: AppI18n.t('ok'),
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.keyboard_hide),
                onPressed: () => FocusScope.of(context).unfocus(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
