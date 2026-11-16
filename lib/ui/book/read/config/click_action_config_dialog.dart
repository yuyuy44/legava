import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'dart:async';

import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/utils/app_i18n.dart'; // AppI18n

/// 点击动作配置对话框 - 对应原 Android 项目的 ClickActionConfigDialog.kt
class ClickActionConfigDialog extends StatefulWidget {
  const ClickActionConfigDialog({super.key});

  @override
  State<ClickActionConfigDialog> createState() =>
      _ClickActionConfigDialogState();
}

class _ClickActionConfigDialogState extends State<ClickActionConfigDialog> {
  // 点击动作列表（对应原项目 Line 25-41）
  final Map<int, String> actions = {
    -1: 'action_none',
    0: 'action_show_menu',
    1: 'next_page',
    2: 'prev_page',
    3: 'next_chapter',
    4: 'previous_chapter',
    5: 'read_aloud_prev_paragraph',
    6: 'read_aloud_next_paragraph',
    7: 'bookmark_add',
    8: 'edit_content',
    9: 'action_toggle_replace',
    10: 'chapter_list',
    11: 'action_search_content',
    12: 'action_sync_progress',
    13: 'read_aloud_pause_resume',
  };

  late int _clickActionTL; // 左上
  late int _clickActionTC; // 中上
  late int _clickActionTR; // 右上
  late int _clickActionML; // 左中
  late int _clickActionMC; // 中间
  late int _clickActionMR; // 右中
  late int _clickActionBL; // 左下
  late int _clickActionBC; // 中下
  late int _clickActionBR; // 右下

  @override
  void initState() {
    super.initState();
    final config = AppConfig.instance;
    _clickActionTL = config.clickActionTL;
    _clickActionTC = config.clickActionTC;
    _clickActionTR = config.clickActionTR;
    _clickActionML = config.clickActionML;
    _clickActionMC = config.clickActionMC;
    _clickActionMR = config.clickActionMR;
    _clickActionBL = config.clickActionBL;
    _clickActionBC = config.clickActionBC;
    _clickActionBR = config.clickActionBR;
  }

  @override
  void dispose() {
    AppConfig.instance.detectClickArea();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final bgColor = isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);
    final textColor = isLight ? Colors.black87 : Colors.white70;

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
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
                        'click_action_config'.getString(context),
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
                // 3x3 网格布局
                Flexible(
                  child: GridView.count(
                    crossAxisCount: 3,
                    padding: const EdgeInsets.all(16),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    children: [
                      _buildClickZone(
                        'corner_top_left'.getString(context),
                        _clickActionTL,
                        (action) {
                          setState(() => _clickActionTL = action);
                          AppConfig.instance.clickActionTL = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_top_middle'.getString(context),
                        _clickActionTC,
                        (action) {
                          setState(() => _clickActionTC = action);
                          AppConfig.instance.clickActionTC = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_top_right'.getString(context),
                        _clickActionTR,
                        (action) {
                          setState(() => _clickActionTR = action);
                          AppConfig.instance.clickActionTR = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_middle_left'.getString(context),
                        _clickActionML,
                        (action) {
                          setState(() => _clickActionML = action);
                          AppConfig.instance.clickActionML = action;
                        },
                      ),
                      _buildClickZone(
                        'align_middle'.getString(context),
                        _clickActionMC,
                        (action) {
                          setState(() => _clickActionMC = action);
                          AppConfig.instance.clickActionMC = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_middle_right'.getString(context),
                        _clickActionMR,
                        (action) {
                          setState(() => _clickActionMR = action);
                          AppConfig.instance.clickActionMR = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_bottom_left'.getString(context),
                        _clickActionBL,
                        (action) {
                          setState(() => _clickActionBL = action);
                          AppConfig.instance.clickActionBL = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_bottom_middle'.getString(context),
                        _clickActionBC,
                        (action) {
                          setState(() => _clickActionBC = action);
                          AppConfig.instance.clickActionBC = action;
                        },
                      ),
                      _buildClickZone(
                        'corner_bottom_right'.getString(context),
                        _clickActionBR,
                        (action) {
                          setState(() => _clickActionBR = action);
                          AppConfig.instance.clickActionBR = action;
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildClickZone(String label, int action, Function(int) onTap) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    return GestureDetector(
      onTap: () => _showActionSelector(label, action, onTap),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: isLight
              ? Colors.white.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: isLight ? Colors.black87 : Colors.white70,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppI18n.t(actions[action] ?? 'action_none'),
              style: TextStyle(
                fontSize: 12,
                color: isLight ? Colors.blue : Colors.lightBlue,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showActionSelector(
    String label,
    int currentAction,
    Function(int) onSelect,
  ) {
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) {
          final isLight = Theme.of(context).brightness == Brightness.light;
          final bgColor = isLight
              ? const Color(0xFFEEEEEE)
              : const Color(0xFF2C2C2C);
          final textColor = isLight ? Colors.black87 : Colors.white70;

          return GestureDetector(
            // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
            onTap: () => Navigator.pop(context),
            behavior: HitTestBehavior.opaque,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Material(
                color: bgColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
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
                              I18nFmt.selectActionTitle(label),
                              style: TextStyle(
                                color: textColor,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              icon: Icon(
                                Icons.close,
                                color: textColor,
                                size: 20,
                              ),
                              onPressed: () => Navigator.pop(context),
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(),
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: actions.length,
                          itemBuilder: (context, index) {
                            final entry = actions.entries.elementAt(index);
                            final isSelected = entry.key == currentAction;
                            return ListTile(
                              leading: Icon(
                                isSelected
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: isSelected
                                    ? Theme.of(context).primaryColor
                                    : null,
                              ),
                              title: Text(AppI18n.t(entry.value)),
                              onTap: () {
                                Navigator.pop(context);
                                onSelect(entry.key);
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
