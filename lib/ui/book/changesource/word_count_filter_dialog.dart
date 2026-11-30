import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/helpers/config/app_config.dart';

/// 换源字数过滤设置（对应上游 showChangeSourceWordCountFilter）
///
/// 三种模式：关闭 / 绝对区间 / 相对当前书百分比区间。
/// 全书换源与分段换源共用，确保菜单与过滤语义完全一致。
Future<bool> showChangeSourceWordCountFilter({
  required BuildContext context,
  required VoidCallback onChanged,
}) async {
  final config = AppConfig.instance;
  var mode = config.changeSourceWordCountFilterMode;
  final lowerController = TextEditingController(
    text: config.changeSourceWordCountFilterMin.toString(),
  );
  final upperController = TextEditingController(
    text: config.changeSourceWordCountFilterMax.toString(),
  );

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text('word_count_filter'.getString(ctx)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<int>(
              groupValue: mode,
              onChanged: (value) {
                if (value == null) return;
                setDialogState(() => mode = value);
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<int>(
                    value: 0,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('filter_off'.getString(ctx)),
                  ),
                  RadioListTile<int>(
                    value: 1,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('filter_absolute'.getString(ctx)),
                  ),
                  RadioListTile<int>(
                    value: 2,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('filter_relative'.getString(ctx)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: lowerController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: 'word_count_min'.getString(ctx),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: upperController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: 'word_count_max'.getString(ctx),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('confirm'.getString(ctx)),
          ),
        ],
      ),
    ),
  );

  if (result != true) {
    lowerController.dispose();
    upperController.dispose();
    return false;
  }

  config.changeSourceWordCountFilterMode = mode;
  config.changeSourceWordCountFilterMin =
      int.tryParse(lowerController.text.trim()) ?? 0;
  config.changeSourceWordCountFilterMax =
      int.tryParse(upperController.text.trim()) ?? 0;
  lowerController.dispose();
  upperController.dispose();
  if (mode != 0 && !config.changeSourceLoadWordCount) {
    config.changeSourceLoadWordCount = true;
  }
  onChanged();
  return true;
}
