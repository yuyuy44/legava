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
import 'package:legava/ui/widget/code/code_view.dart';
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
  }

  @override
  void dispose() {
    widget.focusNode?.removeListener(_onFocusChange);
    FocusManager.instance.removeListener(_onPrimaryFocusChange);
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
    // CodeView 自己挂了 keyboard_actions 快捷栏，旧工具条不再重复显示。
    final inCodeView =
        node?.context?.findAncestorWidgetOfExactType<CodeView>() != null;
    final focused = node != null && node.hasFocus && !inCodeView;
    if (focused == _isKeyboardVisible) return;
    setState(() {
      _isKeyboardVisible = focused;
    });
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

  /// 显示帮助菜单（对齐原项目 Line 116-127）
  void _showHelpMenu() {
    final actions = widget.callback.helpActions();

    unawaited(
      showModalBottomSheet(
        context: context,
        builder: (context) => ListView(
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

    final assists = [..._assists];
    if (!assists.any((item) => item.key == '@js:')) {
      assists.insert(
        0,
        KeyboardAssist(key: '@js:', value: '@js:', serialNo: -1),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: Theme.of(context).cardColor,
      child: MouseDragScroll(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // 帮助按钮（对齐原项目 Line 95-102）
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  onTap: _showHelpMenu,
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('❓', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ),

              // 辅助按键列表（对齐原项目 Line 133-160）
              ...assists.map(
                (assist) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: InkWell(
                    onTap: () => widget.callback.sendText(assist.value),
                    borderRadius: BorderRadius.circular(20),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor
                            .withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        assist.key,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
