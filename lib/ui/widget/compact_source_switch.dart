import 'package:material_ui/material_ui.dart';

/// 列表项用的紧凑开关。
///
/// 上游 ThemeSwitch 是 `wrap_content`，实测约 50dp；Flutter M3 Switch 的
/// 布局宽度固定为 52 + padding，单纯 Transform.scale 只缩小绘制、不减少占位。
/// 这里用 FittedBox 同时缩放布局与绘制，把实际占位收到约 50dp。
class CompactSourceSwitch extends StatelessWidget {
  const CompactSourceSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 50,
      height: 36,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Switch(
          value: value,
          onChanged: onChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
    );
  }
}
