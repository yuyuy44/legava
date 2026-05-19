import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/models/audio_play.dart';
import 'package:legado_flutter/data/app_database.dart';
import '../changesource/change_book_source_dialog.dart'; // ChangeSourceDialog

/// 音频播放界面 - 对应原 Android 项目的 AudioPlayActivity
class AudioPlayActivity extends ConsumerWidget {
  final String bookUrl;

  const AudioPlayActivity({super.key, required this.bookUrl});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audioState = ref.watch(audioPlayProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(audioState.currentChapter?.title ?? '音频播放'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: '设置',
            onPressed: () {
              _showSettingsDialog(context, ref);
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'change_source':
                  _changeSource(context, ref);
                  break;
                case 'remove_from_bookshelf':
                  _removeFromBookshelf(context, ref);
                  break;
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem<String>(
                value: 'change_source',
                child: Row(
                  children: [
                    Icon(Icons.swap_horiz),
                    SizedBox(width: 8),
                    Text('换源'),
                  ],
                ),
              ),
              PopupMenuItem<String>(
                value: 'remove_from_bookshelf',
                child: Row(
                  children: [
                    Icon(Icons.delete),
                    SizedBox(width: 8),
                    Text('从书架移除'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // 封面
          Expanded(
            flex: 3,
            child: Center(
              child:
                  audioState.book != null &&
                      (audioState.book!.coverUrl?.isNotEmpty ?? false)
                  ? Image.network(
                      audioState.book!.coverUrl!,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Icon(Icons.music_note, size: 100);
                      },
                    )
                  : const Icon(Icons.music_note, size: 100),
            ),
          ),

          // 播放控制区域
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 章节标题
                  Text(
                    audioState.currentChapter?.title ?? '未知章节',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),

                  // 进度条（包含缓冲进度）（对应原项目 Line 293-295）
                  Stack(
                    children: [
                      Slider(
                        value: audioState.currentPosition,
                        max: audioState.duration > 0
                            ? audioState.duration
                            : 1.0,
                        onChanged: (value) {
                          ref.read(audioPlayProvider.notifier).seekTo(value);
                        },
                      ),
                      // 缓冲进度指示器
                      if (audioState.bufferProgress > 0)
                        Positioned.fill(
                          child: LinearProgressIndicator(
                            value: audioState.bufferProgress / 100.0,
                            backgroundColor: Colors.transparent,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white.withValues(alpha: 0.3),
                            ),
                          ),
                        ),
                    ],
                  ),

                  // 时间显示和定时倒计时（对应原项目 Line 301-304）
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(audioState.currentTimeFormatted),
                      Row(
                        children: [
                          if (audioState.timeMinute > 0)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: Text(
                                '${audioState.timeMinute}m',
                                style: TextStyle(
                                  color: Theme.of(context).primaryColor,
                                ),
                              ),
                            ),
                          Text(audioState.totalTimeFormatted),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // 播放控制按钮
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.skip_previous),
                        onPressed: () {
                          ref.read(audioPlayProvider.notifier).prev();
                        },
                      ),
                      IconButton(
                        icon: Icon(
                          audioState.isPlaying
                              ? Icons.pause_circle_filled
                              : Icons.play_circle_filled,
                          size: 64,
                        ),
                        onPressed: () {
                          if (audioState.isPlaying) {
                            ref.read(audioPlayProvider.notifier).pause();
                          } else {
                            ref.read(audioPlayProvider.notifier).play();
                          }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next),
                        onPressed: () {
                          ref.read(audioPlayProvider.notifier).next();
                        },
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // 功能按钮
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.timer),
                        tooltip: '定时关闭',
                        onPressed: () {
                          _showTimerDialog(context, ref);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.speed),
                        tooltip: '播放速度',
                        onPressed: () {
                          _showSpeedDialog(context, ref);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 从书架移除
  Future<void> _removeFromBookshelf(BuildContext context, WidgetRef ref) async {
    final audioState = ref.read(audioPlayProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认移除'),
        content: const Text('确定要从书架移除此书籍吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('移除'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final book = audioState.book;
      if (book != null) {
        await appDb.bookDao.deleteBook(book: book);
        if (context.mounted) {
          Navigator.pop(context); // 返回上一页
        }
      }
    }
  }

  /// 显示定时关闭对话框
  Future<void> _showTimerDialog(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(audioPlayProvider.notifier);
    final currentMinutes = notifier.timeMinute;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          var minutes = currentMinutes;
          return AlertDialog(
            title: const Text('定时关闭'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline),
                      onPressed: () {
                        setState(() {
                          if (minutes > 0) minutes--;
                        });
                      },
                    ),
                    Text(
                      '$minutes 分钟',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline),
                      onPressed: () {
                        setState(() {
                          minutes++;
                        });
                      },
                    ),
                  ],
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
                  notifier.setTimer(minutes);
                  Navigator.pop(context);
                },
                child: const Text('确定'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 显示速度选择对话框
  Future<void> _showSpeedDialog(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(audioPlayProvider.notifier);
    final audioState = ref.read(audioPlayProvider);
    final currentSpeed = audioState.speed;

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('播放速度'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () {
                    notifier.adjustSpeed(-0.1);
                    Navigator.pop(context);
                    _showSpeedDialog(context, ref); // 重新显示以更新速度
                  },
                ),
                Text(
                  currentSpeed.toStringAsFixed(1),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                IconButton(
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () {
                    notifier.adjustSpeed(0.1);
                    Navigator.pop(context);
                    _showSpeedDialog(context, ref); // 重新显示以更新速度
                  },
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 显示设置对话框
  Future<void> _showSettingsDialog(BuildContext context, WidgetRef ref) async {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('音频播放设置'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('• 使用 Wake Lock 保持屏幕常亮'),
            const Text('• 耳机拔出时自动暂停'),
            const Text('• 允许与其他应用同时播放'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }

  /// 换源（对应原项目 AudioPlayActivity.onCompatOptionsItemSelected Line 113）
  void _changeSource(BuildContext context, WidgetRef ref) {
    final audioState = ref.read(audioPlayProvider);

    if (audioState.book == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('书籍信息不存在')));
      return;
    }

    // 显示换源对话框（对应原项目 showDialogFragment(ChangeBookSourceDialog(it.name, it.author))）
    showDialog(
      context: context,
      builder: (context) => ChangeSourceDialog(currentBook: audioState.book!),
    );
  }
}
