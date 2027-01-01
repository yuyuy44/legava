/// 键盘帮助浮窗 - 对应原项目的 KeyboardToolPop.kt (173行)
///
/// 功能：
/// - 监听软键盘显示/隐藏
/// - 显示辅助按键快捷按钮
/// - 点击按钮插入文本
/// - 支持帮助菜单
///
/// 注意：Flutter 没有 PopupWindow，使用 Overlay + TextField 焦点监听实现
library;

import 'dart:async'; // StreamSubscription

import 'package:material_ui/material_ui.dart';
import 'package:legava/constants/app_log.dart'; // AppLog
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/keyboard_assist.dart'; // KeyboardAssist
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/ui/widget/code/code_view.dart';
import 'package:legava/ui/widget/keyboard/keyboard_shortcut_bar.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';

import 'keyboard_assists_config.dart';

import 'package:flutter_localization/flutter_localization.dart';

/// 回调接口（对齐原项目 Line 162-170）
abstract class KeyboardToolCallback {
  /// 帮助动作列表
  List<KeyboardHelpAction> helpActions() => [];

  /// 帮助动作选择回调
  void onHelpActionSelect(String action);

  /// 发送文本回调
  void sendText(String text);
}

/// 帮助动作（对齐原项目 SelectItem）
class KeyboardHelpAction {
  final String label;
  final String value;

  const KeyboardHelpAction({required this.label, required this.value});
}

/// 键盘帮助浮窗组件
class KeyboardToolPop extends StatefulWidget {
  /// 目标 TextField（需要监听的输入框）
  ///
  /// 兼容旧调用；源编辑页的普通输入框很多，统一改为监听全局主焦点。
  final FocusNode? focusNode;

  /// 回调接口
  final KeyboardToolCallback callback;

  /// 初始内边距
  final double initialPadding;

  const KeyboardToolPop({
    super.key,
    this.focusNode,
    required this.callback,
    this.initialPadding = 0,
  });

  @override
  State<KeyboardToolPop> createState() => _KeyboardToolPopState();
}

class _KeyboardToolPopState extends State<KeyboardToolPop> {
  bool _isKeyboardVisible = false;
  List<KeyboardAssist> _assists = [];
  bool _isLoading = true;
  StreamSubscription<List<KeyboardAssist>>? _assistsSubscription;

