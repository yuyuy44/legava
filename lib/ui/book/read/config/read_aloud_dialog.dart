import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// import 'package:legado_flutter/constants/event_bus.dart'; // EventBus - 对应原项目 Line 13（待实现事件监听）
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/models/read_aloud.dart';
// import 'package:legado_flutter/models/read_book.dart'; // ReadBook - 对应原项目 Line 20（待实现章节切换）
import 'read_aloud_config_dialog.dart';

/// 朗读对话框 - 对应原 Android 项目的 ReadAloudDialog.kt
///
/// 提供朗读控制界面，包括播放控制、语速调节、定时关闭等功能
class ReadAloudDialog extends ConsumerStatefulWidget {
  const ReadAloudDialog({super.key});

  @override
  ConsumerState<ReadAloudDialog> createState() => _ReadAloudDialogState();
}

class _ReadAloudDialogState extends ConsumerState<ReadAloudDialog> {
  int _ttsSpeechRate = AppConfig.instance.ttsSpeechRate;
  int _ttsTimer = AppConfig.instance.ttsTimer;

  @override
  Widget build(BuildContext context) {
    final readAloudState = ref.watch(readAloudProvider);
    final isPlaying = readAloudState.isSpeaking;

    return AlertDialog(
      title: const Text('朗读控制'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 播放控制按钮（对应原项目 Line 110-112）
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                IconButton(
                  icon: const Icon(Icons.skip_previous),
                  onPressed: () async {
                    // 上一段落（对应原项目 Line 111）
                    await ref.read(readAloudProvider.notifier).prevParagraph();
                  },
                  iconSize: 32,
                  tooltip: '上一段',
                ),
                IconButton(
                  icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                  onPressed: () async {
                    // 播放/暂停（对应原项目 Line 110）
                    if (isPlaying) {
                      await ref.read(readAloudProvider.notifier).pause();
                    } else {
                      await ref.read(readAloudProvider.notifier).resume();
                    }
                  },
                  iconSize: 48,
                  tooltip: isPlaying ? '暂停' : '播放',
                ),
                IconButton(
                  icon: const Icon(Icons.skip_next),
                  onPressed: () async {
                    // 下一段落（对应原项目 Line 112）
                    await ref.read(readAloudProvider.notifier).nextParagraph();
                  },
                  iconSize: 32,
                  tooltip: '下一段',
                ),
              ],
            ),
            const Divider(),
            // 语速调节（对应原项目 Line 120-154）
            ListTile(
              title: const Text('语速调节'),
              subtitle: Slider(
                value: _ttsSpeechRate.toDouble(),
                min: 0,
                max: 20,
                divisions: 20,
                label: '${((_ttsSpeechRate + 5) / 10).toStringAsFixed(1)}x',
                onChanged: (value) {
                  setState(() => _ttsSpeechRate = value.toInt());
                  AppConfig.instance.ttsSpeechRate = _ttsSpeechRate;
                  // 调整语速（对应原项目 Line 151-153）
                  final rate = (_ttsSpeechRate + 5) / 10.0;
                  ref.read(readAloudProvider.notifier).adjustSpeechRate(rate);
                },
              ),
            ),
            // 定时关闭（对应原项目 Line 130-140）
            ListTile(
              title: const Text('定时关闭'),
              subtitle: DropdownButton<int>(
                value: _ttsTimer,
                items: [0, 5, 10, 15, 30, 60, 90, 180].map((minutes) {
                  return DropdownMenuItem(
                    value: minutes,
                    child: Text('$minutes 分钟'),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _ttsTimer = value);
                    AppConfig.instance.ttsTimer = _ttsTimer;
                    // 设置定时关闭（对应原项目 Line 130-140）
                    ref.read(readAloudProvider.notifier).setTimer(_ttsTimer);
                  }
                },
              ),
            ),
            // 设置按钮（对应原项目 Line 101-103）
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('朗读配置'),
              onTap: () {
                Navigator.pop(context);
                showDialog(
                  context: context,
                  builder: (context) => const ReadAloudConfigDialog(),
                );
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('关闭'),
        ),
      ],
    );
  }
}
