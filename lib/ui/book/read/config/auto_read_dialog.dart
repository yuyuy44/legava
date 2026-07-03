import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legado_flutter/models/read_aloud.dart'; // readAloudProvider
import 'read_style_dialog.dart'; // ReadStyleDialog

/// 自动阅读对话框回调（对应原项目 AutoReadDialog.CallBack）
class AutoReadDialogCallBack {
  final VoidCallback? showMenuBar;
  final VoidCallback? openChapterList;
  final VoidCallback? autoPageStop;

  const AutoReadDialogCallBack({
    this.showMenuBar,
    this.openChapterList,
    this.autoPageStop,
  });
}

/// 自动阅读对话框 - 对应原 Android 项目的 AutoReadDialog.kt
class AutoReadDialog extends ConsumerStatefulWidget {
  final AutoReadDialogCallBack? callBack;

  const AutoReadDialog({super.key, this.callBack});

  @override
  ConsumerState<AutoReadDialog> createState() => _AutoReadDialogState();
}

class _AutoReadDialogState extends ConsumerState<AutoReadDialog> {
  late int _autoReadSpeed;

  @override
  void initState() {
    super.initState();
    _autoReadSpeed = ReadBookConfig.instance.autoReadSpeed;
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor =
        isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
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
                      '自动阅读',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: Icon(Icons.close, color: textColor, size: 20),
                      onPressed: () => Navigator.pop(context),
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
                      // 自动阅读速度控制（秒/页）
                      Slider(
                        value: _autoReadSpeed.toDouble(),
                        min: 1.0,
                        max: 60.0,
                        divisions: 59,
                        label: '$_autoReadSpeed秒',
                        onChanged: (value) {
                          setState(() => _autoReadSpeed = value.toInt());
                          ReadBookConfig.instance.autoReadSpeed =
                              _autoReadSpeed;
                        },
                        onChangeEnd: (value) {
                          // 对应原项目 onStopTrackingTouch -> upTtsSpeechRate()
                          _upTtsSpeechRate();
                        },
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text('翻页间隔: $_autoReadSpeed秒/页'),
                      ),
                      const SizedBox(height: 8),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          '提示：启动自动阅读后，将按设定间隔自动翻页',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            // 设置按钮（对应原项目 llSetting，点击打开翻页动画配置 ReadStyleDialog）
                            TextButton(
                              onPressed: _openReadStyleDialog,
                              child: const Text('设置'),
                            ),
                            if (widget.callBack?.openChapterList != null)
                              TextButton(
                                onPressed:
                                    widget.callBack!.openChapterList,
                                child: const Text('目录'),
                              ),
                            if (widget.callBack?.showMenuBar != null)
                              TextButton(
                                onPressed: () {
                                  widget.callBack!.showMenuBar!();
                                  Navigator.pop(context);
                                },
                                child: const Text('菜单'),
                              ),
                            if (widget.callBack?.autoPageStop != null)
                              TextButton(
                                onPressed: () {
                                  widget.callBack!.autoPageStop!();
                                  Navigator.pop(context);
                                },
                                child: const Text('停止'),
                              ),
                            ElevatedButton(
                              onPressed: () {
                                ReadBookConfig.instance.autoReadSpeed =
                                    _autoReadSpeed;
                                final navigator = Navigator.of(context);
                                ReadBookConfig.instance.save().then((_) {
                                  if (!mounted) return;
                                  navigator.pop(_autoReadSpeed);
                                });
                              },
                              child: const Text('确定'),
                            ),
                          ],
                        ),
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
      ),
    );
  }

  /// 同步 TTS 语速（对应原项目 upTtsSpeechRate）
  ///
  /// 原项目逻辑：ReadAloud.upTtsSpeechRate(context)
  /// 如果正在朗读则暂停再恢复
  void _upTtsSpeechRate() {
    ref.read(readAloudProvider.notifier).upTtsSpeechRate();
  }

  /// 打开翻页动画配置（对应原项目 llSetting -> showPageAnimConfig）
  void _openReadStyleDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const ReadStyleDialog(),
    );
  }
}
