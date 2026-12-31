import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/constants/event_bus.dart'; // EventBus / postEvent
import 'package:legava/helpers/config/app_config.dart'; // AppConfig

import 'dart:async';

// IntentHelp

import 'speak_engine_dialog.dart'; // SpeakEngineDialog

/// 朗读配置对话框 - 的 ReadAloudConfigDialog.kt
///
/// pref_config_aloud.xml 中的所有设置项：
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
  late String _systemSpeechPunctuation;
  late bool _streamReadAloudAudio;
  late bool _readAloudFollowManualPage;

  /// 首次朗读起始位置：true=句首（默认），false=页首
  /// AppConfig.readAloudStartAtSentence
  late bool _readAloudStartAtSentence;

  // ==================== 读 aloud 浮动控件设置（A#24） ====================

  /// 浮动控件是否可拖动
  late bool _controlsDrag;

  /// 浮动控件背景透明度（0~100）
  late int _controlsOpacity;

  /// 浮动控件是否自动隐藏
  late bool _controlsAutoHide;

  /// 浮动控件大小（48~72）
  late int _controlsSize;

  /// 浮动控件宽度（85~432）
  late int _controlsWidth;

  /// 浮动控件显示暂停按钮
  late bool _controlsPause;

  /// A#25：实时显示播放控件 / 回位操作条
  late bool _controlsRealtime;
  late bool _controlsPosition;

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
    _systemSpeechPunctuation = AppConfig.instance.systemSpeechPunctuation;
    _streamReadAloudAudio = AppConfig.instance.streamReadAloudAudio;
    _readAloudFollowManualPage = AppConfig.instance.readAloudFollowManualPage;
    _readAloudStartAtSentence = AppConfig.instance.readAloudStartAtSentence;

    // 读 aloud 浮动控件设置（A#24）
    _controlsDrag = AppConfig.instance.readAloudControlsDrag;
    _controlsOpacity = AppConfig.instance.readAloudControlsOpacity;
    _controlsAutoHide = AppConfig.instance.readAloudControlsAutoHide;
    _controlsSize = AppConfig.instance.readAloudControlsSize;
    _controlsWidth = AppConfig.instance.readAloudControlsWidth;
    _controlsPause = AppConfig.instance.readAloudControlsPause;
    _controlsRealtime = AppConfig.instance.readAloudControlsRealtime;
    _controlsPosition = AppConfig.instance.readAloudControlsPosition;
  }

  /// 获取 TTS 引擎摘要（speakEngineSummary）
  ///
  /// 复用 [speakEngineSummary]，与朗读面板引擎行保持同一口径。
  String get _speakEngineSummary => speakEngineSummary();

  /// 打开朗读引擎选择对话框（PreferKey.ttsEngine -> SpeakEngineDialog）
  void _openSpeakEngineDialog() {
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const SpeakEngineDialog(),
      ).then((_) {
        // 返回后刷新摘要
        if (mounted) setState(() {});
      }),
    );
  }

  /// 阈值选择（10..500，每页=100）
  Future<void> _showThresholdPicker(BuildContext context) async {
    var value = AppConfig.instance.readAloudControlsThreshold;
    final picked = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('read_aloud_controls_threshold'.getString(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(I18nFmt.readAloudControlsThresholdValue(value)),
              Slider(
                value: value.toDouble(),
                min: 10,
                max: 500,
                divisions: 49,
                label: '$value',
                onChanged: (next) => setDialogState(() => value = next.round()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, value),
              child: Text('ok'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {});
    AppConfig.instance.readAloudControlsThreshold = picked;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('read_aloud_config_title'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: Text('ignore_audio_focus_title'.getString(context)),
                subtitle: Text('ignore_audio_focus_summary'.getString(context)),
                value: _ignoreAudioFocus,
                onChanged: (value) {
                  setState(() => _ignoreAudioFocus = value);
                  AppConfig.instance.ignoreAudioFocus = value;
                },
              ),
              SwitchListTile(
                title: Text('pause_on_call_title'.getString(context)),
                subtitle: Text('pause_on_call_summary'.getString(context)),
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
                title: Text('keep_awake_title'.getString(context)),
                subtitle: Text('keep_awake_summary'.getString(context)),
                value: _wakeLock,
                onChanged: (value) {
                  setState(() => _wakeLock = value);
                  AppConfig.instance.readAloudWakeLock = value;
                },
              ),
              SwitchListTile(
                title: Text('sys_media_compat_title'.getString(context)),
                subtitle: Text('sys_media_compat_summary'.getString(context)),
                value: _systemMediaControlCompatibilityChange,
                onChanged: (value) {
                  setState(
                    () => _systemMediaControlCompatibilityChange = value,
                  );
                  AppConfig.instance.systemMediaControlCompatibilityChange =
                      value;
                },
              ),
              SwitchListTile(
                title: Text('media_button_prev_next_title'.getString(context)),
                subtitle: Text(
                  'media_button_prev_next_summary'.getString(context),
                ),
                value: _mediaButtonPerNext,
                onChanged: (value) {
                  setState(() => _mediaButtonPerNext = value);
                  AppConfig.instance.mediaButtonPerNext = value;
                },
              ),
              SwitchListTile(
                title: Text('read_aloud_by_page'.getString(context)),
                subtitle: Text(
                  'read_aloud_by_page_summary_alt'.getString(context),
                ),
                value: _readAloudByPage,
                onChanged: (value) {
                  setState(() => _readAloudByPage = value);
                  AppConfig.instance.readAloudByPage = value;
                  // 切换朗读方式后刷新媒体会话，让系统媒体按钮立即反映新状态
                  postEvent(EventBus.mediaButton, 0);
                },
              ),
              // 系统朗读断句（上游 pref_config_aloud.xml，按页朗读开启时强制 auto）
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('system_speech_punctuation'.getString(context)),
                    Text(
                      'system_speech_punctuation_summary'.getString(context),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    RadioGroup<String>(
                      groupValue: _readAloudByPage
                          ? 'auto'
                          : _systemSpeechPunctuation,
                      onChanged: (value) {
                        if (_readAloudByPage || value == null) return;
                        setState(() => _systemSpeechPunctuation = value);
                        AppConfig.instance.systemSpeechPunctuation = value;
                      },
                      child: Column(
                        children: [
                          for (final mode in const [
                            'auto',
                            'sentence',
                            'comma',
                            'paragraph',
                          ])
                            RadioListTile<String>(
                              title: Text(
                                'system_speech_punctuation_$mode'.getString(
                                  context,
                                ),
                              ),
                              value: mode,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // 手动翻页时跟随朗读（pref_config_aloud.xml 的
              // readAloudFollowManualPage，默认关闭）
              SwitchListTile(
                title: Text('read_aloud_follow_manual_page'.getString(context)),
                subtitle: Text(
                  'read_aloud_follow_manual_page_summary'.getString(context),
                ),
                value: _readAloudFollowManualPage,
                onChanged: (value) {
                  setState(() => _readAloudFollowManualPage = value);
                  AppConfig.instance.readAloudFollowManualPage = value;
                },
              ),
              SwitchListTile(
                title: Text('streaming_audio_title'.getString(context)),
                subtitle: Text('streaming_audio_summary'.getString(context)),
                value: _streamReadAloudAudio,
                onChanged: (value) {
                  setState(() => _streamReadAloudAudio = value);
                  AppConfig.instance.streamReadAloudAudio = value;
                  postEvent(EventBus.mediaButton, 0);
                },
              ),
              // 首次朗读起始位置（pref_config_aloud.xml 的
              // readAloudStart NameListPreference：页首 / 句首，默认句首）
              ListTile(
                title: Text('read_aloud_start'.getString(context)),
                subtitle: Text(
                  _readAloudStartAtSentence
                      ? 'read_aloud_start_sentence'.getString(context)
                      : 'read_aloud_start_page'.getString(context),
                ),
                onTap: () async {
                  // RadioGroup + RadioListTile（对齐仓内既有写法，
                  // 规避旧 groupValue/onChanged 弃用 API）
                  final selected = await showDialog<bool>(
                    context: context,
                    builder: (dialogContext) => StatefulBuilder(
                      builder: (dialogContext, setDialogState) {
                        var value = _readAloudStartAtSentence;
                        return AlertDialog(
                          title: Text(
                            'read_aloud_start'.getString(dialogContext),
                          ),
                          content: RadioGroup<bool>(
                            groupValue: value,
                            onChanged: (next) {
                              if (next == null) return;
                              setDialogState(() => value = next);
                              Navigator.pop(dialogContext, next);
                            },
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                RadioListTile<bool>(
                                  dense: true,
                                  value: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    'read_aloud_start_sentence'.getString(
                                      dialogContext,
                                    ),
                                  ),
                                ),
                                RadioListTile<bool>(
                                  dense: true,
                                  value: false,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    'read_aloud_start_page'.getString(
                                      dialogContext,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                  if (selected == null || !mounted) return;
                  setState(() => _readAloudStartAtSentence = selected);
                  AppConfig.instance.readAloudStartAtSentence = selected;
                },
              ),
              // TTS 引擎选择（pref_config_aloud.xml 中 appTtsEngine Preference）
              ListTile(
                title: Text('speak_engine'.getString(context)),
                subtitle: Text(_speakEngineSummary),
                onTap: _openSpeakEngineDialog,
              ),
              // 段落间隔静音（A#33）
              ListTile(
                title: Text('read_aloud_paragraph_interval'.getString(context)),
                subtitle: Text(
                  I18nFmt.readAloudParagraphIntervalValue(
                    AppConfig.instance.readAloudParagraphInterval,
                  ),
                ),
                onTap: () async {
                  final selected = await showDialog<int>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(
                        'read_aloud_paragraph_interval'.getString(
                          dialogContext,
                        ),
                      ),
                      content: SizedBox(
                        width: double.maxFinite,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Slider(
                              value: AppConfig
                                  .instance
                                  .readAloudParagraphInterval
                                  .toDouble(),
                              min: 0,
                              max: 5000,
                              divisions: 100,
                              label:
                                  '${AppConfig.instance.readAloudParagraphInterval} ms',
                              onChanged: (v) {
                                setState(() {
                                  AppConfig
                                      .instance
                                      .readAloudParagraphInterval = v
                                      .round();
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text('cancel'.getString(dialogContext)),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(dialogContext);
                          },
                          child: Text('confirm'.getString(dialogContext)),
                        ),
                      ],
                    ),
                  );
                  if (selected != null && mounted) {
                    setState(() {
                      AppConfig.instance.readAloudParagraphInterval = selected;
                    });
                  }
                },
              ),
              const Divider(),
              // ==================== 读 aloud 浮动控件设置（A#24） ====================
              Text(
                'read_aloud_controls_title'.getString(context),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              SwitchListTile(
                title: Text('read_aloud_controls_drag'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_drag_summary'.getString(context),
                ),
                value: _controlsDrag,
                onChanged: (value) {
                  setState(() => _controlsDrag = value);
                  AppConfig.instance.readAloudControlsDrag = value;
                },
              ),
              SwitchListTile(
                title: Text('read_aloud_controls_auto_hide'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_auto_hide_summary'.getString(context),
                ),
                value: _controlsAutoHide,
                onChanged: (value) {
                  setState(() => _controlsAutoHide = value);
                  AppConfig.instance.readAloudControlsAutoHide = value;
                },
              ),
              // 贴靠左右边缘（对应readAloudControlsDock）
              SwitchListTile(
                title: Text('read_aloud_controls_dock'.getString(context)),
                value: AppConfig.instance.readAloudControlsDock,
                onChanged: (value) {
                  setState(() {});
                  AppConfig.instance.readAloudControlsDock = value;
                },
              ),
              // 自动隐藏阈值（对应readAloudControlsThreshold，10..500，默认 100）
              ListTile(
                title: Text('read_aloud_controls_threshold'.getString(context)),
                subtitle: Text(
                  I18nFmt.readAloudControlsThresholdValue(
                    AppConfig.instance.readAloudControlsThreshold,
                  ),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.tune),
                  tooltip: 'read_aloud_controls_threshold'.getString(context),
                  onPressed: () => unawaited(_showThresholdPicker(context)),
                ),
              ),
              // 重新显示控件 / 恢复默认位置（对应reveal / reset）
              ListTile(
                title: Text('read_aloud_controls_reveal'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_reveal_summary'.getString(context),
                ),
                onTap: () {
                  postEvent(EventBus.readAloudControlsReveal, 0);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                title: Text('read_aloud_controls_reset'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_reset_summary'.getString(context),
                ),
                onTap: () {
                  postEvent(EventBus.readAloudControlsReveal, 1);
                  Navigator.pop(context);
                },
              ),
              // A#25：实时显示播放控件（总闸）
              SwitchListTile(
                title: Text('read_aloud_controls_realtime'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_realtime_summary'.getString(context),
                ),
                value: _controlsRealtime,
                onChanged: (value) {
                  setState(() => _controlsRealtime = value);
                  AppConfig.instance.readAloudControlsRealtime = value;
                },
              ),
              SwitchListTile(
                title: Text('read_aloud_controls_pause'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_pause_summary'.getString(context),
                ),
                value: _controlsPause,
                onChanged: (value) {
                  setState(() => _controlsPause = value);
                  AppConfig.instance.readAloudControlsPause = value;
                },
              ),
              // A#25：脱跟随后的回位操作条
              SwitchListTile(
                title: Text('read_aloud_controls_position'.getString(context)),
                subtitle: Text(
                  'read_aloud_controls_position_summary'.getString(context),
                ),
                value: _controlsPosition,
                onChanged: (value) {
                  setState(() => _controlsPosition = value);
                  AppConfig.instance.readAloudControlsPosition = value;
                },
              ),
              // 背景透明度滑块
              ListTile(
                title: Text('read_aloud_controls_opacity'.getString(context)),
                subtitle: Text(
                  I18nFmt.readAloudControlsOpacityValue(_controlsOpacity),
                ),
                onTap: () async {
                  final selected = await showDialog<int>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(
                        'read_aloud_controls_opacity'.getString(dialogContext),
                      ),
                      content: SizedBox(
                        width: double.maxFinite,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Slider(
                              value: _controlsOpacity.toDouble(),
                              min: 0,
                              max: 100,
                              divisions: 100,
                              label: '${_controlsOpacity.round()}%',
                              onChanged: (v) {
                                setState(() => _controlsOpacity = v.round());
                              },
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text('cancel'.getString(dialogContext)),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              AppConfig.instance.readAloudControlsOpacity =
                                  _controlsOpacity;
                            });
                            Navigator.pop(dialogContext);
                          },
                          child: Text('confirm'.getString(dialogContext)),
                        ),
                      ],
                    ),
                  );
                  if (selected != null && mounted) {
                    setState(() => _controlsOpacity = selected);
                    AppConfig.instance.readAloudControlsOpacity = selected;
                  }
                },
              ),
              // 浮动控件大小滑块
              ListTile(
                title: Text('read_aloud_controls_size'.getString(context)),
                subtitle: Text(
                  I18nFmt.readAloudControlsSizeValue(_controlsSize),
                ),
                onTap: () async {
                  final selected = await showDialog<int>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(
                        'read_aloud_controls_size'.getString(dialogContext),
                      ),
                      content: SizedBox(
                        width: double.maxFinite,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Slider(
                              value: _controlsSize.toDouble(),
                              min: 48,
                              max: 72,
                              divisions: 24,
                              label: '${_controlsSize.round()}',
                              onChanged: (v) {
                                setState(() => _controlsSize = v.round());
                              },
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text('cancel'.getString(dialogContext)),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              AppConfig.instance.readAloudControlsSize =
                                  _controlsSize;
                            });
                            Navigator.pop(dialogContext);
                          },
                          child: Text('confirm'.getString(dialogContext)),
                        ),
                      ],
                    ),
                  );
                  if (selected != null && mounted) {
                    setState(() => _controlsSize = selected);
                    AppConfig.instance.readAloudControlsSize = selected;
                  }
                },
              ),
              // 浮动控件宽度滑块
              ListTile(
                title: Text('read_aloud_controls_width'.getString(context)),
                subtitle: Text(
                  I18nFmt.readAloudControlsWidthValue(_controlsWidth),
                ),
                onTap: () async {
                  final selected = await showDialog<int>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(
                        'read_aloud_controls_width'.getString(dialogContext),
                      ),
                      content: SizedBox(
                        width: double.maxFinite,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Slider(
                              value: _controlsWidth.toDouble(),
                              min: 85,
                              max: 432,
                              divisions: 347,
                              label: '${_controlsWidth.round()}',
                              onChanged: (v) {
                                setState(() => _controlsWidth = v.round());
                              },
                            ),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: Text('cancel'.getString(dialogContext)),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              AppConfig.instance.readAloudControlsWidth =
                                  _controlsWidth;
                            });
                            Navigator.pop(dialogContext);
                          },
                          child: Text('confirm'.getString(dialogContext)),
                        ),
                      ],
                    ),
                  );
                  if (selected != null && mounted) {
                    setState(() => _controlsWidth = selected);
                    AppConfig.instance.readAloudControlsWidth = selected;
                  }
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        ElevatedButton(
          onPressed: () {
            // 保存朗读配置（Line 116-128）
            // 注意：AppConfig 自动保存，无需手动调用 save()
            final navigator = Navigator.of(context);
            if (!mounted) return;
            navigator.pop();
          },
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }
}
