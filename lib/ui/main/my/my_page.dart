/// 我的页面 - 对应原 Android 项目的 MyFragment.kt
library;

import 'package:legava/generated/i18n_keys.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'; // rootBundle, Clipboard
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:legava/ui/book/source/manage/book_source_activity.dart'; // BookSourceManageScreen
import 'package:legava/ui/rss/source/manage/rss_source_activity.dart'; // RssSourceActivity
import 'package:legava/ui/book/toc/rule/txt_toc_rule_activity.dart'; // TxtTocRuleActivity
import 'package:legava/ui/replace/replace_rule_activity.dart'; // ReplaceRuleActivity
import 'package:legava/ui/dict/rule/dict_rule_activity.dart'; // DictRuleActivity
import 'package:legava/ui/auto_task/auto_task_manage_page.dart'; // AutoTaskManagePage
import 'package:legava/ui/book/bookmark/all_bookmark_activity.dart'; // AllBookmarkActivity
import 'package:legava/ui/config/config_activity.dart'; // ConfigActivity
import 'package:legava/ui/config/config_tag.dart'; // ConfigTag
import 'package:legava/ui/file/file_manage_activity.dart'; // FileManageActivity
import 'package:legava/ui/download/download_activity.dart'; // DownloadActivity
import 'package:legava/ui/about/read_record_activity.dart'; // ReadRecordActivity
import 'package:legava/ui/about/about_activity.dart'; // AboutActivity
import 'package:legava/ui/about/update_dialog.dart'; // UpdateDialog
import 'package:legava/helpers/update/app_update.dart'; // AppUpdate, UpdateInfo
import 'package:legava/ui/widget/dialog/text_dialog.dart'; // TextDialog, TextDialogMode
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/theme_config.dart'
    as theme_config_helper; // ThemeConfig
import 'package:legava/services/web_service.dart'; // WebService, webService
import 'package:legava/services/auto_task_scheduler.dart'; // AutoTaskScheduler
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/constants/event_bus.dart'; // postEvent, EventBus

/// 我的页面入口项（对应上游 pref_main.xml 的 Preference）
class _MyPageItem {
  /// 入口 key（对应上游 Preference key，用于自定义显隐）
  final String key;

  /// 图标
  final IconData icon;

  /// 标题 i18n key
  final String titleKey;

  /// 摘要 i18n key（可空）
  final String? subtitleKey;

  /// 点击回调（普通入口）
  final VoidCallback? onTap;

  /// 自定义构造（开关类入口，如 Web 服务/剪贴板导入）
  final Widget Function(_MyPageState state)? customBuilder;

  const _MyPageItem({
    required this.key,
    required this.icon,
    required this.titleKey,
    this.subtitleKey,
    this.onTap,
    this.customBuilder,
  });
}

/// 我的页面
class MyPage extends ConsumerStatefulWidget {
  /// 是否为「更多」页（对应上游 configTag = MY_MORE）
  final bool isMore;

  const MyPage({super.key, this.isMore = false});

  @override
  ConsumerState<MyPage> createState() => _MyPageState();
}

