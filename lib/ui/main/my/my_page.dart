/// 我的页面 - 对应原 Android 项目的 MyFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // rootBundle, Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/ui/book/source/manage/book_source_activity.dart'; // BookSourceManageScreen
import 'package:legava/ui/book/toc/rule/txt_toc_rule_activity.dart'; // TxtTocRuleActivity
import 'package:legava/ui/replace/replace_rule_activity.dart'; // ReplaceRuleActivity
import 'package:legava/ui/dict/rule/dict_rule_activity.dart'; // DictRuleActivity
import 'package:legava/ui/book/bookmark/all_bookmark_activity.dart'; // AllBookmarkActivity
import 'package:legava/ui/config/config_activity.dart'; // ConfigActivity
import 'package:legava/ui/config/config_tag.dart'; // ConfigTag
import 'package:legava/ui/file/file_manage_activity.dart'; // FileManageActivity
import 'package:legava/ui/download/download_activity.dart'; // DownloadActivity
import 'package:legava/ui/about/read_record_activity.dart'; // ReadRecordActivity
import 'package:legava/ui/about/about_activity.dart'; // AboutActivity
import 'package:legava/ui/widget/dialog/text_dialog.dart'; // TextDialog, TextDialogMode
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/theme_config.dart' as theme_config_helper; // ThemeConfig
import 'package:legava/services/web_service.dart'; // WebService, webService
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/constants/event_bus.dart'; // postEvent, EventBus

/// 我的页面
class MyPage extends ConsumerStatefulWidget {
  const MyPage({super.key});

  @override
  ConsumerState<MyPage> createState() => _MyPageState();
}

class _MyPageState extends ConsumerState<MyPage> {
  /// 主题模式选项（对应原项目 NameListPreference）
  static const List<_ThemeOption> _themeOptions = [
    _ThemeOption(key: '0', labelKey: 'flow_sys', icon: Icons.brightness_auto),
    _ThemeOption(key: '1', labelKey: 'theme_light', icon: Icons.light_mode),
    _ThemeOption(key: '2', labelKey: 'theme_dark', icon: Icons.dark_mode),
    _ThemeOption(key: '3', labelKey: 'e_ink_mode', icon: Icons.chrome_reader_mode),
  ];

  /// Web 服务状态事件监听取消函数
  void Function()? _cancelWebServiceListener;

  @override
  void initState() {
    super.initState();
    // 对应原项目 MyFragment.kt Line 81: putPrefBoolean(PreferKey.webService, WebService.isRun)
    // 每次页面创建时，将持久化值同步为服务的实际运行状态
    AppConfig.instance.webServiceEnable = webService.isRunning;

    // 监听 Web 服务状态事件（对应原项目 observeEventSticky(EventBus.WEB_SERVICE)）
    _cancelWebServiceListener = observeEvent(EventBus.webService, (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _cancelWebServiceListener?.call();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('my'.getString(context)),
        actions: [
          // 帮助按钮（对应原项目 Line 70: showHelp("appHelp")）
          IconButton(
            icon: const Icon(Icons.help_outline),
            onPressed: () {
              unawaited(_showHelp(context));
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          // 书源管理（对应原项目 pref_main.xml Line 7-12: bookSourceManage，图标 ic_cfg_source）
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text('book_source_manage'.getString(context)),
            subtitle: Text('book_source_manage_desc'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const BookSourceManageScreen(),
                ),
              );
            },
          ),

          // TXT 目录规则（对应原项目 pref_main.xml Line 14-19: txtTocRuleManage，图标 ic_cfg_source）
          ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: Text('txt_toc_rule'.getString(context)),
            subtitle: Text('config_txt_toc_rule'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TxtTocRuleActivity()),
              );
            },
          ),

