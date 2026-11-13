import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_i18n.dart';

/// 睡眠定时对话框回调（对应原项目 SleepTimerDialog.CallBack）
typedef SleepTimerCallBack = void Function(int value);

/// 睡眠定时对话框 - 对应原 Android 项目的 SleepTimerDialog.kt
///
/// 布局对应 dialog_sleep_timer.xml：
/// - 分钟预设（15/30/45/60）| 章节预设（1/2/3/5）
/// - 「自定义」入口 + 输入框（分钟上限 180，章节上限 99）
/// - 「关闭」按钮（清除定时）
/// - 顶部状态行展示当前生效的定时（按章节优先于分钟）
///
/// 分钟与章节定时互斥：选择任一非零值即通过回调通知调用方，
/// 由调用方设置对应定时（服务端会清空另一者）。
class SleepTimerDialog extends StatefulWidget {
  /// 当前定时分钟数
  final int minute;

  /// 当前章节定时剩余数
  final int chapter;

  /// 选择分钟定时回调
  final SleepTimerCallBack? onMinute;

  /// 选择章节定时回调
  final SleepTimerCallBack? onChapter;

  const SleepTimerDialog({
    super.key,
    this.minute = 0,
    this.chapter = 0,
    this.onMinute,
    this.onChapter,
  });

  @override
  State<SleepTimerDialog> createState() => _SleepTimerDialogState();
}

class _SleepTimerDialogState extends State<SleepTimerDialog> {
  /// 分钟预设（对应原项目 TIME_PRESETS）
  static const List<int> _timePresets = [15, 30, 45, 60];

  /// 章节预设（对应原项目 CHAPTER_PRESETS）
  static const List<int> _chapterPresets = [1, 2, 3, 5];

  /// 分钟上限（对应原项目 MAX_MINUTES）
  static const int _maxMinutes = 180;

  /// 章节上限（对应原项目 MAX_CHAPTER_STOP_COUNT）
  static const int _maxChapter = 99;

  late int _minute;
  late int _chapter;

  /// 自定义输入是否处于章节模式（true= chapters，false= minutes）
  bool _chapterMode = false;

  /// 当前选中的预设（null 表示未选中任何预设，如自定义值或关闭状态）
  int? _selectedTime;
  int? _selectedChapter;

  final TextEditingController _customController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _minute = widget.minute.clamp(0, _maxMinutes);
    _chapter = widget.chapter.clamp(0, _maxChapter);
    _bindCurrentState();
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  /// 回填当前状态到预设选中态（对应原项目 bindCurrentState）
  void _bindCurrentState() {
    if (_chapter > 0) {
      _selectedChapter = _chapterPresets.contains(_chapter) ? _chapter : null;
      _selectedTime = null;
    } else if (_minute > 0) {
      _selectedTime = _timePresets.contains(_minute) ? _minute : null;
      _selectedChapter = null;
    } else {
      _selectedTime = null;
      _selectedChapter = null;
    }
  }

  void _applyMinute(int minute) {
    if (minute > 0) AppConfig.instance.sleepTimerPreferChapter = false;
    if (minute > 0) AppConfig.instance.lastSleepTimer = minute;
    widget.onMinute?.call(minute);
    Navigator.pop(context);
  }

  void _applyChapter(int chapter) {
    if (chapter > 0) AppConfig.instance.sleepTimerPreferChapter = true;
    if (chapter > 0) AppConfig.instance.lastSleepChapter = chapter;
    widget.onChapter?.call(chapter);
    Navigator.pop(context);
  }

  void _applyCustomInput() {
    final value = int.tryParse(_customController.text.trim());
    final max = _chapterMode ? _maxChapter : _maxMinutes;
    if (value == null || value < 1 || value > max) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.tFormat('sleep_timer_range_hint', [max])),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    if (_chapterMode) {
      _applyChapter(value);
    } else {
      _applyMinute(value);
    }
  }

  void _showCustomInput({required bool chapterMode}) {
    setState(() => _chapterMode = chapterMode);
    final prefValue = chapterMode
        ? AppConfig.instance.lastSleepChapter
        : AppConfig.instance.lastSleepTimer;
    final current = chapterMode ? _chapter : _minute;
    final initial = (prefValue > 0 ? prefValue : current).toString();
    _customController.text = initial;
    // 光标移到末尾（对应原项目 etCustom.setSelection(text.length)）
    _customController.selection = TextSelection(
      baseOffset: initial.length,
      extentOffset: initial.length,
    );
  }

  String _statusText() {
    if (_chapter > 0) {
      return AppI18n.tFormat('sleep_timer_chapters', [_chapter]);
    }
    if (_minute > 0) {
      return AppI18n.tFormat('sleep_timer_status_time', [_minute]);
    }
    return AppI18n.t('sleep_timer_status_none');
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('sleep_timer_title'.getString(context)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 当前状态行（对应原项目 tvStatus）
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _statusText(),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            // 分钟组（对应原项目 tv_time_p1..p4）
            Text('sleep_timer_by_time'.getString(context)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in _timePresets)
                  _PresetChip(
                    label: AppI18n.tFormat('sleep_timer_minute_short', [value]),
                    selected: _selectedTime == value,
                    onTap: () => _applyMinute(value),
                  ),
                _PresetChip(
                  label: 'sleep_timer_custom'.getString(context),
                  selected:
                      _selectedTime == null && _minute > 0 && _chapter == 0,
                  onTap: () => _showCustomInput(chapterMode: false),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // 章节组（对应原项目 tv_chapter_p1..p4）
            Text('sleep_timer_by_chapter'.getString(context)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in _chapterPresets)
                  _PresetChip(
                    label: AppI18n.tFormat('sleep_timer_chapter_short', [
                      value,
                    ]),
                    selected: _selectedChapter == value,
                    onTap: () => _applyChapter(value),
                  ),
                _PresetChip(
                  label: 'sleep_timer_custom'.getString(context),
                  selected: _selectedChapter == null && _chapter > 0,
                  onTap: () => _showCustomInput(chapterMode: true),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 自定义输入框（对应原项目 llCustomInput）
            TextField(
              controller: _customController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                isDense: true,
                hintText: _chapterMode
                    ? 'sleep_timer_chapter_hint'.getString(context)
                    : 'sleep_timer_minute_hint'.getString(context),
                suffixText: _chapterMode
                    ? AppI18n.t('sleep_timer_by_chapter')
                    : AppI18n.t('sleep_timer_by_time'),
              ),
              onSubmitted: (_) => _applyCustomInput(),
            ),
          ],
        ),
      ),
      actions: [
        // 关闭定时（对应原项目 ivOff）
        TextButton(
          onPressed: _chapter > 0
              ? () => _applyChapter(0)
              : () => _applyMinute(0),
          child: Text('sleep_timer_off'.getString(context)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('cancel'.getString(context)),
        ),
        ElevatedButton(
          onPressed: _applyCustomInput,
          child: Text('confirm'.getString(context)),
        ),
      ],
    );
  }
}

/// 预设胶囊（对应原项目 dialog_sleep_timer.xml 里的selector TextView）
class _PresetChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: theme.colorScheme.primaryContainer,
    );
  }
}