class _MyPageState extends ConsumerState<MyPage> {
  /// 主题模式选项（对应原项目 NameListPreference）
  static const List<_ThemeOption> _themeOptions = [
    _ThemeOption(key: '0', labelKey: 'flow_sys', icon: Icons.brightness_auto),
    _ThemeOption(key: '1', labelKey: 'theme_light', icon: Icons.light_mode),
    _ThemeOption(key: '2', labelKey: 'theme_dark', icon: Icons.dark_mode),
    _ThemeOption(
      key: '3',
      labelKey: 'e_ink_mode',
      icon: Icons.chrome_reader_mode,
    ),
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
    final moreItems = AppConfig.instance.myMoreItems;
    final allItems = _buildItems();
    // 对应上游 applyVisibility：(key in moreItems) == isMore
    final visibleItems = allItems
        .where((item) => moreItems.contains(item.key) == widget.isMore)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isMore
              ? 'reader_menu_more'.getString(context)
              : 'my'.getString(context),
        ),
        automaticallyImplyLeading: widget.isMore,
        actions: [
          // 自定义入口（对应上游 menu_customize_my）
          IconButton(
            icon: const Icon(Icons.dashboard_customize_outlined),
            tooltip: 'customize_my'.getString(context),
            onPressed: _showCustomizeDialog,
          ),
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
          for (var i = 0; i < visibleItems.length; i++) ...[
            // 「设置」分组标题：其下首个可见项前插入
            if (i == 0 && visibleItems.first.key == 'web_dav_setting')
              _buildSectionHeader(context, 'setting'),
            // 「其它」分组标题：其下首个可见项前插入
            if (visibleItems[i].key == 'bookmark' &&
                (i == 0 || visibleItems[i - 1].key != 'bookmark'))
              _buildSectionHeader(context, 'other'),
            _buildItemTile(context, visibleItems[i]),
          ],
          // 更多入口（仅主页面显示，对应上游 myMore）
          if (!widget.isMore)
            ListTile(
              leading: const Icon(Icons.more_horiz),
              title: Text('reader_menu_more'.getString(context)),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const MyPage(isMore: true)),
                );
              },
            ),
          // 退出（仅主页面显示，对应上游 exit）
          if (!widget.isMore)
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

  /// 构建分组标题（对应原项目 PreferenceCategory）
  Widget _buildSectionHeader(BuildContext context, String titleKey) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Text(
        titleKey.getString(context),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
        ),
      ),
    );
  }

  /// 构建入口项
  Widget _buildItemTile(BuildContext context, _MyPageItem item) {
    if (item.customBuilder != null) {
      return item.customBuilder!(this);
    }
    return ListTile(
      leading: Icon(item.icon),
      title: Text(item.titleKey.getString(context)),
      subtitle: item.subtitleKey == null
          ? null
          : Text(item.subtitleKey!.getString(context)),
      onTap: item.onTap,
    );
  }

  /// 全部入口（顺序对应上游 pref_main.xml；legava 额外保留下载管理与剪贴板导入）
  List<_MyPageItem> _buildItems() {
    return [
      _MyPageItem(
        key: 'bookSourceManage',
        icon: Icons.menu_book_outlined,
        titleKey: 'book_source_manage',
        subtitleKey: 'book_source_manage_desc',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const BookSourceManageScreen()),
          );
        },
      ),
      // 订阅源管理：紧邻书源管理（上游只有书源入口，本端功能增强）
      _MyPageItem(
        key: 'rssSourceManage',
        icon: Icons.rss_feed,
        titleKey: 'rss_source_manage',
        subtitleKey: 'rss_source_manage_desc',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const RssSourceActivity()),
          );
        },
      ),
      _MyPageItem(
        key: 'txtTocRuleManage',
        icon: Icons.menu_book_outlined,
        titleKey: 'txt_toc_rule',
        subtitleKey: 'config_txt_toc_rule',
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const TxtTocRuleActivity()));
        },
      ),
      _MyPageItem(
        key: 'replaceManage',
        icon: Icons.find_replace,
        titleKey: 'replace_purify',
        subtitleKey: 'replace_purify_desc',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ReplaceRuleActivity()),
          );
        },
      ),
      _MyPageItem(
        key: 'dictRuleManage',
        icon: Icons.translate,
        titleKey: 'dict_rule',
        subtitleKey: 'config_dict_rule',
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const DictRuleActivity()));
        },
      ),
      // 定时任务管理（对应上游 AutoTaskActivity 入口）
      _MyPageItem(
        key: 'autoTaskManage',
        icon: Icons.timer_outlined,
        titleKey: 'auto_task_manage',
        subtitleKey: 'auto_task_manage_desc',
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const AutoTaskManagePage()));
        },
      ),
      // 运行定时任务（对应上游 pref_main.xml autoTaskService）
      _MyPageItem(
        key: 'autoTaskService',
        icon: Icons.play_circle_outline,
        titleKey: 'auto_task_service',
        subtitleKey: 'auto_task_service_desc',
        customBuilder: (state) => SwitchListTile(
          secondary: const Icon(Icons.play_circle_outline),
          title: Text('auto_task_service'.getString(state.context)),
          subtitle: Text('auto_task_service_desc'.getString(state.context)),
          value: AppConfig.instance.autoTaskServiceEnable,
          onChanged: (value) {
            state.setState(() {
              AppConfig.instance.autoTaskServiceEnable = value;
            });
            if (value) {
              AutoTaskScheduler.instance.start();
            } else {
              AutoTaskScheduler.instance.stop();
            }
          },
        ),
      ),
      _MyPageItem(
        key: 'downloadManage',
        icon: Icons.download_outlined,
        titleKey: 'download_manage',
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const DownloadActivity()));
        },
      ),
      _MyPageItem(
        key: 'themeMode',
        icon: _currentThemeIcon,
        titleKey: 'theme_mode',
        subtitleKey: 'theme_mode_desc',
        onTap: _showThemeModeDialog,
      ),
      _MyPageItem(
        key: 'webService',
        icon: Icons.language,
        titleKey: 'web_service',
        customBuilder: (state) => GestureDetector(
          onLongPress: () => state._showWebServiceMenu(),
          child: SwitchListTile(
            secondary: const Icon(Icons.language),
            title: Text('web_service'.getString(state.context)),
            subtitle: Text(state._webServiceSubtitle),
            value: AppConfig.instance.webServiceEnable,
            onChanged: (value) => state._toggleWebService(value),
          ),
        ),
      ),
      // MCP 服务（对应上游 pref_main.xml mcpService，独立端口）
      _MyPageItem(
        key: 'mcpService',
        icon: Icons.smart_toy_outlined,
        titleKey: 'mcp_service',
        subtitleKey: 'mcp_service_desc',
        customBuilder: (state) => SwitchListTile(
          secondary: const Icon(Icons.smart_toy_outlined),
          title: Text('mcp_service'.getString(state.context)),
          subtitle: Text('mcp_service_desc'.getString(state.context)),
          value: AppConfig.instance.mcpServiceEnable,
          onChanged: (value) {
            state.setState(() {
              AppConfig.instance.mcpServiceEnable = value;
            });
            unawaited(webService.setMcpEnabled(value));
          },
        ),
      ),
      // 剪贴板监听导入（Flutter 增强项，保留原位置）
      _MyPageItem(
        key: 'clipboardImport',
        icon: Icons.content_paste_go,
        titleKey: 'clipboard_import_t',
        subtitleKey: 'clipboard_import_s',
        customBuilder: (state) => SwitchListTile(
          secondary: const Icon(Icons.content_paste_go),
          title: Text('clipboard_import_t'.getString(state.context)),
          subtitle: Text('clipboard_import_s'.getString(state.context)),
          value: AppConfig.instance.clipboardImport,
          onChanged: (value) {
            state.setState(() {
              AppConfig.instance.clipboardImport = value;
            });
          },
        ),
      ),
      // 手动从剪贴板导入（读取一次）
      //
      // 全平台都提供：iOS 上系统不允许静默读剪贴板，只能靠这个入口主动读一次；
      // 其它平台也常用——自动监听关掉时、或想立刻导入刚复制的内容而不想等
      // 定时器/事件触发时，都能用它。
      _MyPageItem(
        key: 'import_from_clipboard',
        icon: Icons.content_paste,
        titleKey: 'import_from_clipboard',
        subtitleKey: 'import_from_clipboard_s',
        customBuilder: (state) => ListTile(
          leading: const Icon(Icons.content_paste),
          title: Text('import_from_clipboard'.getString(state.context)),
          subtitle: Text('import_from_clipboard_s'.getString(state.context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => postEvent(EventBus.importFromClipboard, null),
        ),
      ),
      // ===== 设置分组 =====
      _MyPageItem(
        key: 'web_dav_setting',
        icon: Icons.backup,
        titleKey: 'backup_restore',
        subtitleKey: 'web_dav_set_import_old',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  const ConfigActivity(configTag: ConfigTag.backupConfig),
            ),
          );
        },
      ),
      _MyPageItem(
        key: 'theme_setting',
        icon: Icons.palette,
        titleKey: 'theme_setting',
        subtitleKey: 'theme_setting_s',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  const ConfigActivity(configTag: ConfigTag.themeConfig),
            ),
          );
        },
      ),
      _MyPageItem(
        key: 'setting',
        icon: Icons.tune,
        titleKey: 'other_setting',
        subtitleKey: 'other_setting_s',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) =>
                  const ConfigActivity(configTag: ConfigTag.otherConfig),
            ),
          );
        },
      ),
      // ===== 其它分组 =====
      _MyPageItem(
        key: 'bookmark',
        icon: Icons.bookmark_border,
        titleKey: 'bookmark',
        subtitleKey: 'all_bookmark',
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const AllBookmarkActivity()),
          );
        },
      ),
      _MyPageItem(
        key: 'readRecord',
        icon: Icons.history,
        titleKey: 'read_record',
        subtitleKey: 'read_record_summary',
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const ReadRecordActivity()));
        },
      ),
      _MyPageItem(
        key: 'fileManage',
        icon: Icons.folder_open,
        titleKey: 'file_manage',
        subtitleKey: 'file_manage_summary',
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (_) => const FileManageActivity()));
        },
      ),
      _MyPageItem(
        key: 'about',
        icon: Icons.info_outline,
        titleKey: 'about',
        onTap: () {
          Navigator.of(context)
              .push(MaterialPageRoute(builder: (_) => const AboutActivity()));
        },
      ),
      // 检查更新类入口（默认移入更多页，对应上游默认值）
      _MyPageItem(
        key: 'check_update',
        icon: Icons.system_update_alt,
        titleKey: 'check_update',
        onTap: () => _checkUpdate(false),
      ),
      _MyPageItem(
        key: 'check_beta_update',
        icon: Icons.new_releases_outlined,
        titleKey: 'check_beta_update',
        onTap: () => _checkUpdate(true),
      ),
    ];
  }

  /// 自定义入口对话框（对应上游 MultiSelectListPreference myMoreItems）
  ///
  /// 上游 MyFragment.kt Line 127-136 把两处文案分开：
  /// - `title = customize_my`：Preference 自身（isVisible=false，用户看不到）
  /// - `dialogTitle = my_more_items`：弹出多选对话框的标题
  /// 菜单项标题也是 `customize_my`（main_my.xml）。因此按钮 tooltip 用
  /// `customize_my`，弹窗标题必须用 `my_more_items`（「将选中的功能放入更多」），
  /// 后者才是「勾选 = 移入更多页、未勾选 = 留在我的页面」这条语义的说明，
  /// 两者复用同一文案会让用户看不出勾选到底影响什么。
  Future<void> _showCustomizeDialog() async {
    final selected = Set<String>.from(AppConfig.instance.myMoreItems);
    final allItems = _buildItems();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('my_more_items'.getString(dialogContext)),
          content: SizedBox(
            width: double.maxFinite,
            child: StatefulBuilder(
              builder: (builderContext, setDialogState) {
                return ListView(
                  shrinkWrap: true,
                  children: [
                    for (final item in allItems)
                      CheckboxListTile(
                        value: selected.contains(item.key),
                        title: Text(item.titleKey.getString(builderContext)),
                        onChanged: (value) {
                          setDialogState(() {
                            if (value == true) {
                              selected.add(item.key);
                            } else {
                              selected.remove(item.key);
                            }
                          });
                        },
                      ),
                  ],
                );
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text('cancel'.getString(dialogContext)),
            ),
            TextButton(
              onPressed: () {
                AppConfig.instance.myMoreItems = selected;
                Navigator.pop(dialogContext);
                setState(() {});
              },
              child: Text('ok'.getString(dialogContext)),
            ),
          ],
        );
      },
    );
  }

  /// 检查更新 / 检查测试版更新（对应上游 check_update / check_beta_update）
  Future<void> _checkUpdate(bool beta) async {
    unawaited(
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Text('checking_update'.getString(context)),
            ],
          ),
        ),
      ),
    );

    try {
      final gitHubUpdate = AppUpdate.gitHubUpdate;
      if (gitHubUpdate == null) {
        if (!mounted) return;
        Navigator.of(context).pop();
        _showToast(context, 'is_latest_version'.getString(context));
        return;
      }

      final updateInfo = beta
          ? await gitHubUpdate.checkBeta()
          : await gitHubUpdate.check();

      if (!mounted) return;
      Navigator.of(context).pop();

      unawaited(
        showDialog(
          context: context,
          builder: (context) => UpdateDialog(updateInfo: updateInfo),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop();
      final msg = e.toString();
      if (msg.contains('已是最新版本')) {
        _showToast(context, 'is_latest_version'.getString(context));
      } else {
        _showToast(
          context,
          I18nFmt.checkUpdateFailedFormat(msg),
        );
      }
    }
  }

  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                I18nFmt.webServiceStartedArg(webService.httpUrl,),
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            AppConfig.instance.webServiceEnable = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                I18nFmt.webServiceStartFailedArg(e),
              ),
            ),
          );
        }
      }
    } else {
      // 停止 Web 服务
      try {
        await webService.stop();
        if (mounted) {
          setState(() {});
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppI18n.t('web_service_stopped'))),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                I18nFmt.webServiceStopFailedArg(e),
              ),
            ),
          );
        }
      }
    }
  }

  /// 显示 Web 服务长按菜单（对应原项目长按复制地址或浏览器打开）
  void _showWebServiceMenu() {
    if (!webService.isRunning) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppI18n.t('web_service_not_running'))),
      );
      return;
    }

    // 捕获当前 context，避免异步后使用
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final navContext = context;

    unawaited(
      showModalBottomSheet(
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
                  unawaited(
                    Clipboard.setData(ClipboardData(text: webService.httpUrl)),
                  );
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
                        SnackBar(
                          content: Text(AppI18n.t('cannot_open_browser')),
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== 主题模式相关 ====================

  /// 当前主题模式图标
  IconData get _currentThemeIcon {
    final mode = AppConfig.instance.themeMode;
    return _themeOptions
        .firstWhere((opt) => opt.key == mode, orElse: () => _themeOptions.first)
        .icon;
  }

  /// 显示主题模式选择对话框（对应原项目 NameListPreference）
  void _showThemeModeDialog() {
    final currentMode = AppConfig.instance.themeMode;
    final primaryColor = Theme.of(context).colorScheme.primary;
    unawaited(
      showDialog(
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
                    color: option.key == currentMode ? primaryColor : null,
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
                    Icon(Icons.check, color: primaryColor),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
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
      unawaited(
        showDialog(
          context: context,
          builder: (_) => TextDialog(
            title: AppI18n.t('help'),
            content: mdText,
            mode: TextDialogMode.md,
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.loadHelpDocFailedArg(e)),
        ),
      );
    }
  }

  /// 退出应用
  ///
  /// 对应原项目: MyFragment.kt Line 167 (activity?.finish())
  void _exitApp(BuildContext context) {
    unawaited(
      showDialog(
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
              child: Text(
                'exit'.getString(context),
                style: const TextStyle(color: Colors.red),
              ),
            ),
          ],
        ),
      ),
    );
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
