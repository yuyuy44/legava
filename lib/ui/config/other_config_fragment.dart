/// 其他设置页面 - 对应原 Android 项目的 OtherConfigFragment.kt
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/constants/event_bus.dart';
import 'package:legava_flutter/constants/prefer_key.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/direct_link_upload.dart';
import 'package:legava_flutter/services/web_service.dart';
import 'package:legava_flutter/ui/config/config_view_model.dart';
import 'package:legava_flutter/ui/localization_config.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/log_utils.dart';

import 'check_source_config_dialog.dart';

/// 其他设置 Fragment
class OtherConfigFragment extends ConsumerStatefulWidget {
  const OtherConfigFragment({super.key});

  @override
  ConsumerState<OtherConfigFragment> createState() =>
      _OtherConfigFragmentState();
}

class _OtherConfigFragmentState extends ConsumerState<OtherConfigFragment> {
  @override
  Widget build(BuildContext context) {
    final viewModel = ref.read(configViewModelProvider.notifier);

    return ListView(
      children: [
        // ==================== 语言设置（对应原项目 XML Line 5-10）====================
        ListTile(
          title: Text('language'.getString(context)),
          subtitle: Text(_getLanguageName(AppConfig.instance.language)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showLanguageDialog(),
        ),

        // ==================== 主界面设置（对应原项目 XML Line 12-54）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'main_activity'.getString(context),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),

        // 自动刷新（对应原项目 XML Line 19-24）
        SwitchListTile(
          title: Text('pt_auto_refresh'.getString(context)),
          subtitle: Text('ps_auto_refresh'.getString(context)),
          value: AppConfig.instance.autoRefreshBook,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.autoRefreshBook = value;
            });
          },
        ),

        // 默认打开上次阅读（对应原项目 XML Line 26-31）
        SwitchListTile(
          title: Text('default_open_last_read'.getString(context)),
          subtitle: Text('ps_default_read'.getString(context)),
          value: AppConfig.instance.defaultToRead,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.defaultToRead = value;
            });
          },
        ),

        // 显示发现页（对应原项目 XML Line 33-37）
        SwitchListTile(
          title: Text('show_discovery'.getString(context)),
          value: AppConfig.instance.showDiscovery,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.showDiscovery = value;
            });
            // 通知主界面刷新（对应原项目 OtherConfigFragment.kt Line 200）
            postEvent(EventBus.notifyMain, true);
          },
        ),

        // 显示订阅源（对应原项目 XML Line 39-43）
        SwitchListTile(
          title: Text('show_rss'.getString(context)),
          value: AppConfig.instance.showRSS,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.showRSS = value;
            });
            // 通知主界面刷新（对应原项目 OtherConfigFragment.kt Line 200）
            postEvent(EventBus.notifyMain, true);
          },
        ),

        // 默认首页（对应原项目 XML Line 45-52）
        ListTile(
          title: Text('default_home_page'.getString(context)),
          subtitle: Text(_getHomePageName(AppConfig.instance.defaultHomePage)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showDefaultHomePageDialog(),
        ),

        const Divider(),

        // ==================== 其他设置（对应原项目 XML Line 56-226）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'other_setting'.getString(context),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),

        // 设置本地密码（对应原项目 XML Line 62-65）
        ListTile(
          title: Text('set_local_password'.getString(context)),
          subtitle: Text('set_local_password_summary'.getString(context)),
          trailing: const Icon(Icons.lock),
          onTap: () => _showLocalPasswordDialog(),
        ),

        // UserAgent（对应原项目 XML Line 67-69）
        ListTile(
          title: Text('user_agent'.getString(context)),
          subtitle: Text(
            AppConfig.instance.userAgent,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showUserAgentDialog(),
        ),

        // 允许不安全的 HTTPS（对应原项目 unsafeTrustManager）
        SwitchListTile(
          title: Text('allow_insecure_https'.getString(context)),
          subtitle: Text('allow_insecure_https_summary'.getString(context)),
          value: AppConfig.instance.allowInsecureHttps,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.allowInsecureHttps = value;
            });
          },
        ),

        // Web服务唤醒锁（对应原项目 XML Line 71-75）
        SwitchListTile(
          title: Text('web_service_wake_lock'.getString(context)),
          subtitle: Text('web_service_wake_lock_summary'.getString(context)),
          value: AppConfig.instance.webServiceWakeLock,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.webServiceWakeLock = value;
            });
          },
        ),

        // 书籍存储目录（对应原项目 XML Line 77-80）
        ListTile(
          title: Text('book_tree_uri_t'.getString(context)),
          subtitle: Text('book_tree_uri_s'.getString(context)),
          trailing: const Icon(Icons.folder),
          onTap: () => _showBookTreeUriDialog(),
        ),

        // 书源编辑最大行数（对应原项目 XML Line 82-84）
        ListTile(
          title: Text('source_edit_text_max_line'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('source_edit_text_max_line_summary_arg', [
              AppConfig.instance.sourceEditMaxLine,
            ]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'source_edit_text_max_line'.getString(context),
            currentValue: AppConfig.instance.sourceEditMaxLine,
            minValue: 10,
            maxValue: 99999,
            onSave: (value) {
              setState(() {
                AppConfig.instance.sourceEditMaxLine = value;
              });
            },
          ),
        ),

        // 书源校验配置（对应原项目 XML Line 86-88）
        ListTile(
          title: Text('check_source_config'.getString(context)),
          trailing: const Icon(Icons.settings),
          onTap: () {
            showDialog(
              context: context,
              builder: (context) => const CheckSourceConfigDialog(),
            );
          },
        ),

        // 直链上传规则（对应原项目 XML Line 90-93）
        ListTile(
          title: Text('direct_link_upload_rule'.getString(context)),
          subtitle: Text('direct_link_upload_rule_summary'.getString(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            _showDirectLinkUploadConfig();
          },
        ),

        // Cronet（对应原项目 XML Line 95-99）
        SwitchListTile(
          title: const Text('Cronet'),
          subtitle: Text('pref_cronet_summary'.getString(context)),
          value: AppConfig.instance.isCronet,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.isCronet = value;
            });
          },
        ),

        // 抗锯齿（对应原项目 XML Line 101-105）
        SwitchListTile(
          title: Text('anti_alias'.getString(context)),
          subtitle: Text('pref_anti_alias_summary'.getString(context)),
          value: AppConfig.instance.useAntiAlias,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.useAntiAlias = value;
            });
          },
        ),

        // 位图缓存大小（对应原项目 XML Line 107-110）
        ListTile(
          title: Text('bitmap_cache_size'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('current_max_cache_arg', [
              AppConfig.instance.bitmapCacheSize,
            ]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'bitmap_cache_size'.getString(context),
            currentValue: AppConfig.instance.bitmapCacheSize,
            minValue: 1,
            maxValue: 1024,
            onSave: (value) {
              setState(() {
                AppConfig.instance.bitmapCacheSize = value;
              });
            },
          ),
        ),

        // 图片保留数量（对应原项目 XML Line 112-115）
        ListTile(
          title: Text('image_retain_number'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('retain_read_chapters_arg', [
              AppConfig.instance.imageRetainNum,
            ]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'image_retain_number'.getString(context),
            currentValue: AppConfig.instance.imageRetainNum,
            minValue: 0,
            maxValue: 999,
            onSave: (value) {
              setState(() {
                AppConfig.instance.imageRetainNum = value;
              });
            },
          ),
        ),

        // 预下载数量（对应原项目 XML Line 117-120）
        ListTile(
          title: Text('pre_download'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('pre_download_summary_arg', [
              AppConfig.instance.preDownloadNum,
            ]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'pre_download'.getString(context),
            currentValue: AppConfig.instance.preDownloadNum,
            minValue: 0,
            maxValue: 9999,
            onSave: (value) {
              setState(() {
                AppConfig.instance.preDownloadNum = value;
              });
            },
          ),
        ),

        // 替换规则默认启用（对应原项目 XML Line 122-127）
        SwitchListTile(
          title: Text('replace_enable_default_t'.getString(context)),
          subtitle: Text('replace_enable_default_s'.getString(context)),
          value: AppConfig.instance.replaceEnableDefault,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.replaceEnableDefault = value;
            });
          },
        ),

        // 退出时媒体按钮（对应原项目 XML Line 129-134）
        SwitchListTile(
          title: Text('media_button_on_exit_title'.getString(context)),
          subtitle: Text('media_button_on_exit_summary'.getString(context)),
          value: AppConfig.instance.mediaButtonOnExit,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.mediaButtonOnExit = value;
            });
          },
        ),

        // 媒体按钮朗读（对应原项目 XML Line 136-141）
        SwitchListTile(
          title: Text('read_aloud_by_media_button_title'.getString(context)),
          subtitle: Text(
            'read_aloud_by_media_button_summary'.getString(context),
          ),
          value: AppConfig.instance.readAloudByMediaButton,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.readAloudByMediaButton = value;
            });
          },
        ),

        // 忽略音频焦点（对应原项目 XML Line 143-147）
        SwitchListTile(
          title: Text('ignore_audio_focus_title'.getString(context)),
          subtitle: Text('ignore_audio_focus_summary'.getString(context)),
          value: AppConfig.instance.ignoreAudioFocus,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.ignoreAudioFocus = value;
            });
          },
        ),

        // 自动清除过期（对应原项目 XML Line 149-153）
        SwitchListTile(
          title: Text('auto_clear_expired'.getString(context)),
          subtitle: Text('auto_clear_expired_summary'.getString(context)),
          value: AppConfig.instance.autoClearExpired,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.autoClearExpired = value;
            });
          },
        ),

        // 显示加入书架提示（对应原项目 XML Line 155-159）
        SwitchListTile(
          title: Text('show_add_to_shelf_alert_title'.getString(context)),
          subtitle: Text('show_add_to_shelf_alert_summary'.getString(context)),
          value: AppConfig.instance.showAddToShelfAlert,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.showAddToShelfAlert = value;
            });
          },
        ),

        // 更新目标版本（对应原项目 XML Line 161-169）
        ListTile(
          title: Text('update_to_variant_title'.getString(context)),
          subtitle: Text('update_to_variant_summary'.getString(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showUpdateVariantDialog(),
        ),

        // 显示漫画UI（对应原项目 XML Line 171-175）
        SwitchListTile(
          title: Text('show_manga_ui'.getString(context)),
          value: AppConfig.instance.showMangaUi,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.showMangaUi = value;
            });
          },
        ),

        // Web端口（对应原项目 XML Line 177-180）
        ListTile(
          title: Text('web_port'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('current_port_arg', [AppConfig.instance.webPort]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'web_port'.getString(context),
            currentValue: AppConfig.instance.webPort,
            minValue: 1024,
            maxValue: 60000,
            onSave: (value) async {
              final portChanged = value != AppConfig.instance.webPort;
              setState(() {
                AppConfig.instance.webPort = value;
              });
              // 如果 WebService 正在运行且端口变更，重启服务（对应原项目 OtherConfigFragment.kt Line 175-179）
              if (portChanged && webService.isRunning) {
                await webService.stop();
                final config = WebServiceConfig(httpPort: value, enabled: true);
                await webService.start(config);
                if (mounted) {
                  setState(() {});
                }
              }
            },
          ),
        ),

        // 清除缓存（对应原项目 XML Line 183-186）
        ListTile(
          title: Text('clear_cache'.getString(context)),
          subtitle: Text('clear_cache_summary'.getString(context)),
          trailing: const Icon(Icons.cleaning_services),
          onTap: () => _showClearCacheDialog(viewModel),
        ),

        // 清除 WebView 数据（对应原项目 XML Line 188-192）
        ListTile(
          title: Text('clear_webview_data'.getString(context)),
          subtitle: Text('clear_webview_data_summary'.getString(context)),
          trailing: const Icon(Icons.web),
          onTap: () => _showClearWebViewDataDialog(viewModel),
        ),

        // 压缩数据库（对应原项目 XML Line 194-198）
        ListTile(
          title: Text('shrink_database'.getString(context)),
          subtitle: Text('shrink_database_summary'.getString(context)),
          trailing: const Icon(Icons.storage),
          onTap: () => _showShrinkDatabaseDialog(viewModel),
        ),

        // 线程数（对应原项目 XML Line 200-203）
        ListTile(
          title: Text('threads_num_title'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('current_thread_count_arg', [
              AppConfig.instance.threadCount,
            ]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'threads_num_title'.getString(context),
            currentValue: AppConfig.instance.threadCount,
            minValue: 1,
            maxValue: 999,
            onSave: (value) {
              setState(() {
                AppConfig.instance.threadCount = value;
              });
              // 对应原项目 OtherConfigFragment.kt:172 postEvent(PreferKey.threadCount, "")
              // 通知 MainActivity 调用 viewModel.upPool() 重建线程池
              postEvent(PreferKey.threadCount, '');
            },
          ),
        ),

        // 添加到文本上下文菜单（对应原项目 XML Line 205-210）
        SwitchListTile(
          title: Text('add_to_text_context_menu_t'.getString(context)),
          subtitle: Text('add_to_text_context_menu_s'.getString(context)),
          value: AppConfig.instance.processText,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.processText = value;
            });
          },
        ),

        // 记录日志（对应原项目 XML Line 212-217）
        SwitchListTile(
          title: Text('record_log'.getString(context)),
          subtitle: Text('record_debug_log'.getString(context)),
          value: AppConfig.instance.recordLog,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.recordLog = value;
            });
            // 对应原项目 MyFragment.onSharedPreferenceChanged "recordLog" -> LogUtils.upLevel()
            // 注意：原项目 recordLog 仅控制文件日志的 level（INFO/OFF），不影响控制台日志
            // 控制台日志由 BuildConfig.DEBUG 决定（Flutter 对应 kDebugMode）
            // 不能调用 LogUtils.setEnabled(value)，否则会错误地禁用/启用所有控制台日志
            LogUtils.upLevel();
          },
        ),

        // 记录堆转储（对应原项目 XML Line 219-224）
        SwitchListTile(
          title: Text('record_heap_dump_t'.getString(context)),
          subtitle: Text('record_heap_dump_s'.getString(context)),
          value: AppConfig.instance.recordHeapDump,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.recordHeapDump = value;
            });
          },
        ),

        // 剪贴板监听导入（Flutter 新增功能，原项目无此功能）
        SwitchListTile(
          title: Text('clipboard_import_t'.getString(context)),
          subtitle: Text('clipboard_import_s'.getString(context)),
          value: AppConfig.instance.clipboardImport,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.clipboardImport = value;
            });
          },
        ),
      ],
    );
  }

  /// 获取语言名称
  String _getLanguageName(String code) {
    switch (code) {
      case 'auto':
        return AppI18n.t('flow_sys');
      case 'zh':
        return AppI18n.t('chinese_lang');
      case 'zh_rCN':
        return AppI18n.t('simplified_chinese');
      case 'zh_rTW':
        return AppI18n.t('traditional_chinese');
      case 'en':
        return 'English';
      default:
        return code;
    }
  }

  /// 获取默认首页名称
  String _getHomePageName(String code) {
    switch (code) {
      case 'bookshelf':
        return AppI18n.t('bookshelf');
      case 'discovery':
        return AppI18n.t('discovery');
      case 'rss':
        return AppI18n.t('rss');
      default:
        return code;
    }
  }

  /// 显示语言选择对话框（对应原项目 XML Line 5-10）
  void _showLanguageDialog() {
    final languages = [
      (AppI18n.t('flow_sys'), 'auto'),
      (AppI18n.t('chinese_lang'), 'zh'),
      (AppI18n.t('simplified_chinese'), 'zh_rCN'),
      (AppI18n.t('traditional_chinese'), 'zh_rTW'),
      ('English', 'en'),
    ];

    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('language'.getString(context)),
        children: languages.map((item) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              final changed = AppConfig.instance.language != item.$2;
              if (changed) {
                // 动态切换语言，无需重启应用
                // AppConfig.language setter 会更新 localeNotifier，
                // 触发 LegavaApp 重建 MaterialApp 应用新 locale
                final languageCode = item.$2 == 'auto' ? 'zh' : item.$2;
                AppLocalizationsConfig.changeLanguage(languageCode);
                AppConfig.instance.language = item.$2;
              }
            },
            child: Row(
              children: [
                Expanded(child: Text(item.$1)),
                if (AppConfig.instance.language == item.$2)
                  const Icon(Icons.check, size: 20),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示默认首页选择对话框（对应原项目 XML Line 45-52）
  void _showDefaultHomePageDialog() {
    final pages = [
      (AppI18n.t('bookshelf'), 'bookshelf'),
      (AppI18n.t('discovery'), 'discovery'),
      (AppI18n.t('rss'), 'rss'),
    ];

    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('default_home_page_title'.getString(context)),
        children: pages.map((item) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                AppConfig.instance.defaultHomePage = item.$2;
              });
            },
            child: Row(
              children: [
                Expanded(child: Text(item.$1)),
                if (AppConfig.instance.defaultHomePage == item.$2)
                  const Icon(Icons.check, size: 20),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示更新目标版本选择对话框（对应原项目 XML Line 161-169）
  void _showUpdateVariantDialog() {
    final variants = [
      (AppI18n.t('default_label'), 'default_version'),
      (AppI18n.t('official'), 'official_version'),
      ('Beta', 'beta_release_version'),
      ('BetaA', 'beta_releaseA_version'),
    ];

    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text('update_to_variant_title'.getString(context)),
        children: variants.map((item) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                AppConfig.instance.updateToVariant = item.$2;
              });
            },
            child: Row(
              children: [
                Expanded(child: Text(item.$1)),
                if (AppConfig.instance.updateToVariant == item.$2)
                  const Icon(Icons.check, size: 20),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 显示本地密码设置对话框（对应原项目 OtherConfigFragment.alertLocalPassword Line 321-334）
  Future<void> _showLocalPasswordDialog() async {
    final controller = TextEditingController();
    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('set_local_password'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'password'),
            obscureText: true,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                final password = controller.text.trim();
                if (password.isNotEmpty) {
                  AppConfig.instance.localPassword = password;
                } else {
                  AppConfig.instance.prefs.remove(PreferKey.localPassword);
                }
                Navigator.pop(context);
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示 UserAgent 编辑对话框（对应原项目 OtherConfigFragment.showUserAgentDialog Line 254-271）
  Future<void> _showUserAgentDialog() async {
    final controller = TextEditingController(
      text: AppConfig.instance.userAgent,
    );
    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('user_agent'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: 'UserAgent'),
            maxLines: 3,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isEmpty) {
                  AppConfig.instance.prefs.remove('userAgent');
                } else {
                  AppConfig.instance.userAgent = value;
                }
                Navigator.pop(context);
                setState(() {});
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示书籍存储目录对话框（对应原项目 XML Line 77-80）
  Future<void> _showBookTreeUriDialog() async {
    final controller = TextEditingController(
      text: AppConfig.instance.defaultBookTreeUri ?? '',
    );
    try {
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('book_tree_uri_t'.getString(context)),
          content: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: 'input_directory_path'.getString(context),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                final value = controller.text.trim();
                AppConfig.instance.defaultBookTreeUri = value.isEmpty
                    ? null
                    : value;
                Navigator.pop(context);
                setState(() {});
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  /// 显示数字选择对话框（对应原项目 NumberPickerDialog）
  void _showNumberPickerDialog({
    required String title,
    required int currentValue,
    required int minValue,
    required int maxValue,
    required ValueChanged<int> onSave,
  }) {
    int selectedValue = currentValue;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        if (selectedValue > minValue) {
                          setDialogState(() => selectedValue--);
                        }
                      },
                    ),
                    Container(
                      width: 80,
                      alignment: Alignment.center,
                      child: Text(
                        '$selectedValue',
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        if (selectedValue < maxValue) {
                          setDialogState(() => selectedValue++);
                        }
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              onSave(selectedValue);
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示清除缓存对话框（对应原项目 Line 273-283）
  void _showClearCacheDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('clear_cache'.getString(context)),
        content: Text('confirm_clear_cache'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.clearCache();
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示清除 WebView 数据对话框（对应原项目 Line 294-301）
  void _showClearWebViewDataDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('clear_webview_data'.getString(context)),
        content: Text('confirm_clear_webview_data'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.clearWebViewData();
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示压缩数据库对话框（对应原项目 Line 285-292）
  void _showShrinkDatabaseDialog(ConfigViewModel viewModel) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('shrink_database'.getString(context)),
        content: Text('confirm_shrink_database'.getString(context)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              viewModel.shrinkDatabase();
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示直链上传规则配置对话框（对应原项目 DirectLinkUploadConfig.kt）
  void _showDirectLinkUploadConfig() async {
    // 获取当前配置
    final currentConfig = await DirectLinkUpload.getConfig();
    final defaultRules = await DirectLinkUpload.defaultRules;
    final currentRule = currentConfig != null
        ? UploadRule.fromJson(currentConfig)
        : defaultRules.first;

    final uploadUrlController = TextEditingController(
      text: currentRule.uploadUrl,
    );
    final downloadUrlRuleController = TextEditingController(
      text: currentRule.downloadUrlRule,
    );
    final summaryController = TextEditingController(text: currentRule.summary);
    bool compress = currentRule.compress;

    try {
      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Row(
              children: [
                Text('direct_link_upload_rule'.getString(context)),
                const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (value) async {
                    switch (value) {
                      case 'import_default':
                        _importDefaultRule(ctx, (rule) {
                          uploadUrlController.text = rule.uploadUrl;
                          downloadUrlRuleController.text = rule.downloadUrlRule;
                          summaryController.text = rule.summary;
                          setDialogState(() => compress = rule.compress);
                        });
                        break;
                      case 'copy_rule':
                        _copyRuleToClipboard(ctx);
                        break;
                      case 'paste_rule':
                        _pasteRuleFromClipboard(ctx, (rule) {
                          uploadUrlController.text = rule.uploadUrl;
                          downloadUrlRuleController.text = rule.downloadUrlRule;
                          summaryController.text = rule.summary;
                          setDialogState(() => compress = rule.compress);
                        });
                        break;
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'import_default',
                      child: Text('import_default_rule'.getString(ctx)),
                    ),
                    PopupMenuItem(
                      value: 'copy_rule',
                      child: Text('copy_rule_to_clipboard'.getString(ctx)),
                    ),
                    PopupMenuItem(
                      value: 'paste_rule',
                      child: Text('paste_rule_from_clipboard'.getString(ctx)),
                    ),
                  ],
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: uploadUrlController,
                    decoration: InputDecoration(
                      labelText: 'upload_url_label'.getString(context),
                      hintText: 'input_upload_url'.getString(context),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: downloadUrlRuleController,
                    decoration: InputDecoration(
                      labelText: 'download_url_rule_label'.getString(context),
                      hintText: 'input_download_url_rule'.getString(context),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: summaryController,
                    decoration: InputDecoration(
                      labelText: 'remark_label'.getString(context),
                      hintText: 'input_remark'.getString(context),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    title: Text('compress'.getString(context)),
                    value: compress,
                    onChanged: (value) {
                      setDialogState(() => compress = value);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => _testUploadRule(ctx),
                child: Text('test'.getString(ctx)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('cancel'.getString(ctx)),
              ),
              TextButton(
                onPressed: () async {
                  final uploadUrl = uploadUrlController.text.trim();
                  final downloadUrlRule = downloadUrlRuleController.text.trim();
                  final summary = summaryController.text.trim();

                  if (uploadUrl.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(AppI18n.t('upload_url_can_not_be_empty')),
                      ),
                    );
                    return;
                  }
                  if (downloadUrlRule.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppI18n.t('download_url_rule_can_not_be_empty'),
                        ),
                      ),
                    );
                    return;
                  }
                  if (summary.isEmpty) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(AppI18n.t('summary_can_not_be_empty')),
                      ),
                    );
                    return;
                  }

                  final rule = UploadRule(
                    uploadUrl: uploadUrl,
                    downloadUrlRule: downloadUrlRule,
                    summary: summary,
                    compress: compress,
                  );
                  await DirectLinkUpload.putConfig(rule);
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(AppI18n.t('direct_link_upload_rule_saved')),
                    ),
                  );
                },
                child: Text('confirm'.getString(ctx)),
              ),
            ],
          ),
        ),
      );
    } finally {
      uploadUrlController.dispose();
      downloadUrlRuleController.dispose();
      summaryController.dispose();
    }
  }

  /// 导入默认规则（对应原项目 DirectLinkUploadConfig.importDefault）
  void _importDefaultRule(
    BuildContext dialogContext,
    void Function(UploadRule rule) onSelected,
  ) async {
    final defaultRules = await DirectLinkUpload.defaultRules;
    if (!dialogContext.mounted) return;
    showDialog(
      context: dialogContext,
      builder: (ctx) => SimpleDialog(
        title: Text('select_default_rule'.getString(dialogContext)),
        children: defaultRules.map((rule) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(ctx);
              onSelected(rule);
            },
            child: Text(rule.summary),
          );
        }).toList(),
      ),
    );
  }

  /// 复制规则到剪贴板（对应原项目 DirectLinkUploadConfig.menu_copy_rule）
  void _copyRuleToClipboard(BuildContext dialogContext) async {
    final currentConfig = await DirectLinkUpload.getConfig();
    if (currentConfig != null) {
      final json = jsonEncode(currentConfig);
      Clipboard.setData(ClipboardData(text: json));
      if (dialogContext.mounted) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          SnackBar(content: Text(AppI18n.t('rule_copied_to_clipboard'))),
        );
      }
    }
  }

  /// 从剪贴板粘贴规则（对应原项目 DirectLinkUploadConfig.menu_paste_rule）
  void _pasteRuleFromClipboard(
    BuildContext dialogContext,
    void Function(UploadRule rule) onSelected,
  ) async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboardData == null || clipboardData.text == null) {
        if (dialogContext.mounted) {
          ScaffoldMessenger.of(dialogContext).showSnackBar(
            SnackBar(
              content: Text(AppI18n.t('clipboard_empty_or_invalid_format')),
            ),
          );
        }
        return;
      }

      final json = jsonDecode(clipboardData.text!) as Map<String, dynamic>;
      final rule = UploadRule.fromJson(json);
      onSelected(rule);
    } catch (e) {
      if (dialogContext.mounted) {
        ScaffoldMessenger.of(dialogContext).showSnackBar(
          SnackBar(
            content: Text(AppI18n.t('clipboard_empty_or_invalid_format')),
          ),
        );
      }
    }
  }

  /// 测试上传规则（对应原项目 DirectLinkUploadConfig.test）
  void _testUploadRule(BuildContext dialogContext) async {
    // 获取当前对话框中的输入值
    final currentConfig = await DirectLinkUpload.getConfig();
    final defaultRules = await DirectLinkUpload.defaultRules;
    final currentRule = currentConfig != null
        ? UploadRule.fromJson(currentConfig)
        : defaultRules.first;

    try {
      final result = await DirectLinkUpload.upLoad(
        'test.json',
        '{}',
        'application/json',
        rule: currentRule,
      );
      if (dialogContext.mounted) {
        _showTestResultDialog(dialogContext, result);
      }
    } catch (e) {
      if (dialogContext.mounted) {
        _showTestResultDialog(dialogContext, e.toString());
      }
    }
  }

  /// 显示测试结果对话框（对应原项目 DirectLinkUploadConfig.alertTestResult）
  void _showTestResultDialog(BuildContext dialogContext, String result) {
    showDialog(
      context: dialogContext,
      builder: (ctx) => AlertDialog(
        title: const Text('result'),
        content: SelectableText(result),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: result));
              ScaffoldMessenger.of(ctx).showSnackBar(
                SnackBar(content: Text(AppI18n.t('copied_to_clipboard'))),
              );
            },
            child: Text('copy_label'.getString(ctx)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('confirm'.getString(ctx)),
          ),
        ],
      ),
    );
  }
}
