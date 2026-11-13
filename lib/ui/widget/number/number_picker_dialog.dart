/// 数字选择器对话框 - 对应原项目的 NumberPickerDialog.kt (76行)
///
/// 功能：
/// - 显示数字选择器
/// - 支持设置最小/最大值
/// - 支持初始值
/// - 支持确认/取消回调
/// - 支持自定义按钮
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'dart:async';

/// 数字选择器对话框
class NumberPickerDialog {
  final BuildContext context;

  String? _title;
  int? _maxValue;
  int? _minValue;
  int? _value;
  VoidCallback? _customButtonAction;
  String? _customButtonText;

  NumberPickerDialog(this.context);

  /// 设置标题（对齐原项目 Line 22-25）
  NumberPickerDialog setTitle(String title) {
    _title = title;
    return this;
  }

  /// 设置最大值（对齐原项目 Line 27-30）
  NumberPickerDialog setMaxValue(int value) {
    _maxValue = value;
    return this;
  }

  /// 设置最小值（对齐原项目 Line 32-35）
  NumberPickerDialog setMinValue(int value) {
    _minValue = value;
    return this;
  }

  /// 设置初始值（对齐原项目 Line 37-40）
  NumberPickerDialog setValue(int value) {
    _value = value;
    return this;
  }

  /// 设置自定义按钮（对齐原项目 Line 42-51）
  NumberPickerDialog setCustomButton(String text, VoidCallback? listener) {
    _customButtonText = text;
    _customButtonAction = listener;
    return this;
  }

  /// 显示对话框（对齐原项目 Line 53-75）
  void show(void Function(int value)? callBack) {
    final minValue = _minValue ?? 0;
    final maxValue = _maxValue ?? 100;
    final initialValue = _value ?? minValue;

    // 确保初始值在范围内
    final clampedValue = initialValue.clamp(minValue, maxValue);

    // 通过 GlobalKey 持有选择器状态，供「确定」按钮读取当前值。
    //
    // 不能对 AlertDialog 的 context 使用 findAncestorStateOfType：
    // _NumberPickerWidget 位于 AlertDialog.content，是 dialog context 的**后代**，
    // 而 findAncestorStateOfType 只向上查找，必然返回 null，
    // 会导致点击「确定」时 callBack 不被调用。
    final pickerKey = GlobalKey<_NumberPickerWidgetState>();

    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: _title != null ? Text(_title!) : null,
          content: SizedBox(
            height: 200,
            child: _NumberPickerWidget(
              key: pickerKey,
              minValue: minValue,
              maxValue: maxValue,
              initialValue: clampedValue,
            ),
          ),
          actions: [
            // 自定义按钮（对齐原项目 Line 43-49）
            if (_customButtonText != null)
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _customButtonAction?.call();
                },
                child: Text(_customButtonText!),
              ),

            // 取消按钮（对齐原项目 Line 61）
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text('cancel'.getString(context)),
            ),

            // 确定按钮（对齐原项目 Line 54-60）
            TextButton(
              onPressed: () {
                // 通过 GlobalKey 读取选择器的当前值；若尚未挂载则退回钳制后的初始值
                final pickerState = pickerKey.currentState;
                callBack?.call(pickerState?.currentValue ?? clampedValue);
                Navigator.of(context).pop();
              },
              child: Text('sure'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 数字选择器组件（使用 CupertinoPicker）
class _NumberPickerWidget extends StatefulWidget {
  final int minValue;
  final int maxValue;
  final int initialValue;

  const _NumberPickerWidget({
    super.key,
    required this.minValue,
    required this.maxValue,
    required this.initialValue,
  });

  @override
  State<_NumberPickerWidget> createState() => _NumberPickerWidgetState();
}

class _NumberPickerWidgetState extends State<_NumberPickerWidget> {
  late FixedExtentScrollController _controller;
  late int currentValue;

  @override
  void initState() {
    super.initState();
    currentValue = widget.initialValue;
    _controller = FixedExtentScrollController(
      initialItem: widget.initialValue - widget.minValue,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPicker(
      scrollController: _controller,
      itemExtent: 40,
      onSelectedItemChanged: (index) {
        setState(() {
          currentValue = widget.minValue + index;
        });
      },
      children: List.generate(
        widget.maxValue - widget.minValue + 1,
        (index) => Center(
          child: Text(
            '${widget.minValue + index}',
            style: const TextStyle(fontSize: 20),
          ),
        ),
      ),
    );
  }
}
