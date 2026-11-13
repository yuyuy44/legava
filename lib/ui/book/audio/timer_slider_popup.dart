import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/view_models/audio_play.dart';
import 'package:legava/utils/app_i18n.dart';

import 'dart:async';

/// 定时关闭弹出窗口 - 对应原 Android 项目的 TimerSliderPopup
class TimerSliderPopup {
  final BuildContext context;
  final WidgetRef ref;

  TimerSliderPopup(this.context, this.ref);

  /// 显示定时关闭对话框
  void show() {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => _TimerSliderDialog(ref: ref),
      ),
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
      title: Text('timer_off'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Slider(
            value: _minutes,
            max: 120,
            divisions: 24,
            label: AppI18n.tFormat('minutes_arg', [_minutes.toInt()]),
            onChanged: (value) {
              setState(() {
                _minutes = value;
              });
            },
          ),
          Text(
            _minutes.toInt() == 0
                ? AppI18n.t('no_timer')
                : AppI18n.tFormat('close_after_minutes_arg', [
                    _minutes.toInt(),
                  ]),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        TextButton(
          onPressed: () {
            final notifier = widget.ref.read(audioPlayProvider.notifier);
            notifier.setTimer(_minutes.toInt());
            Navigator.pop(context);
          },
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }
}
