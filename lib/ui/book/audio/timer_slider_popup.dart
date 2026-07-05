import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/models/audio_play.dart';

/// 定时关闭弹出窗口 - 对应原 Android 项目的 TimerSliderPopup
class TimerSliderPopup {
  final BuildContext context;
  final WidgetRef ref;

  TimerSliderPopup(this.context, this.ref);

  /// 显示定时关闭对话框
  void show() {
    showDialog(
      context: context,
      builder: (context) => _TimerSliderDialog(ref: ref),
    );
  }
}

class _TimerSliderDialog extends StatefulWidget {
  final WidgetRef ref;

  const _TimerSliderDialog({required this.ref});

  @override
  State<_TimerSliderDialog> createState() => _TimerSliderDialogState();
}

class _TimerSliderDialogState extends State<_TimerSliderDialog> {
  double _minutes = 30.0;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('定时关闭'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Slider(
            value: _minutes,
            min: 0,
            max: 120,
            divisions: 24,
            label: '${_minutes.toInt()} 分钟',
            onChanged: (value) {
              setState(() {
                _minutes = value;
              });
            },
          ),
          Text(
            _minutes.toInt() == 0 ? '不定时' : '${_minutes.toInt()} 分钟后关闭',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () {
            final notifier = widget.ref.read(audioPlayProvider.notifier);
            notifier.setTimer(_minutes.toInt());
            Navigator.pop(context);
          },
          child: const Text('确认'),
        ),
      ],
    );
  }
}
