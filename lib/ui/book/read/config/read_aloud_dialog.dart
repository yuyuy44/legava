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
  late bool _ttsFlowSys;
  late final List<void Function()> _disposeListeners;

  @override
  void initState() {
    super.initState();
    _ttsSpeechRate = AppConfig.instance.ttsSpeechRate;
    _ttsTimer = AppConfig.instance.ttsTimer;
    _ttsFlowSys = AppConfig.instance.ttsFlowSys;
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
    // 仅订阅 isSpeaking 字段，避免 paragraphIndex 等高频字段变化导致整对话框重建
    final isPlaying = ref.watch(
      readAloudProvider.select((s) => s.isSpeaking),
    );
    final speechRateEnabled = !_ttsFlowSys;
    final speechRateLabel = ((_ttsSpeechRate + 5) / 10).toStringAsFixed(1);
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor =
        isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(12)),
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
                      '朗读控制',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor, size: 20),
                      onPressed: _closeDialog,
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
                            onPressed: () => ref
                                .read(readAloudProvider.notifier)
                                .prevParagraph(),
                            tooltip: '上一段',
                          ),
                          IconButton(
                            icon: Icon(
                                isPlaying ? Icons.pause : Icons.play_arrow),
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
                            onPressed: () => ref
                                .read(readAloudProvider.notifier)
                                .nextParagraph(),
                            tooltip: '下一段',
                          ),
                          IconButton(
                            icon: const Icon(Icons.stop),
                            onPressed: () async {
                              final navigator = Navigator.of(context);
                              await ref
                                  .read(readAloudProvider.notifier)
                                  .stop();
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
                        value: _ttsFlowSys,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() {
                            _ttsFlowSys = value;
                            AppConfig.instance.ttsFlowSys = value;
                          });
                          ref
                              .read(readAloudProvider.notifier)
                              .upTtsSpeechRate();
                        },
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove),
                            onPressed: speechRateEnabled &&
                                    _ttsSpeechRate > 0
                                ? () =>
                                    _changeSpeechRate(_ttsSpeechRate - 1)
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
                                      ? (v) =>
                                          _changeSpeechRate(v.toInt())
                                      : null,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add),
                            onPressed: speechRateEnabled &&
                                    _ttsSpeechRate < 20
                                ? () =>
                                    _changeSpeechRate(_ttsSpeechRate + 1)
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
                            ref
                                .read(readAloudProvider.notifier)
                                .setTimer(minute);
                            postEvent(EventBus.readAloudDs, minute);
                          },
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.timer),
                          onPressed: _showTimerSelector,
                        ),
                      ),
                      Row(
                        children: [
                          _BottomButton(
                            icon: Icons.list,
                            label: '目录',
                            onPressed:
                                widget.callBack?.openChapterList == null
                                    ? null
                                    : () => _runCallback(
                                        widget.callBack!.openChapterList),
                          ),
                          _BottomButton(
                            icon: Icons.menu,
                            label: '菜单',
                            onPressed:
                                widget.callBack?.showMenuBar == null
                                    ? null
                                    : () => _runCallback(
                                        widget.callBack!.showMenuBar),
                          ),
                          _BottomButton(
                            icon: Icons.visibility_off,
                            label: '后台',
                            onPressed: widget.callBack?.finish == null
                                ? _closeDialog
                                : () =>
                                    _runCallback(widget.callBack!.finish),
                          ),
                          _BottomButton(
                            icon: Icons.settings,
                            label: '设置',
                            onPressed: () {
                              _closeDialog();
                              showModalBottomSheet(
                                context: context,
                                isScrollControlled: true,
                                backgroundColor: Colors.transparent,
                                builder: (_) =>
                                    const ReadAloudConfigDialog(),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _changeSpeechRate(int value) {
    setState(() => _ttsSpeechRate = value);
    AppConfig.instance.ttsSpeechRate = value;
    ref.read(readAloudProvider.notifier).upTtsSpeechRate();
  }

  Future<void> _showTimerSelector() async {
    const times = [0, 5, 10, 15, 30, 60, 90, 180];
    final selected = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (dialogContext) {
        final isLight =
            Theme.of(dialogContext).brightness == Brightness.light;
        final bgColor =
            isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
        final textColor =
            isLight ? Colors.black87 : Colors.white70;

        return Align(
          alignment: Alignment.bottomCenter,
          child: Material(
            color: bgColor,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(12)),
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
                          '设定时间',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: Icon(Icons.close,
                              color: textColor, size: 20),
                          onPressed: () => Navigator.pop(dialogContext),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ),
                  ...times.map(
                    (m) => ListTile(
                      title: Text('$m 分钟'),
                      onTap: () => Navigator.pop(dialogContext, m),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (selected == null || !mounted) return;
    setState(() => _ttsTimer = selected);
    AppConfig.instance.ttsTimer = selected;
    ref.read(readAloudProvider.notifier).setTimer(selected);
    postEvent(EventBus.readAloudDs, selected);
  }
}

/// 底部垂直图标+文字按钮，等宽排列，对应原项目 LinearLayout(vertical)
class _BottomButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const _BottomButton({
    required this.icon,
    required this.label,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final iconColor = isLight ? Colors.black54 : Colors.white60;

    return Expanded(
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(fontSize: 12, color: iconColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
