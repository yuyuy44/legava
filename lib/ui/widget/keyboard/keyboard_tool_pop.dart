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

import 'package:flutter/material.dart';
// TODO: 导入 Riverpod 和数据库
// import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:legado_flutter/data/app_db.dart';
// import 'package:legado_flutter/data/entities/keyboard_assist.dart';

import 'keyboard_assists_config.dart';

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
  final FocusNode focusNode;

  /// 回调接口
  final KeyboardToolCallback callback;

  /// 初始内边距
  final double initialPadding;

  const KeyboardToolPop({
    super.key,
    required this.focusNode,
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

  @override
  void initState() {
    super.initState();
    _loadData();

    // 监听键盘显示/隐藏（对齐原项目 Line 71-91）
    widget.focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocusChange);
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {
      _isKeyboardVisible = widget.focusNode.hasFocus;
    });
  }

  /// 加载数据（对齐原项目 Line 106-114）
  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    // TODO: 从数据库加载 type=0 的辅助按键
    // scope.launch {
    //   appDb.keyboardAssistsDao.flowByType(0).catch {
    //     AppLog.put("键盘帮助浮窗获取数据失败\n${it.localizedMessage}", it)
    //   }.flowOn(IO).collect {
    //     adapter.setItems(it)
    //   }
    // }

    await Future.delayed(const Duration(milliseconds: 300));
    setState(() {
      _assists = [
        KeyboardAssist(key: '@js:', value: '@js:'),
        KeyboardAssist(key: '@css:', value: '@css:'),
        KeyboardAssist(key: '@json:', value: '@json:'),
        KeyboardAssist(key: '||', value: '||'),
        KeyboardAssist(key: '&&', value: '&&'),
      ];
      _isLoading = false;
    });
  }

  /// 显示帮助菜单（对齐原项目 Line 116-127）
  void _showHelpMenu() {
    final actions = widget.callback.helpActions();

    showModalBottomSheet(
      context: context,
      builder: (context) => ListView(
        children: [
          ListTile(
            title: const Text('辅助按键配置'),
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
    );
  }

  /// 显示配置对话框（对齐原项目 Line 129-131）
  void _showConfigDialog() {
    showDialog(
      context: context,
      builder: (context) => const KeyboardAssistsConfig(),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isKeyboardVisible || _isLoading) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      color: Theme.of(context).cardColor,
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
                    color: Theme.of(
                      context,
                    ).primaryColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('❓', style: TextStyle(fontSize: 16)),
                ),
              ),
            ),

            // 辅助按键列表（对齐原项目 Line 133-160）
            ..._assists.map(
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
                      color: Theme.of(
                        context,
                      ).primaryColor.withValues(alpha: 0.1),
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
    );
  }
}
