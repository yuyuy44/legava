import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/view_models/audio_play.dart';

/// 跳过片头片尾 - 对应上游 `ui/book/audio/config/AudioSkipCredits.kt`
///
/// 两个作用域：全局默认（写 AppConfig）与本书（写 Book.ReadConfig）。
/// 上游用 SeekBar，这里用数字输入框——秒数是精确值，手输比拖条更好定位。
Future<void> showAudioSkipCreditsDialog(BuildContext context, WidgetRef ref) {
  final book = ref.read(audioPlayProvider).book;
  if (book == null) return Future<void>.value();
  return showDialog<void>(
    context: context,
    builder: (_) => AudioSkipCreditsDialog(book: book),
  );
}

/// 作用域单选项（RadioGroup 的子项，文案由父级传入 key）
class _ScopeTile extends StatelessWidget {
  const _ScopeTile({required this.value, required this.labelKey});

  final bool value;
  final String labelKey;

  @override
  Widget build(BuildContext context) {
    return RadioListTile<bool>(
      value: value,
      title: Text(labelKey.getString(context)),
      dense: true,
    );
  }
}

class AudioSkipCreditsDialog extends StatefulWidget {
  const AudioSkipCreditsDialog({super.key, required this.book});

  final Book book;

  @override
  State<AudioSkipCreditsDialog> createState() => _AudioSkipCreditsDialogState();
}

class _AudioSkipCreditsDialogState extends State<AudioSkipCreditsDialog> {
  late bool _useGlobal;
  late final TextEditingController _openController;
  late final TextEditingController _closeController;

  @override
  void initState() {
    super.initState();
    final config = widget.book.readConfig;
    _useGlobal = config?.useGlobalAudioSkip ?? true;
    _openController = TextEditingController(
      text: '${_useGlobal ? AppConfig.instance.audioSkipOpenCredits : (config?.openCredits ?? 0)}',
    );
    _closeController = TextEditingController(
      text: '${_useGlobal ? AppConfig.instance.audioSkipCloseCredits : (config?.closeCredits ?? 0)}',
    );
  }

  @override
  void dispose() {
    _openController.dispose();
    _closeController.dispose();
    super.dispose();
  }

  int _parse(TextEditingController controller) =>
      int.tryParse(controller.text.trim())?.clamp(0, 600) ?? 0;

  /// 切换作用域时把另一套值读进输入框（对齐上游 updateValues）
  void _switchScope(bool useGlobal) {
    final config = widget.book.readConfig;
    setState(() {
      _useGlobal = useGlobal;
      _openController.text = useGlobal
          ? '${AppConfig.instance.audioSkipOpenCredits}'
          : '${config?.openCredits ?? 0}';
      _closeController.text = useGlobal
          ? '${AppConfig.instance.audioSkipCloseCredits}'
          : '${config?.closeCredits ?? 0}';
    });
  }

  Future<void> _onConfirm() async {
    final open = _parse(_openController);
    final close = _parse(_closeController);
    if (_useGlobal) {
      AppConfig.instance.audioSkipOpenCredits = open;
      AppConfig.instance.audioSkipCloseCredits = close;
    }
    // 作用域与本书秒数都要落库：上游 onDismiss 里 savePreservingCustomCoverUrl
    final config = widget.book.config;
    config.useGlobalAudioSkip = _useGlobal;
    config.openCredits = open;
    config.closeCredits = close;
    try {
      await appDb.bookDao.updateBookDirect(widget.book);
    } catch (_) {
      // 保存失败不阻塞关闭；下次打开仍是旧值，可重试
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('skip_book_credits'.getString(context)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RadioGroup<bool>(
            groupValue: _useGlobal,
            onChanged: (value) => _switchScope(value ?? true),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ScopeTile(
                  value: true,
                  labelKey: 'audio_skip_scope_global',
                ),
                _ScopeTile(
                  value: false,
                  labelKey: 'audio_skip_scope_book',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _openController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'audio_skip_opening_seconds'.getString(context),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _closeController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'audio_skip_closing_seconds'.getString(context),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        FilledButton(
          onPressed: () => unawaited(_onConfirm()),
          child: Text('ok'.getString(context)),
        ),
      ],
    );
  }
}