  @override
  void initState() {
    super.initState();
    _loadData();

    // 监听键盘显示/隐藏（对齐原项目 Line 71-91）
    widget.focusNode?.addListener(_onFocusChange);
    FocusManager.instance.addListener(_onPrimaryFocusChange);
    AppConfig.instance.keyboardHideNotifier.addListener(_onKeyboardHide);
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChange);
    FocusManager.instance.removeListener(_onPrimaryFocusChange);
    AppConfig.instance.keyboardHideNotifier.removeListener(_onKeyboardHide);
    unawaited(_assistsSubscription?.cancel());
    super.dispose();
  }

  void _onFocusChange() {
    final node = widget.focusNode;
    if (node == null) return;
    setState(() {
      _isKeyboardVisible = node.hasFocus;
    });
  }

  /// 源编辑页同时存在普通 TextField 和 CodeView；无法给所有输入框共用
  /// 一个 FocusNode，因此跟随全局主焦点即可判断是否出现了文本输入焦点。
  void _onPrimaryFocusChange() {
    if (widget.focusNode != null) return;
    final node = FocusManager.instance.primaryFocus;
    // 点击工具条上的帮助/收起按钮时不要先把自己隐藏，否则 onPressed 可能丢失。
    final inToolBar =
        node?.context?.findAncestorWidgetOfExactType<KeyboardToolPop>() != null;
    if (inToolBar) return;
    // 只有文本输入框/代码编辑器获得焦点才显示；切换 Tab 到按钮后自动关闭。
    final focused = node != null && node.hasFocus && _isTextInputFocus(node);
    if (focused == _isKeyboardVisible) return;
    setState(() {
      _isKeyboardVisible = focused;
    });
  }

  bool _isTextInputFocus(FocusNode node) {
    final context = node.context;
    if (context == null) return false;
    final codeView = context.findAncestorWidgetOfExactType<CodeView>();
    if (codeView != null &&
        codeView.enableKeyboardShortcuts &&
        !codeView.disableEdit) {
      // 该 CodeView 自己挂了 footer，页面级工具条不再重复显示。
      return false;
    }
    return context.findAncestorWidgetOfExactType<EditableText>() != null ||
        context.findAncestorWidgetOfExactType<TextField>() != null ||
        context.findAncestorWidgetOfExactType<TextFormField>() != null ||
        codeView != null;
  }

  void _onKeyboardHide() {
    if (!_isKeyboardVisible || !mounted) return;
    setState(() => _isKeyboardVisible = false);
  }

  /// 加载数据（对齐原项目 Line 106-114）
  void _loadData() {
    setState(() {
      _isLoading = true;
    });

    try {
      // 从数据库监听 type=0 的辅助按键（对应原项目 Line 108-112）
      _assistsSubscription = appDb.keyboardAssistsDao
          .flowByType(0)
          .listen(
            (assists) {
              if (!mounted) return;

              setState(() {
                _assists = assists;
                _isLoading = false;
              });
            },
            onError: (e) {
              // 对齐原项目 Line 109: AppLog.put("键盘帮助浮窗获取数据失败\n${it.localizedMessage}", it)
              AppLog().put('键盘帮助浮窗获取数据失败\n$e', error: e);

              if (!mounted) return;

              setState(() {
                _isLoading = false;
              });
            },
          );
    } catch (e) {
      // 对齐原项目 Line 109: AppLog.put("键盘帮助浮窗获取数据失败\n${it.localizedMessage}", it)
      AppLog().put('键盘帮助浮窗获取数据失败\n$e', error: e);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  void _hide() {
    AppConfig.instance.keyboardHideNotifier.value++;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!mounted) return;
    setState(() => _isKeyboardVisible = false);
  }

  /// 显示帮助菜单（对齐原项目 Line 116-127）
  void _showHelpMenu() {
    final actions = widget.callback.helpActions();

    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => SafeArea(
          child: ListView(
            children: [
              ListTile(
                title: Text('assists_key_config'.getString(context)),
                onTap: () {
                  Navigator.of(context).pop();
                  _showConfigDialog();
                },
              ),
              ...actions.map(
                (action) => ListTile(
                  title: Text(action.label),
                  onTap: () {
                    Navigator.of(context).pop();
                    widget.callback.onHelpActionSelect(action.value);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 显示配置对话框（对齐原项目 Line 129-131）
  void _showConfigDialog() {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => const KeyboardAssistsConfig(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isKeyboardVisible || _isLoading) {
      return const SizedBox.shrink();
    }

    final assists = KeyboardShortcutBar.withRequiredSourceAssists(_assists);
    final buttons = [
      for (final assist in assists)
        KeyboardShortcutBar.button(
          context: context,
          label: assist.key,
          onPressed: () => widget.callback.sendText(assist.value),
        ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 4),
      color: Theme.of(context).cardColor,
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: KeyboardShortcutBar.itemHeight,
            child: IconButton(
              icon: const Icon(Icons.help_outline, size: 20),
              tooltip: 'assists_key_config'.getString(context),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              onPressed: _showHelpMenu,
            ),
          ),
          Expanded(
            child: MouseDragScroll(
              child: KeyboardShortcutBar.grid(
                buttons: buttons,
                onHide: _hide,
                showHideButton: false,
              ),
            ),
          ),
          SizedBox(
            width: 40,
            height: KeyboardShortcutBar.itemHeight,
            child: IconButton(
              icon: const Icon(Icons.keyboard_hide, size: 20),
              tooltip: 'hide_keyboard'.getString(context),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              onPressed: _hide,
            ),
          ),
        ],
      ),
    );
  }
}
