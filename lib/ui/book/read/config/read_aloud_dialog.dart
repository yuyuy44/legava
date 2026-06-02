import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/models/read_aloud.dart';
import 'package:legado_flutter/models/read_book.dart';
import 'read_aloud_config_dialog.dart';

/// 朗读对话框回调（对应原项目 ReadAloudDialog.CallBack）
class ReadAloudDialogCallBack {
  final VoidCallback? showMenuBar;
  final VoidCallback? openChapterList;
  final VoidCallback? onClickReadAloud;
  final VoidCallback? finish;

  const ReadAloudDialogCallBack({
    this.showMenuBar,
    this.openChapterList,
    this.onClickReadAloud,
    this.finish,
  });
}

/// 朗读对话框 - 对应原 Android 项目的 ReadAloudDialog.kt
class ReadAloudDialog extends ConsumerStatefulWidget {
  final ReadAloudDialogCallBack? callBack;

  const ReadAloudDialog({super.key, this.callBack});

  @override
  ConsumerState<ReadAloudDialog> createState() => _ReadAloudDialogState();
}

class _ReadAloudDialogState extends ConsumerState<ReadAloudDialog> {
  late int _ttsSpeechRate;
  late int _ttsTimer;
  late bool _ttsFollowSys;
  late final List<void Function()> _disposeListeners;

  @override
  void initState() {
    super.initState();
    _ttsSpeechRate = AppConfig.instance.ttsSpeechRate;
    _ttsTimer = AppConfig.instance.ttsTimer;
    _ttsFollowSys = AppConfig.instance.ttsFollowSys;
    _disposeListeners = [
      observeEvent(EventBus.aloudState, (_) {
        if (mounted) setState(() {});
      }),
      observeEvent(EventBus.readAloudDs, (minute) {
        if (mounted && minute is int) {
          setState(() => _ttsTimer = minute);
        }
      }),
    ];
  }

  @override
  void dispose() {
    for (final cancel in _disposeListeners) {
      cancel();
    }
    super.dispose();
  }

  void _closeDialog() {
    if (mounted) Navigator.pop(context);
  }

  void _runCallback(VoidCallback? action) {
    if (action == null) return;
    _closeDialog();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final readAloudState = ref.watch(readAloudProvider);
    final isPlaying = readAloudState.isSpeaking;
    final speechRateEnabled = !_ttsFollowSys;
    final speechRateLabel = ((_ttsSpeechRate + 5) / 10).toStringAsFixed(1);

    return AlertDialog(
      title: const Text('朗读控制'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(readBookProvider.notifier)
                          .moveToPrevChapter(true, toLast: false);
                    },
                    child: const Text('上一章'),
                  ),
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(readBookProvider.notifier)
                          .moveToNextChapter(true);
                    },
                    child: const Text('下一章'),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  IconButton(
                    icon: const Icon(Icons.skip_previous),
                    onPressed: () =>
                        ref.read(readAloudProvider.notifier).prevParagraph(),
                    tooltip: '上一段',
                  ),
                  IconButton(
                    icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                    iconSize: 40,
                    onPressed: () {
                      final cb = widget.callBack?.onClickReadAloud;
                      if (cb != null) {
                        cb();
                        if (mounted) setState(() {});
                      } else if (isPlaying) {
                        ref.read(readAloudProvider.notifier).pause();
                      } else {
                        ref.read(readAloudProvider.notifier).resume();
                      }
                    },
                    tooltip: isPlaying ? '暂停' : '播放',
                  ),
                  IconButton(
                    icon: const Icon(Icons.skip_next),
                    onPressed: () =>
                        ref.read(readAloudProvider.notifier).nextParagraph(),
                    tooltip: '下一段',
                  ),
                  IconButton(
                    icon: const Icon(Icons.stop),
                    onPressed: () async {
                      final navigator = Navigator.of(context);
                      await ref.read(readAloudProvider.notifier).stop();
                      navigator.pop();
                    },
                    tooltip: '停止',
                  ),
                ],
              ),
              const Divider(),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('跟随系统语速'),
                value: _ttsFollowSys,
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _ttsFollowSys = value;
                    AppConfig.instance.ttsFollowSys = value;
                  });
                  ref.read(readAloudProvider.notifier).upTtsSpeechRate();
                },
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove),
                    onPressed: speechRateEnabled && _ttsSpeechRate > 0
                        ? () => _changeSpeechRate(_ttsSpeechRate - 1)
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        Text('语速 $speechRateLabel'),
                        Slider(
                          value: _ttsSpeechRate.toDouble(),
                          min: 0,
                          max: 20,
                          divisions: 20,
                          onChanged: speechRateEnabled
                              ? (v) => _changeSpeechRate(v.toInt())
                              : null,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    onPressed: speechRateEnabled && _ttsSpeechRate < 20
                        ? () => _changeSpeechRate(_ttsSpeechRate + 1)
                        : null,
                  ),
                ],
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('定时关闭（$_ttsTimer 分钟）'),
                subtitle: Slider(
                  value: _ttsTimer.toDouble(),
                  min: 0,
                  max: 180,
                  divisions: 180,
                  label: '$_ttsTimer 分钟',
                  onChanged: (value) {
                    final minute = value.toInt();
                    setState(() => _ttsTimer = minute);
                    AppConfig.instance.ttsTimer = minute;
                    ref.read(readAloudProvider.notifier).setTimer(minute);
                    postEvent(EventBus.readAloudDs, minute);
                  },
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.timer),
                  onPressed: _showTimerSelector,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.menu, size: 18),
                    label: const Text('菜单'),
                    onPressed: widget.callBack?.showMenuBar == null
                        ? null
                        : () => _runCallback(widget.callBack!.showMenuBar),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.list, size: 18),
                    label: const Text('目录'),
                    onPressed: widget.callBack?.openChapterList == null
                        ? null
                        : () => _runCallback(widget.callBack!.openChapterList),
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.settings, size: 18),
                    label: const Text('朗读配置'),
                    onPressed: () {
                      _closeDialog();
                      showDialog(
                        context: context,
                        builder: (_) => const ReadAloudConfigDialog(),
                      );
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.minimize, size: 18),
                    label: const Text('后台'),
                    onPressed: widget.callBack?.finish == null
                        ? _closeDialog
                        : () => _runCallback(widget.callBack!.finish),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _closeDialog, child: const Text('关闭')),
      ],
    );
  }

  void _changeSpeechRate(int value) {
    setState(() => _ttsSpeechRate = value);
    AppConfig.instance.ttsSpeechRate = value;
    ref.read(readAloudProvider.notifier).upTtsSpeechRate();
  }

  Future<void> _showTimerSelector() async {
    const times = [0, 5, 10, 15, 30, 60, 90, 180];
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('设定时间'),
        children: times
            .map(
              (m) => SimpleDialogOption(
                onPressed: () => Navigator.pop(dialogContext, m),
                child: Text('$m 分钟'),
              ),
            )
            .toList(),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _ttsTimer = selected);
    AppConfig.instance.ttsTimer = selected;
    ref.read(readAloudProvider.notifier).setTimer(selected);
    postEvent(EventBus.readAloudDs, selected);
  }
}
