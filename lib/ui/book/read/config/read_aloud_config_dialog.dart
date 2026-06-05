import 'package:flutter/material.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig

/// 朗读配置对话框 - 对应原 Android 项目的 ReadAloudConfigDialog.kt
///
/// 对齐原项目 pref_config_aloud.xml 中的所有设置项：
/// - ignoreAudioFocus - 忽略音频焦点
/// - pauseReadAloudWhilePhoneCalls - 来电暂停朗读
/// - readAloudWakeLock - 朗读唤醒锁
/// - systemMediaControlCompatibilityChange - 系统媒体控制兼容性
/// - mediaButtonPerNext - 媒体按钮上一曲下一曲
/// - readAloudByPage - 按页朗读
/// - streamReadAloudAudio - 流式朗读音频
class ReadAloudConfigDialog extends StatefulWidget {
  const ReadAloudConfigDialog({super.key});

  @override
  State<ReadAloudConfigDialog> createState() => _ReadAloudConfigDialogState();
}

class _ReadAloudConfigDialogState extends State<ReadAloudConfigDialog> {
  late bool _ignoreAudioFocus;
  late bool _pauseWhilePhoneCalls;
  late bool _wakeLock;
  late bool _systemMediaControlCompatibilityChange;
  late bool _mediaButtonPerNext;
  late bool _readAloudByPage;
  late bool _streamReadAloudAudio;

  @override
  void initState() {
    super.initState();
    _ignoreAudioFocus = AppConfig.instance.ignoreAudioFocus;
    _pauseWhilePhoneCalls = AppConfig.instance.pauseReadAloudWhilePhoneCalls;
    _wakeLock = AppConfig.instance.readAloudWakeLock;
    _systemMediaControlCompatibilityChange =
        AppConfig.instance.systemMediaControlCompatibilityChange;
    _mediaButtonPerNext = AppConfig.instance.mediaButtonPerNext;
    _readAloudByPage = AppConfig.instance.readAloudByPage;
    _streamReadAloudAudio = AppConfig.instance.streamReadAloudAudio;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('朗读配置'),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('忽略音频焦点'),
                subtitle: const Text('允许与其他应用同时播放音频'),
                value: _ignoreAudioFocus,
                onChanged: (value) {
                  setState(() => _ignoreAudioFocus = value);
                  AppConfig.instance.ignoreAudioFocus = value;
                },
              ),
              SwitchListTile(
                title: const Text('来电时暂停'),
                subtitle: const Text('来电时自动暂停朗读'),
                value: _pauseWhilePhoneCalls,
                onChanged: _ignoreAudioFocus
                    ? (value) {
                        setState(() => _pauseWhilePhoneCalls = value);
                        AppConfig.instance.pauseReadAloudWhilePhoneCalls =
                            value;
                      }
                    : null,
              ),
              SwitchListTile(
                title: const Text('保持唤醒'),
                subtitle: const Text('朗读时保持屏幕常亮'),
                value: _wakeLock,
                onChanged: (value) {
                  setState(() => _wakeLock = value);
                  AppConfig.instance.readAloudWakeLock = value;
                },
              ),
              SwitchListTile(
                title: const Text('系统媒体控制兼容性'),
                subtitle: const Text('修复Android 14锁屏无法显示播放控制'),
                value: _systemMediaControlCompatibilityChange,
                onChanged: (value) {
                  setState(
                      () => _systemMediaControlCompatibilityChange = value);
                  AppConfig.instance.systemMediaControlCompatibilityChange =
                      value;
                },
              ),
              SwitchListTile(
                title: const Text('媒体按钮上一曲下一曲'),
                subtitle: const Text('媒体按钮上一曲/下一曲切换章节'),
                value: _mediaButtonPerNext,
                onChanged: (value) {
                  setState(() => _mediaButtonPerNext = value);
                  AppConfig.instance.mediaButtonPerNext = value;
                },
              ),
              SwitchListTile(
                title: const Text('按页朗读'),
                subtitle: const Text('每次朗读一整页而非段落'),
                value: _readAloudByPage,
                onChanged: (value) {
                  setState(() => _readAloudByPage = value);
                  AppConfig.instance.readAloudByPage = value;
                },
              ),
              SwitchListTile(
                title: const Text('流式音频'),
                subtitle: const Text('使用流式播放减少延迟'),
                value: _streamReadAloudAudio,
                onChanged: (value) {
                  setState(() => _streamReadAloudAudio = value);
                  AppConfig.instance.streamReadAloudAudio = value;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // 保存朗读配置（对应原项目 Line 116-128）
            // 注意：AppConfig 自动保存，无需手动调用 save()
            final navigator = Navigator.of(context);
            if (!mounted) return;
            navigator.pop();
          },
          child: const Text('确定'),
        ),
      ],
    );
  }
}
