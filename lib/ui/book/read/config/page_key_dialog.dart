import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter/services.dart';
import 'package:legava/helpers/config/app_config.dart'; // AppConfig

/// 翻页按键配置对话框 - 对应原 Android 项目的 PageKeyDialog.kt
class PageKeyDialog extends StatefulWidget {
  const PageKeyDialog({super.key});

  @override
  State<PageKeyDialog> createState() => _PageKeyDialogState();
}

class _PageKeyDialogState extends State<PageKeyDialog> {
  late bool _volumeKeyPage;
  late bool _volumeKeyPageOnPlay;
  late bool _keyPageOnLongPress;
  late bool _mouseWheelPage;
  late int _mouseWheelScrollSpeed;

  // 自定义按键码（对应原项目 etPrev / etNext）
  late TextEditingController _prevKeysController;
  late TextEditingController _nextKeysController;

  // 当前焦点（用于按键码捕获）
  FocusNode? _prevFocusNode;
  FocusNode? _nextFocusNode;

  @override
  void initState() {
    super.initState();
    final config = AppConfig.instance;
    _volumeKeyPage = config.volumeKeyPage;
    _volumeKeyPageOnPlay = config.volumeKeyPageOnPlay;
    _keyPageOnLongPress = config.keyPageOnLongPress;
    _mouseWheelPage = config.mouseWheelPage;
    _mouseWheelScrollSpeed = config.mouseWheelScrollSpeed;

    // 初始化按键码输入框（对应原项目 Line 30-31）
    _prevKeysController = TextEditingController(text: config.prevKeys ?? '');
    _nextKeysController = TextEditingController(text: config.nextKeys ?? '');

    // 初始化焦点节点
    _prevFocusNode = FocusNode();
    _nextFocusNode = FocusNode();

    // 监听硬件按键（对应原项目 onKeyDown Line 44-65）
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
  }

  /// 处理硬件按键事件（对应原项目 onKeyDown Line 44-65）
  bool _onKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;

    final keyCode = event.logicalKey.keyId;

    // 排除返回键和删除键（对应原项目 keyCode != KEYCODE_BACK && keyCode != KEYCODE_DEL）
    if (keyCode == LogicalKeyboardKey.backspace.keyId ||
        keyCode == LogicalKeyboardKey.escape.keyId) {
      return false;
    }

    if (_prevFocusNode?.hasFocus == true) {
      // 上一页按键输入框有焦点（对应原项目 etPrev.hasFocus()）
      final text = _prevKeysController.text;
      if (text.isEmpty || text.endsWith(',')) {
        _prevKeysController.text = '$text$keyCode';
      } else {
        _prevKeysController.text = '$text,$keyCode';
      }
      return true;
    } else if (_nextFocusNode?.hasFocus == true) {
      // 下一页按键输入框有焦点（对应原项目 etNext.hasFocus()）
      final text = _nextKeysController.text;
      if (text.isEmpty || text.endsWith(',')) {
        _nextKeysController.text = '$text$keyCode';
      } else {
        _nextKeysController.text = '$text,$keyCode';
      }
      return true;
    }

