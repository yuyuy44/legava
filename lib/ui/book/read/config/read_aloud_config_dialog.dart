import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'speak_engine_dialog.dart'; // SpeakEngineDialog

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

  /// 获取 TTS 引擎摘要（对应原项目 speakEngineSummary）
  String get _speakEngineSummary {
    final ttsEngine = AppConfig.instance.ttsEngine;
    if (ttsEngine.isEmpty || ttsEngine == 'system') {
      return '系统TTS';
    }
    // 如果是纯数字，则为 HTTP TTS 的 ID
    final id = int.tryParse(ttsEngine);
    if (id != null) {
      // 异步获取名称，先返回 ID
      return 'HTTP TTS #$id';
    }
    return ttsEngine;
  }

  /// 打开朗读引擎选择对话框（对应原项目 PreferKey.ttsEngine -> SpeakEngineDialog）
  void _openSpeakEngineDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const SpeakEngineDialog(),
    ).then((_) {
      // 返回后刷新摘要
      if (mounted) setState(() {});
    });
  }

  /// 打开系统 TTS 设置（对应原项目 sysTtsConfig -> IntentHelp.openTTSSetting）
  Future<void> _openSystemTtsSettings() async {
    if (Platform.isAndroid) {
      // 对应原项目 android.settings.TTS_SETTINGS
      // TODO: [url_launcher] 需实现通过 url_launcher 打开 android.settings.TTS_SETTINGS
      try {
        const platform = MethodChannel('android_intent');
        await platform.invokeMethod('openTtsSettings');
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('无法打开系统TTS设置: $e')),
          );
        }
      }
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('当前平台不支持系统TTS设置')),
        );
      }
    }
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
              // TTS 引擎选择（对应原项目 pref_config_aloud.xml 中 appTtsEngine Preference）
              ListTile(
                title: const Text('朗读引擎'),
                subtitle: Text(_speakEngineSummary),
                onTap: _openSpeakEngineDialog,
              ),
              // 系统 TTS 设置（对应原项目 pref_config_aloud.xml 中 sysTtsConfig Preference）
              ListTile(
                title: const Text('系统TTS设置'),
                subtitle: const Text('打开系统文字转语音设置'),
                onTap: _openSystemTtsSettings,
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
