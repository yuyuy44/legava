/// 详细 SeekBar - 对应原项目的 DetailSeekBar.kt (92行) + view_detail_seek_bar.xml
///
/// 功能：
/// - 带加减按钮的 SeekBar
/// - 显示当前值和标题
/// - 支持值格式化
/// - isBottomBackground 模式下使用 getPrimaryTextColor(isLight(bottomBackground))
library;

import 'package:flutter/material.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/utils/color_utils.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 详细 SeekBar（对齐原项目 DetailSeekBar.kt + view_detail_seek_bar.xml）
class DetailSeekBar extends StatefulWidget {
  /// 标题
  final String title;

  /// 当前进度
  final int progress;

  /// 最大值（对齐原项目 XML 中 max 默认 0；为避免 Slider 异常，运行时若 <=0 会被忽略）
  final int max;

  /// 值格式化函数
  final String Function(int progress)? valueFormat;

  /// 值改变回调（对齐原项目 onChanged：加减按钮点击 / onStopTrackingTouch 触发）
  final ValueChanged<int>? onChanged;

  /// 是否底部背景模式（对齐原项目 isBottomBackground）
  final bool isBottomBackground;

  const DetailSeekBar({
    super.key,
    required this.title,
    required this.progress,
    this.max = 0,
    this.valueFormat,
    this.onChanged,
    this.isBottomBackground = false,
  });

  @override
  State<DetailSeekBar> createState() => _DetailSeekBarState();
}

class _DetailSeekBarState extends State<DetailSeekBar> {
  late int _progress;

  @override
  void initState() {
    super.initState();
    _progress = widget.progress;
  }

  @override
  void didUpdateWidget(DetailSeekBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.progress != widget.progress) {
      _progress = widget.progress;
    }
  }

  /// 计算文本/图标颜色（对齐原项目 Line 53-60）
  /// 默认（非 isBottomBackground）：使用 XML 中的 @color/primaryText，由主题文本色近似
  /// isBottomBackground=true：getPrimaryTextColor(isColorLight(bottomBackground))
  Color _resolveTextColor(BuildContext context) {
    if (!widget.isBottomBackground) {
      return Theme.of(context).textTheme.bodyLarge?.color ??
          const Color(0xDE000000);
    }
    final bottomBg = Color(AppConfig.instance.isNightTheme
        ? AppConfig.instance.colorBottomBackgroundNight
        : AppConfig.instance.colorBottomBackground);
    return ColorUtils.getPrimaryTextColor(ColorUtils.isColorLight(bottomBg));
  }

  void _addProgress(int delta) {
    final max = widget.max > 0 ? widget.max : 0;
    final next = (_progress + delta).clamp(0, max);
    if (next == _progress) return;
    setState(() => _progress = next);
    widget.onChanged?.call(_progress);
  }

  @override
  Widget build(BuildContext context) {
    final textColor = _resolveTextColor(context);
    // 对齐原项目 XML: seekBar 高度 25dp
    const seekBarHeight = 25.0;
    // 对齐原项目 XML: 加减按钮 24dp x 24dp，无额外内边距
    const iconButtonSize = 24.0;

    return Row(
      // 对齐原项目 LinearLayout gravity=center
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // tv_seek_title: width=60dp, singleLine, textColor=primaryText
        SizedBox(
          width: 60,
          child: Tooltip(
            message: widget.title,
            child: Text(
              widget.title,
              style: TextStyle(color: textColor),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),

        // iv_seek_reduce: 24x24, src=ic_reduce, tint=primaryText
        SizedBox(
          width: iconButtonSize,
          height: iconButtonSize,
          child: IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: iconButtonSize,
              minHeight: iconButtonSize,
            ),
            icon: Icon(Icons.remove, color: textColor, size: iconButtonSize),
            onPressed: () => _addProgress(-1),
            tooltip: 'decrease'.getString(context),
          ),
        ),

        // seek_bar: width=0dp + weight=4, height=25dp
        Expanded(
          flex: 4,
          child: SizedBox(
            height: seekBarHeight,
            child: Slider(
              value: widget.max > 0
                  ? _progress.toDouble().clamp(0, widget.max.toDouble())
                  : 0.0,
              min: 0,
              max: (widget.max > 0 ? widget.max : 1).toDouble(),
              onChanged: (value) {
                setState(() => _progress = value.toInt());
              },
              onChangeEnd: (value) {
                widget.onChanged?.call(_progress);
              },
            ),
          ),
        ),

        // iv_seek_plus: 24x24, src=ic_add, tint=primaryText
        SizedBox(
          width: iconButtonSize,
          height: iconButtonSize,
          child: IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: iconButtonSize,
              minHeight: iconButtonSize,
            ),
            icon: Icon(Icons.add, color: textColor, size: iconButtonSize),
            onPressed: () => _addProgress(1),
            tooltip: 'increase'.getString(context),
          ),
        ),

        // tv_seek_value: width=60dp, gravity=right, singleLine, textColor=primaryText
        SizedBox(
          width: 60,
          child: Text(
            widget.valueFormat?.call(_progress) ?? '$_progress',
            style: TextStyle(color: textColor),
            textAlign: TextAlign.right,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
