/// 主题列表对话框 - 对应原 Android 项目的 ThemeListDialog.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';

import 'dart:convert';

import 'package:share_plus/share_plus.dart';
import 'package:legava/helpers/config/theme_config.dart' as theme_config_helper;
import 'package:legava/utils/app_i18n.dart';

/// 主题列表对话框
class ThemeListDialog extends ConsumerStatefulWidget {
  const ThemeListDialog({super.key});

  @override
  ConsumerState<ThemeListDialog> createState() => _ThemeListDialogState();
}

class _ThemeListDialogState extends ConsumerState<ThemeListDialog> {
  List<theme_config_helper.Config> _themeList = [];

  @override
  void initState() {
    super.initState();
    unawaited(_loadThemes());
  }

  /// 加载主题列表（对应原项目 Line 54-56）
  Future<void> _loadThemes() async {
    // 从 ThemeConfig.configList 加载主题配置列表
    setState(() {
      _themeList = List.from(theme_config_helper.ThemeConfig.configList);
    });
  }

  /// 导入主题（对应原项目 Line 60-68）
  Future<void> _importTheme() async {
    try {
      // 1. 获取剪贴板文本
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboardData == null || clipboardData.text == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(AppI18n.t('clipboard_empty'))));
        return;
      }

      // 2. 解析 JSON 并添加配置
      final success = theme_config_helper.ThemeConfig.addConfigFromJson(
        clipboardData.text!,
      );

      if (!mounted) return;

      if (success) {
        // 3. 刷新列表
        await _loadThemes();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('theme_import_success'))),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('format_invalid_add_failed'))),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(I18nFmt.importFailedArg(e))),
      );
    }
  }

  /// 删除主题（对应原项目 Line 73-81）
  // alert(R.string.delete, R.string.sure_del) { yesButton { ... }; noButton() }
  void _deleteTheme(int index) {
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('delete'.getString(dialogContext)),
          content: Text('confirm_delete'.getString(dialogContext)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('no'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () async {
                // 在 async 操作前捕获 Navigator
                final navigator = Navigator.of(dialogContext);

                // 删除主题配置
                theme_config_helper.ThemeConfig.delConfig(index);

                // 刷新列表
                await _loadThemes();

                if (!mounted) return;
                navigator.pop();
              },
              child: Text('yes'.getString(dialogContext)),
            ),
          ],
        ),
      ),
    );
  }

  /// 分享主题（对应原项目 Line 83-86）
  void _shareTheme(int index) {
    // 1. 将主题配置转换为 JSON
    final theme = theme_config_helper.ThemeConfig.configList[index];
    final json = jsonEncode(theme.toJson());

    // 2. 使用系统分享功能
    unawaited(SharePlus.instance.share(ShareParams(text: json)));
  }

  /// 应用主题（对应原项目 Line 108-110）
  void _applyTheme(int index) {
    // 应用选中的主题配置
    final theme = theme_config_helper.ThemeConfig.configList[index];
    theme_config_helper.ThemeConfig.applyConfig(context, theme);

    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 标题栏
          Container(
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).primaryColor,
            child: Row(
              children: [
                Text(
                  'theme_list'.getString(context),
                  style: TextStyle(
                    color: Theme.of(context).appBarTheme.foregroundColor,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: Icon(
                    Icons.add,
                    color: Theme.of(context).appBarTheme.foregroundColor,
                  ),
                  tooltip: 'import_theme'.getString(context),
                  onPressed: _importTheme,
                ),
              ],
            ),
          ),

          // 主题列表
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: _themeList.length,
              itemBuilder: (context, index) {
                final theme = _themeList[index];
                return ListTile(
                  title: Text(theme.themeName),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share),
                        tooltip: 'share'.getString(context),
                        onPressed: () => _shareTheme(index),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        tooltip: 'delete'.getString(context),
                        onPressed: () => _deleteTheme(index),
                      ),
                    ],
                  ),
                  onTap: () => _applyTheme(index),
                );
              },
            ),
          ),

          // 底部按钮
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('close'.getString(context)),
            ),
          ),
        ],
      ),
    );
  }
}