    return false;
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    _prevKeysController.dispose();
    _nextKeysController.dispose();
    _prevFocusNode?.dispose();
    _nextFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor = isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部标题栏
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                  child: Row(
                    children: [
                      Text(
                        'page_key_config'.getString(context),
                        style: TextStyle(
                          color: textColor,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: Icon(Icons.close, color: textColor, size: 20),
                        onPressed: () => Navigator.pop(context),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SwitchListTile(
                          title: Text('volume_key_page'.getString(context)),
                          subtitle: Text(
                            Platform.isIOS
                                ? 'volume_key_android_only'.getString(context)
                                : 'volume_key_page_summary'.getString(context),
                          ),
                          value: _volumeKeyPage,
                          onChanged: Platform.isIOS
                              ? null
                              : (value) {
                                  setState(() => _volumeKeyPage = value);
                                  AppConfig.instance.volumeKeyPage = value;
                                },
                        ),
                        SwitchListTile(
                          title: Text(
                            'volume_key_page_on_play'.getString(context),
                          ),
                          subtitle: Text(
                            Platform.isIOS
                                ? 'volume_key_android_only'.getString(context)
                                : 'volume_key_page_on_play_summary'
                                    .getString(context),
                          ),
                          value: _volumeKeyPageOnPlay,
                          onChanged: Platform.isIOS
                              ? null
                              : (value) {
                                  setState(() => _volumeKeyPageOnPlay = value);
                                  AppConfig.instance.volumeKeyPageOnPlay = value;
                                },
                        ),
                        SwitchListTile(
                          title: Text(
                            'key_long_press_page_title'.getString(context),
                          ),
                          subtitle: Text(
                            'key_long_press_page_summary'.getString(context),
                          ),
                          value: _keyPageOnLongPress,
                          onChanged: (value) {
                            setState(() => _keyPageOnLongPress = value);
                            AppConfig.instance.keyPageOnLongPress = value;
                          },
                        ),
                        SwitchListTile(
                          title: Text('mouse_wheel_page'.getString(context)),
                          subtitle: Text(
                            'mouse_wheel_page_summary'.getString(context),
                          ),
                          value: _mouseWheelPage,
                          onChanged: (value) {
                            setState(() => _mouseWheelPage = value);
                            AppConfig.instance.mouseWheelPage = value;
                          },
                        ),
                        // 滚轮速度（对应原项目 AppConfig.mouseWheelScrollSpeed）
                        // 仅滚动阅读模式生效：滚动距离 = 滚轮增量 × 速度/2
                        ListTile(
                          title: Text(
                            'mouse_wheel_scroll_speed'.getString(context),
                          ),
                          subtitle: Text(
                            'mouse_wheel_scroll_speed_summary'.getString(
                              context,
                            ),
                          ),
                          trailing: SizedBox(
                            width: 160,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Slider(
                                    value: _mouseWheelScrollSpeed.toDouble(),
                                    min: 10,
                                    max: 400,
                                    divisions: 39,
                                    onChanged: (value) {
                                      setState(
                                        () => _mouseWheelScrollSpeed = value
                                            .toInt(),
                                      );
                                      AppConfig.instance.mouseWheelScrollSpeed =
                                          _mouseWheelScrollSpeed;
                                    },
                                  ),
                                ),
                                SizedBox(
                                  width: 36,
                                  child: Text('$_mouseWheelScrollSpeed'),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // （已移除）「返回键退出」开关：该设置项在原项目并不存在，
                        // 且 Flutter 端从未有代码读取它，属能改但永不生效的空开关。
                        const Divider(),
                        // 上一页按键输入框（对应原项目 etPrev Line 30）
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: TextField(
                            controller: _prevKeysController,
                            focusNode: _prevFocusNode,
                            decoration: InputDecoration(
                              labelText: 'prev_page_key'.getString(context),
                              hintText: 'capture_key_hint'.getString(context),
                              border: const UnderlineInputBorder(),
                            ),
                          ),
                        ),
                        // 下一页按键输入框（对应原项目 etNext Line 31）
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: TextField(
                            controller: _nextKeysController,
                            focusNode: _nextFocusNode,
                            decoration: InputDecoration(
                              labelText: 'next_page_key'.getString(context),
                              hintText: 'capture_key_hint'.getString(context),
                              border: const UnderlineInputBorder(),
                            ),
                          ),
                        ),
                        // 重置和确定按钮（对应原项目 tvReset / tvOk Line 32-38）
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TextButton(
                                onPressed: () {
                                  // 重置按键码（对应原项目 tvReset.onClick Line 32-35）
                                  _prevKeysController.clear();
                                  _nextKeysController.clear();
                                },
                                child: Text('reset'.getString(context)),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: () {
                                  // 保存按键码并关闭（对应原项目 tvOk.setOnClickListener Line 36-39）
                                  AppConfig.instance.prevKeys =
                                      _prevKeysController.text;
                                  AppConfig.instance.nextKeys =
                                      _nextKeysController.text;
                                  Navigator.pop(context);
                                },
                                child: Text('confirm'.getString(context)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
