/// 配置页面 - 对应原 Android 项目的 ConfigActivity.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/system_utils.dart';
import 'package:legava/helpers/config/theme_config.dart' as theme_config_helper;
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/widget/dialog/text_dialog.dart';

import 'config_tag.dart';
import 'other_config_fragment.dart';
import 'theme_config_fragment.dart';
import 'backup_config_fragment.dart';
import 'cover_config_fragment.dart';
import 'cover_font_config_fragment.dart';
import 'welcome_config_fragment.dart';
import 'settings_search_page.dart';

import 'package:legava/utils/app_toast.dart';

/// 配置页面
class ConfigActivity extends ConsumerStatefulWidget {
  /// 配置标签
  final String configTag;

  const ConfigActivity({super.key, required this.configTag});

  @override
  ConsumerState<ConfigActivity> createState() => _ConfigActivityState();
}

class _ConfigActivityState extends ConsumerState<ConfigActivity> {
  String? _twoPaneTag;

  static const _paneTags = [
    ConfigTag.otherConfig,
    ConfigTag.themeConfig,
    ConfigTag.backupConfig,
    ConfigTag.coverConfig,
    ConfigTag.coverFontConfig,
    ConfigTag.welcomeConfig,
  ];

  void Function()? _recreateSubscription;

  @override
  void initState() {
    super.initState();
    // 监听 RECREATE 事件（对应原项目 ConfigActivity.observeLiveBus 中的 RECREATE 监听）
    _recreateSubscription = observeEvent(EventBus.recreate, (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _recreateSubscription?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_getTitle(widget.configTag)),
        actions: [
          // 设置搜索（对应上游 2026/08/20：按标题、摘要和分类搜索）
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'search'.getString(context),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SettingsSearchPage()),
              );
            },
          ),
          ..._getAppBarActions(widget.configTag),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final twoPane = SystemUtils.isTwoPane(
            AppConfig.instance.settingsTwoPane,
            constraints.maxWidth,
            constraints.maxHeight,
          );
          if (!twoPane) return _buildConfigContent(widget.configTag);
          final selected = _twoPaneTag ?? widget.configTag;
          final selectedIndex = _paneTags.indexOf(selected);
          return Row(
            children: [
              NavigationRail(
                selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: (index) {
                  setState(() => _twoPaneTag = _paneTags[index]);
                },
                destinations: [
                  for (final tag in _paneTags)
                    NavigationRailDestination(
                      icon: const Icon(Icons.settings_outlined),
                      label: Text(_getPaneTitle(tag)),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: _buildConfigContent(selected)),
            ],
          );
        },
      ),
    );
  }

  String _getPaneTitle(String tag) {
    switch (tag) {
      case ConfigTag.otherConfig:
        return 'other_setting'.getString(context);
      case ConfigTag.themeConfig:
        return 'theme_setting'.getString(context);
      case ConfigTag.backupConfig:
        return 'backup_restore'.getString(context);
      case ConfigTag.coverConfig:
        return 'cover_config'.getString(context);
      case ConfigTag.coverFontConfig:
        return 'cover_font_config'.getString(context);
      case ConfigTag.welcomeConfig:
        return 'welcome_setting'.getString(context);
      default:
        return 'config'.getString(context);
    }
  }

  /// 根据配置标签获取标题
  String _getTitle(String configTag) {
    switch (configTag) {
      case ConfigTag.otherConfig:
        return 'other_setting'.getString(context);
      case ConfigTag.themeConfig:
        return 'theme_setting'.getString(context);
      case ConfigTag.backupConfig:
        return 'backup_restore'.getString(context);
      case ConfigTag.coverConfig:
        return 'cover_config'.getString(context);
      case ConfigTag.coverFontConfig:
        return 'cover_font_config'.getString(context);
      case ConfigTag.welcomeConfig:
        return 'welcome_setting'.getString(context);
      default:
        return 'config'.getString(context);
    }
  }

  /// 根据配置标签构建内容
  Widget _buildConfigContent(String configTag) {
    switch (configTag) {
      case ConfigTag.otherConfig:
        return const OtherConfigFragment();
      case ConfigTag.themeConfig:
        return const ThemeConfigFragment();
      case ConfigTag.backupConfig:
        return const BackupConfigFragment();
      case ConfigTag.coverConfig:
        return const CoverConfigFragment();
      case ConfigTag.coverFontConfig:
        return const CoverFontConfigFragment();
      case ConfigTag.welcomeConfig:
        return const WelcomeConfigFragment();
      default:
        return EmptyView(text: 'unknown_config_type'.getString(context));
    }
  }

  /// 根据配置标签获取 AppBar actions
  List<Widget> _getAppBarActions(String configTag) {
    switch (configTag) {
      case ConfigTag.themeConfig:
        // 切换日间/夜间模式（对应原项目 ThemeConfigFragment Line 129-133）
        return [
          IconButton(
            icon: Icon(
              AppConfig.instance.isNightTheme
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: () {
              setState(() {
                AppConfig.instance.isNightTheme =
                    !AppConfig.instance.isNightTheme;
              });
              // 应用主题变更（对应原项目 Line 130-132）
              theme_config_helper.ThemeConfig.applyDayNight(context);
            },
          ),
        ];
      case ConfigTag.backupConfig:
        return [
          // 帮助（对应原项目 backup_restore.xml menu_help，showAsAction="always"）
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'help'.getString(context),
            onPressed: () => _showWebDavHelp(),
          ),
          // 溢出菜单（对应原项目 backup_restore.xml showAsAction="never" 项）
          // menu_log 无图标，仅在溢出菜单显示
          PopupMenuButton<String>(
            iconColor: Theme.of(context).appBarTheme.foregroundColor,
            tooltip: 'more_options'.getString(context),
            itemBuilder: (context) => [
              // 日志（对应原项目 menu_log）
              PopupMenuItem(
                value: 'log',
                child: Text('log'.getString(context)),
              ),
            ],
            onSelected: (value) {
              if (value == 'log') {
                unawaited(
                  showDialog(
                    context: context,
                    builder: (context) => const AppLogDialog(),
                  ),
                );
              }
            },
          ),
        ];
      default:
        return [];
    }
  }

  /// 显示 WebDav 帮助文档（对应原项目 BackupConfigFragment Line 162）
  Future<void> _showWebDavHelp() async {
    try {
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/webDavHelp.md',
      );
      if (!mounted) return;
      unawaited(
        showDialog(
          context: context,
          builder: (context) => TextDialog(
            title: 'help'.getString(context),
            content: mdText,
            mode: TextDialogMode.md,
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        AppToast.showMessage(I18nFmt.loadHelpFailed(e));
      }
    }
  }
}