          // 替换净化（对应原项目 pref_main.xml Line 21-26: replaceManage，图标 ic_cfg_replace）
          ListTile(
            leading: const Icon(Icons.find_replace),
            title: Text('replace_purify'.getString(context)),
            subtitle: Text('replace_purify_desc'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ReplaceRuleActivity()),
              );
            },
          ),

          // 字典规则（对应原项目 pref_main.xml Line 28-33: dictRuleManage，图标 ic_translate）
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text('dict_rule'.getString(context)),
            subtitle: Text('config_dict_rule'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DictRuleActivity()),
              );
            },
          ),

          // 下载管理（查看/取消/打开下载任务，对应原项目 DownloadActivity）
          ListTile(
            leading: const Icon(Icons.download_outlined),
            title: Text('download_manage'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DownloadActivity()),
              );
            },
          ),

          // 主题模式快捷切换（对应原项目 pref_main.xml Line 35-43: themeMode，图标 ic_cfg_theme）
          ListTile(
            leading: Icon(_currentThemeIcon),
            title: Text('theme_mode'.getString(context)),
            subtitle: Text('theme_mode_desc'.getString(context)),
            onTap: () => _showThemeModeDialog(),
          ),

          // Web 服务开关（对应原项目 pref_main.xml Line 45-52: webService，图标 ic_cfg_web）
          GestureDetector(
            onLongPress: () => _showWebServiceMenu(),
            child: SwitchListTile(
              secondary: const Icon(Icons.language),
              title: Text('web_service'.getString(context)),
              subtitle: Text(_webServiceSubtitle),
              value: AppConfig.instance.webServiceEnable,
              onChanged: (value) => _toggleWebService(value),
            ),
          ),

          // 剪贴板监听导入（Flutter 新增功能，原项目无此功能）
          // 原位于「其他设置」页，按需要移至本页 Web 服务下方。
          SwitchListTile(
            secondary: const Icon(Icons.content_paste_go),
            title: Text('clipboard_import_t'.getString(context)),
            subtitle: Text('clipboard_import_s'.getString(context)),
            value: AppConfig.instance.clipboardImport,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.clipboardImport = value;
              });
            },
          ),

          // "设置"分组标题（对应原项目 PreferenceCategory title="设置"）
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'setting'.getString(context),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),

          // 备份与恢复（对应原项目 pref_main.xml Line 60-65: web_dav_setting，图标 ic_cfg_backup）
          ListTile(
            leading: const Icon(Icons.backup),
            title: Text('backup_restore'.getString(context)),
            subtitle: Text('web_dav_set_import_old'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConfigActivity(configTag: ConfigTag.backupConfig),
                ),
              );
            },
          ),

          // 主题设置（对应原项目 pref_main.xml Line 67-72: theme_setting，图标 ic_cfg_theme）
          ListTile(
            leading: const Icon(Icons.palette),
            title: Text('theme_setting'.getString(context)),
            subtitle: Text('theme_setting_s'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConfigActivity(configTag: ConfigTag.themeConfig),
                ),
              );
            },
          ),

          // 其它设置（对应原项目 pref_main.xml Line 74-80: setting，图标 ic_cfg_other）
          ListTile(
            leading: const Icon(Icons.tune),
            title: Text('other_setting'.getString(context)),
            subtitle: Text('other_setting_s'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const ConfigActivity(configTag: ConfigTag.otherConfig),
                ),
              );
            },
          ),

          // "其它"分组标题（对应原项目 PreferenceCategory title="其它"）
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'other'.getString(context),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
              ),
            ),
          ),

          // 书签（对应原项目 pref_main.xml Line 92-97: bookmark，图标 ic_bookmark）
          ListTile(
            leading: const Icon(Icons.bookmark_border),
            title: Text('bookmark'.getString(context)),
            subtitle: Text('all_bookmark'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AllBookmarkActivity()),
              );
            },
          ),

          // 阅读记录（对应原项目 pref_main.xml Line 99-104: readRecord，图标 ic_history）
          ListTile(
            leading: const Icon(Icons.history),
            title: Text('read_record'.getString(context)),
            subtitle: Text('read_record_summary'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ReadRecordActivity()),
              );
            },
          ),

          // 文件管理（对应原项目 pref_main.xml Line 106-111: fileManage，图标 ic_folder_outline）
          ListTile(
            leading: const Icon(Icons.folder_open),
            title: Text('file_manage'.getString(context)),
            subtitle: Text('file_manage_summary'.getString(context)),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FileManageActivity()),
              );
            },
          ),

          // 关于（对应原项目 pref_main.xml Line 113-117: about，图标 ic_cfg_about）
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text('about'.getString(context)),
            onTap: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const AboutActivity()));
            },
          ),

          // 退出（对应原项目 pref_main.xml Line 119-123: exit，图标 ic_exit）
          ListTile(
            leading: const Icon(Icons.exit_to_app),
            title: Text('exit'.getString(context)),
            onTap: () {
              _exitApp(context);
            },
          ),
        ],
      ),
    );
  }

  // ==================== Web 服务相关 ====================

  /// Web 服务副标题
  String get _webServiceSubtitle {
    if (webService.isRunning) {
      return webService.httpUrl;
    }
    return AppI18n.t('web_service_desc');
  }

  /// 切换 Web 服务开关
  Future<void> _toggleWebService(bool enable) async {
    setState(() {
      AppConfig.instance.webServiceEnable = enable;
    });

    if (enable) {
      // 启动 Web 服务
      try {
        final config = WebServiceConfig(
          httpPort: AppConfig.instance.webPort,
          enabled: true,
        );
        await webService.start(config);
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('web_service_started_arg', [webService.httpUrl]))));
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            AppConfig.instance.webServiceEnable = false;
          });
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('web_service_start_failed_arg', [e]))));
        }
      }
    } else {
      // 停止 Web 服务
      try {
        await webService.stop();
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.t('web_service_stopped'))));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('web_service_stop_failed_arg', [e]))));
        }
      }
    }
  }

  /// 显示 Web 服务长按菜单（对应原项目长按复制地址或浏览器打开）
  void _showWebServiceMenu() {
    if (!webService.isRunning) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('web_service_not_running'))));
      return;
    }

    // 捕获当前 context，避免异步后使用
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navContext = context;

    unawaited(showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: Text('copy_address'.getString(context)),
              subtitle: Text(webService.httpUrl),
              onTap: () {
                unawaited(Clipboard.setData(ClipboardData(text: webService.httpUrl)));
                Navigator.pop(sheetContext);
                scaffoldMessenger.showSnackBar(
                  SnackBar(content: Text(AppI18n.t('copied_to_clipboard'))),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.open_in_browser),
              title: Text('open_in_browser'.getString(context)),
              subtitle: Text(webService.httpUrl),
              onTap: () async {
                Navigator.pop(sheetContext);
                final uri = Uri.parse(webService.httpUrl);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                } else {
                  if (navContext.mounted) {
                    ScaffoldMessenger.of(navContext).showSnackBar(
                      SnackBar(content: Text(AppI18n.t('cannot_open_browser'))),
                    );
                  }
                }
              },
            ),
          ],
        ),
      ),
    ));
  }

  // ==================== 主题模式相关 ====================

  /// 当前主题模式图标
  IconData get _currentThemeIcon {
    final mode = AppConfig.instance.themeMode;
    return _themeOptions.firstWhere(
      (opt) => opt.key == mode,
      orElse: () => _themeOptions.first,
    ).icon;
  }

  /// 显示主题模式选择对话框（对应原项目 NameListPreference）
  void _showThemeModeDialog() {
    final currentMode = AppConfig.instance.themeMode;
    final primaryColor = Theme.of(context).colorScheme.primary;
    unawaited(showDialog(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('theme_mode'.getString(context)),
        children: _themeOptions.map((option) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(dialogContext);
              _changeThemeMode(option.key);
            },
            child: Row(
              children: [
                Icon(
                  option.icon,
                  size: 20,
                  color: option.key == currentMode
                      ? primaryColor
                      : null,
                ),
                const SizedBox(width: 12),
                Text(
                  option.labelKey.getString(context),
                  style: option.key == currentMode
                      ? TextStyle(
                          color: primaryColor,
                          fontWeight: FontWeight.bold,
                        )
                      : null,
                ),
                const Spacer(),
                if (option.key == currentMode)
                  Icon(
                    Icons.check,
                    color: primaryColor,
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    ));
  }

  /// 切换主题模式
  void _changeThemeMode(String mode) {
    setState(() {
      AppConfig.instance.themeMode = mode;
    });

    // isNightTheme 现在从 themeMode 派生，无需单独设置
    // themeMode="1" → false (日间), "2" → true (夜间), "0"/"3" → 跟随系统

    // 应用日夜主题切换（对应原项目 MyFragment.kt Line 107: ThemeConfig.applyDayNight）
    theme_config_helper.ThemeConfig.applyDayNight(context);
  }

  // ==================== 其他方法 ====================

  /// 显示帮助文档
  ///
  /// 对应原项目: FragmentExtensions.kt Line 108-111 (showHelp)
  Future<void> _showHelp(BuildContext context) async {
    try {
      // 读取 assets/web/help/md/appHelp.md 文件（对应原项目 Line 109）
      final mdText = await rootBundle.loadString(
        'assets/web/help/md/appHelp.md',
      );

      if (!context.mounted) return;

      // 使用 TextDialog 显示（对应原项目 Line 110）
      unawaited(showDialog(
        context: context,
        builder: (_) =>
            TextDialog(title: AppI18n.t('help'), content: mdText, mode: TextDialogMode.md),
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.tFormat('load_help_doc_failed_arg', [e]))));
    }
  }

  /// 退出应用
  ///
  /// 对应原项目: MyFragment.kt Line 167 (activity?.finish())
  void _exitApp(BuildContext context) {
    unawaited(showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('exit_app'.getString(context)),
        content: Text(AppI18n.t('exit_app_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              // Flutter 中退出应用的标准方式
              unawaited(SystemNavigator.pop());
            },
            child: Text('exit'.getString(context), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    ));
  }
}

/// 主题模式选项
class _ThemeOption {
  final String key;
  final String labelKey;
  final IconData icon;

  const _ThemeOption({
    required this.key,
    required this.labelKey,
    required this.icon,
  });
}
