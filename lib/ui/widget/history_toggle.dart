library;

import 'package:material_ui/material_ui.dart';

import '../../helpers/config/app_config.dart';
import '../../utils/app_i18n.dart';

/// 搜索历史设置入口
///
/// 以设置按钮呈现，点击后分别控制「显示」与「记录」两个独立开关。
class HistoryToggle extends StatelessWidget {
  const HistoryToggle({super.key, this.onSettingsChanged});

  /// 设置弹窗关闭后回调（供调用方刷新本地显示状态）
  final VoidCallback? onSettingsChanged;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: const Icon(Icons.settings_outlined, size: 20),
      tooltip: AppI18n.t('search_history_settings'),
      onPressed: () => _showSettings(context),
    );
  }

  Future<void> _showSettings(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(AppI18n.t('search_history_settings')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: Text(AppI18n.t('show_search_history')),
                value: AppConfig.instance.showSearchHistory,
                onChanged: (value) {
                  AppConfig.instance.showSearchHistory = value;
                  setState(() {});
                },
              ),
              SwitchListTile(
                title: Text(AppI18n.t('record_search_history')),
                value: AppConfig.instance.recordSearchHistory,
                onChanged: (value) {
                  AppConfig.instance.recordSearchHistory = value;
                  setState(() {});
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(AppI18n.t('close')),
            ),
          ],
        ),
      ),
    );
    onSettingsChanged?.call();
  }
}
