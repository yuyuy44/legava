library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';

String bottomBarHeightModeName(double value, BuildContext context) {
  if (value <= 0) return 'bottom_bar_height_auto'.getString(context);
  return "${'custom_label'.getString(context)} ${value.round()}";
}

/// 底部栏高度无极调节对话框（本端增强，返回设置值：<=0 自动，>0 自定义）
Future<double?> showBottomBarHeightDialog(BuildContext context) {
  return showDialog<double>(
    context: context,
    builder: (dialogContext) => _BottomBarHeightDialog(
      initial: AppConfig.instance.bottomBarHeightValue,
    ),
  );
}

/// 底部栏高度对话框：自动/自定义开关 + 滑块 + 精确输入
class _BottomBarHeightDialog extends StatefulWidget {
  const _BottomBarHeightDialog({required this.initial});

  final double initial;

  @override
  State<_BottomBarHeightDialog> createState() => _BottomBarHeightDialogState();
}

class _BottomBarHeightDialogState extends State<_BottomBarHeightDialog> {
  late bool _auto = widget.initial <= 0;
  late double _value = _auto ? 49 : widget.initial;

  @override
  Widget build(BuildContext context) {
    const min = AppConfig.minBottomBarHeight;
    const max = AppConfig.maxBottomBarHeight;
    return AlertDialog(
      title: Text('bottom_bar_height'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 自动 [开关] 自定义：左侧自动、右侧自定义
          Row(
            children: [
              Text(
                'bottom_bar_height_auto'.getString(context),
                style: TextStyle(
                  color: _auto
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
              Switch(
                value: !_auto,
                onChanged: (value) => setState(() {
                  _auto = !value;
                  // 自动档位值为 0，切到自定义时必须落到合法区间，
                  // 否则 Slider(value: 0) 会断言越界
                  if (value && (_value < min || _value > max)) {
                    _value = 49;
                  }
                }),
              ),
              Text(
                'custom_label'.getString(context),
                style: TextStyle(
                  color: !_auto
                      ? Theme.of(context).colorScheme.primary
                      : null,
                ),
              ),
            ],
          ),
          if (!_auto) ...[
            const SizedBox(height: 8),
            // 点击数值弹出输入框，可精确输入
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () => _editValue(context, min, max),
                child: Text(
                  '${_value.round()}',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ),
            Slider(
              // clamp 兜底：任何路径传入区间外的值都不让 Slider 断言崩溃
              value: _value.clamp(min, max),
              min: min,
              max: max,
              divisions: (max - min).round(),
              label: '${_value.round()}',
              onChanged: (value) => setState(() => _value = value),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          // DialogRoute<double>：自动档返回 0.0，不能用 int 0
          onPressed: () => Navigator.pop(context, _auto ? 0.0 : _value),
          child: Text('ok'.getString(context)),
        ),
      ],
    );
  }

  /// 精确输入：弹窗输入数值，确认后夹到 [min, max] 并回到主对话框
  Future<void> _editValue(BuildContext context, double min, double max) async {
    final controller = TextEditingController(text: '${_value.round()}');
    try {
      final entered = await showDialog<double>(
        context: context,
        builder: (editContext) => AlertDialog(
          title: Text('bottom_bar_height'.getString(editContext)),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'px'),
            onSubmitted: (_) =>
                Navigator.pop(editContext, double.tryParse(controller.text)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(editContext),
              child: Text('cancel'.getString(editContext)),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.pop(editContext, double.tryParse(controller.text)),
              child: Text('ok'.getString(editContext)),
            ),
          ],
        ),
      );
      if (entered != null && mounted) {
        setState(() => _value = entered.clamp(min, max));
      }
    } finally {
      controller.dispose();
    }
  }
}

/// 自定义 Hosts 编辑（对应上游 OtherConfigFragment.showCustomHostsDialog）
///
/// 上游用 `isJsonObject()` 校验：不是 JSON 对象就 removePref 清除配置。
/// 本端同样只接受 JSON 对象，并把结果立刻同步给 Rust 的进程级状态，

Future<double?> showBottomBarIconSizeDialog(BuildContext context) {
  var value = AppConfig.instance.bottomBarIconSize;
  return showDialog<double>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('bottom_bar_icon_size'.getString(context)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Slider(
              value: value,
              min: AppConfig.minBottomBarIconSize,
              max: AppConfig.maxBottomBarIconSize,
              divisions: (AppConfig.maxBottomBarIconSize -
                      AppConfig.minBottomBarIconSize)
                  .toInt(),
              label: value.toStringAsFixed(0),
              onChanged: (v) => setState(() => value = v),
            ),
            Text('${value.toStringAsFixed(0)} dp'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, value),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

