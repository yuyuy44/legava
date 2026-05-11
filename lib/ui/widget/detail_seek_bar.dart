/// 详细 SeekBar - 对应原项目的 DetailSeekBar.kt (92行)
///
/// 功能：
/// - 带加减按钮的 SeekBar
/// - 显示当前值和标题
/// - 支持值格式化
library;

import 'package:flutter/material.dart';

/// 详细 SeekBar（对齐原项目 Line 19-92）
class DetailSeekBar extends StatefulWidget {
  /// 标题
  final String title;

  /// 当前进度
  final int progress;

  /// 最大值
  final int max;

  /// 值格式化函数
  final String Function(int progress)? valueFormat;

  /// 值改变回调
  final ValueChanged<int>? onChanged;

  /// 是否底部背景模式
  final bool isBottomBackground;

  const DetailSeekBar({
    super.key,
    required this.title,
    required this.progress,
    this.max = 100,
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

  @override
  Widget build(BuildContext context) {
    final textColor = widget.isBottomBackground
        ? Colors.white
        : Theme.of(context).textTheme.bodyLarge?.color;

    return Row(
      children: [
        // 标题
        Expanded(
          child: Tooltip(
            message: widget.title,
            child: Text(
              widget.title,
              style: TextStyle(color: textColor),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),

        // 减号按钮（对齐原项目 Line 65-68）
        IconButton(
          icon: Icon(Icons.remove, color: textColor),
          onPressed: () {
            setState(() {
              _progress = (_progress - 1).clamp(0, widget.max);
            });
            widget.onChanged?.call(_progress);
          },
        ),

        // SeekBar（对齐原项目 Line 69）
        Expanded(
          flex: 3,
          child: Slider(
            value: _progress.toDouble(),
            min: 0,
            max: widget.max.toDouble(),
            onChanged: (value) {
              setState(() {
                _progress = value.toInt();
              });
            },
            onChangeEnd: (value) {
              widget.onChanged?.call(_progress);
            },
          ),
        ),

        // 加号按钮（对齐原项目 Line 61-64）
        IconButton(
          icon: Icon(Icons.add, color: textColor),
          onPressed: () {
            setState(() {
              _progress = (_progress + 1).clamp(0, widget.max);
            });
            widget.onChanged?.call(_progress);
          },
        ),

        // 当前值（对齐原项目 Line 72-78）
        SizedBox(
          width: 40,
          child: Text(
            widget.valueFormat?.call(_progress) ?? '$_progress',
            style: TextStyle(color: textColor),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
