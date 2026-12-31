/// 其他设置页面 - 对应原 Android 项目的 OtherConfigFragment.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'config_tag.dart';
import 'settings_anchor_list.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io'; // Platform（iOS 隐藏自动检查更新开关）

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/models/image_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/constants/prefer_key.dart';
import 'package:legava/helpers/app_freeze_monitor.dart'; // AppFreezeMonitor
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/http/custom_hosts.dart';
import 'package:legava/helpers/event_loop_monitor.dart'; // EventLoopMonitor
import 'package:legava/helpers/direct_link_upload.dart';
import 'package:legava/helpers/download_path_helper.dart';
import 'package:legava/ui/file/internal_directory_picker.dart';
import 'package:legava/services/web_service.dart';
import 'package:legava/utils/sync_http_rust.dart'; // RustSyncHttp.setCustomHosts
import 'package:legava/ui/config/config_view_model.dart';
import 'package:legava/utils/localization_config.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/log_utils.dart';
import 'package:legava/ui/widget/code/code_view.dart'; // 编辑器主题表

import '../video/video_settings_dialog.dart'; // 视频播放设置
import 'check_source_config_dialog.dart';

import 'package:legava/utils/app_toast.dart';

part 'other_config_fragment_parts.dart';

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

    return SettingsAnchorList(
      configTag: ConfigTag.otherConfig,
      children: [
        // ==================== 语言设置（对应原项目 XML Line 5-10）====================
        ListTile(
          title: Text('language'.getString(context)),
          subtitle: Text(_getLanguageName(AppConfig.instance.language)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showLanguageDialog(),
        ),

        // ==================== 同步书籍信息（对应原项目 XML Line 12-19）====================
        //
        // 上游 NameListPreference：标题 + 说明 + 当前值，三档 never / ask / always
        ListTile(
          title: Text('book_metadata_sync'.getString(context)),
          subtitle: Text('book_metadata_sync_summary'.getString(context)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _bookMetadataSyncLabel(AppConfig.instance.bookMetadataSync),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          onTap: _showBookMetadataSyncDialog,
        ),

        // ==================== 主界面设置（对应原项目 XML Line 12-54）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'main_activity'.getString(context),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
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

        // 自动检查软件更新（对应原项目 autoUpdateVariant）
        //
        // 原项目在「其他设置」里，默认开启，每 24 小时检查一次 GitHub 新版本。
        // iOS 上不做应用内更新提示（App Store 版本应走系统更新），
        // 所以该平台隐藏这个开关。
        if (!Platform.isIOS)
          SwitchListTile(
            title: Text('auto_update_variant'.getString(context)),
            subtitle: Text('auto_update_variant_summary'.getString(context)),
            value: AppConfig.instance.autoUpdateVariant,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.autoUpdateVariant = value;
              });
            },
          ),

        // 只更新在读的书（对应原项目 PreferKey.onlyUpdateRead）
        //
        // 上游是 autoRefresh 的**子选项**：仅在自动刷新开启时可见
        //（OtherConfigFragment 里 it.isVisible = AppConfig.autoRefreshBook）。
        if (AppConfig.instance.autoRefreshBook)
          SwitchListTile(
            title: Text('only_update_read'.getString(context)),
            subtitle: Text('only_update_read_summary'.getString(context)),
            value: AppConfig.instance.onlyUpdateRead,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.onlyUpdateRead = value;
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

        // 发现页快速滚动条（对应原项目 XML Line 48-52 showDiscoveryFastScroller）
        SwitchListTile(
          title: Text('show_discovery_fast_scroller'.getString(context)),
          value: AppConfig.instance.showDiscoveryFastScroller,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.showDiscoveryFastScroller = value;
            });
            // 发现页读取该开关决定是否常驻滚动条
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

        // ==================== 代码编辑（对应上游 editFontScale / editAutoWrap / editTheme*）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'code_editor'.getString(context),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),

        // 字号
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'edit_font_scale'.getString(context),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  '${AppConfig.instance.editFontScale}',
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
        ),
        Slider(
          value: AppConfig.instance.editFontScale.toDouble(),
          min: 12,
          max: 24,
          divisions: 12,
          label: '${AppConfig.instance.editFontScale}',
          onChanged: (value) {
            setState(() {
              AppConfig.instance.editFontScale = value.round();
            });
          },
        ),

        // 自动换行
        SwitchListTile(
          title: Text('edit_auto_wrap'.getString(context)),
          subtitle: Text('edit_auto_wrap_summary'.getString(context)),
          value: AppConfig.instance.editAutoWrap,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.editAutoWrap = value;
            });
          },
        ),

        // 自动补全（文档词元，对应上游 editAutoComplete）
        SwitchListTile(
          title: Text('edit_auto_complete'.getString(context)),
          subtitle: Text('edit_auto_complete_summary'.getString(context)),
          value: AppConfig.instance.editAutoComplete,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.editAutoComplete = value;
            });
          },
        ),

        // 主题跟随日夜（对应上游 PreferKey.editTemeAuto，默认关）
        SwitchListTile(
          title: Text('edit_theme_auto'.getString(context)),
          subtitle: Text('edit_theme_auto_summary'.getString(context)),
          value: AppConfig.instance.editTemeAuto,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.editTemeAuto = value;
            });
          },
        ),

        // 浅色 / 深色主题
        ListTile(
          title: Text('edit_theme_light'.getString(context)),
          subtitle: Text(
            kEditorLightThemes[AppConfig.instance.editTheme.clamp(
                  0,
                  kEditorLightThemes.length - 1,
                )]
                .name,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showEditorThemeDialog(dark: false),
        ),
        ListTile(
          title: Text('edit_theme_dark'.getString(context)),
          subtitle: Text(
            kEditorDarkThemes[AppConfig.instance.editThemeDark.clamp(
                  0,
                  kEditorDarkThemes.length - 1,
                )]
                .name,
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showEditorThemeDialog(dark: true),
        ),

        const Divider(),

        // ==================== 其他设置（对应原项目 XML Line 56-226）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'other_setting'.getString(context),
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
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

        // 自定义 Hosts（对应上游 pref_config_other.xml customHosts）
        ListTile(
          key: const ValueKey('custom_hosts'),
          title: Text('custom_hosts'.getString(context)),
          subtitle: Text(
            AppConfig.instance.customHosts.isEmpty
                ? 'custom_hosts_summary'.getString(context)
                : AppConfig.instance.customHosts,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.dns_outlined),
          onTap: () => _showCustomHostsDialog(),
        ),

        // Web 与 MCP 访问令牌（对应原项目 XML jsSourceApiToken）
        ListTile(
          title: Text('web_service_token'.getString(context)),
          subtitle: Text(
            AppConfig.instance.jsSourceApiToken == null
                ? 'web_service_token_summary'.getString(context)
                : 'web_service_token_configured'.getString(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.vpn_key),
          onTap: () => _showWebServiceTokenDialog(),
        ),

        // 访问令牌保护开关（对应原项目 XML jsSourceApiTokenRequired，默认开启）
        SwitchListTile(
          title: Text('web_service_token_required'.getString(context)),
          subtitle: Text(
            'web_service_token_required_summary'.getString(context),
          ),
          value: AppConfig.instance.jsSourceApiTokenRequired,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.jsSourceApiTokenRequired = value;
            });
          },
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

        // Web服务唤醒锁：wakelock_plus 支持全平台，不再限定 Android
        SwitchListTile(
          title: Text('web_service_wake_lock'.getString(context)),
          subtitle: Text('web_service_wake_lock_summary'.getString(context)),
          value: AppConfig.instance.webServiceWakeLock,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.webServiceWakeLock = value;
            });
            unawaited(webService.applyWakeLockSetting(value));
          },
        ),

        // 书籍存储目录（对应原项目 XML Line 77-80）
        ListTile(
          title: Text('book_tree_uri_t'.getString(context)),
          subtitle: Text('book_tree_uri_s'.getString(context)),
          trailing: const Icon(Icons.folder),
          onTap: () => _showBookTreeUriDialog(),
        ),

        // 下载保存目录（Flutter 新增：原项目固定用系统下载目录）
        ListTile(
          title: Text('download_path_title'.getString(context)),
          subtitle: FutureBuilder<String>(
            future: _downloadPathDisplay(),
            builder: (context, snapshot) => Text(
              snapshot.data ?? 'download_path_default'.getString(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          trailing: const Icon(Icons.folder),
          onTap: () => _showDownloadPathDialog(),
        ),

        // 书源编辑最大行数（对应原项目 XML Line 82-84）
        ListTile(
          title: Text('source_edit_text_max_line'.getString(context)),
          subtitle: Text(
            I18nFmt.sourceEditTextMaxLineSummaryArg(
              AppConfig.instance.sourceEditMaxLine,
            ),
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
            unawaited(
              showDialog(
                context: context,
                builder: (context) => const CheckSourceConfigDialog(),
              ),
            );
          },
        ),

        // 直链上传规则（对应原项目 XML Line 90-93）
        ListTile(
          title: Text('direct_link_upload_rule'.getString(context)),
          subtitle: Text('direct_link_upload_rule_summary'.getString(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            unawaited(_showDirectLinkUploadConfig());
          },
        ),

        // （已移除）原项目 XML Line 95-105 的 Cronet 与「抗锯齿」两个开关：
        // - Cronet 是 Android Chromium 网络栈，Flutter 端无对应实现，开关永不生效；
        // - 「抗锯齿」在 Flutter 端无任何绘制代码读取该配置。
        // 二者均属「能改但永不生效」的空开关，故移除而非保留。

        // 位图缓存大小（对应原项目 XML Line 107-110）
        ListTile(
          title: Text('bitmap_cache_size'.getString(context)),
          subtitle: Text(
            I18nFmt.currentMaxCacheArg(AppConfig.instance.bitmapCacheSize),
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
              unawaited(ImageProviderManager.updateCacheSize(value));
            },
          ),
        ),

        // 图片保留数量（对应原项目 XML Line 112-115）
        ListTile(
          title: Text('image_retain_number'.getString(context)),
          subtitle: Text(
            I18nFmt.retainReadChaptersArg(AppConfig.instance.imageRetainNum),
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
            I18nFmt.preDownloadSummaryArg(AppConfig.instance.preDownloadNum),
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

        // 音频缓存目录（跨平台等价上游 SAF 音频缓存文件夹选择）
        ListTile(
          title: Text('audio_cache_folder_title'.getString(context)),
          subtitle: Text(
            AppConfig.instance.audioCacheFolder ??
                'audio_cache_folder_default'.getString(context),
          ),
          trailing: const Icon(Icons.folder_open),
          onTap: _showAudioCacheFolderDialog,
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

        // 视频设置（对应原项目 XML Line 203-205 videoSetting）
        // 上游：`PreferKey.videoSetting -> showDialogFragment(SettingsDialog(...))`
        ListTile(
          title: Text('video_setting'.getString(context)),
          // 上游 video_setting_summary：说明该入口包含哪些配置
          subtitle: Text('video_setting_summary'.getString(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => unawaited(showVideoSettingsDialog(context)),
        ),

        // Web端口（对应原项目 XML Line 177-180）
        ListTile(
          title: Text('web_port'.getString(context)),
          subtitle: Text(I18nFmt.currentPortArg(AppConfig.instance.webPort)),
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

        // MCP 端口（对应原项目 PreferKey.mcpPort / NumberPickerDialog）
        ListTile(
          title: Text('mcp_port'.getString(context)),
          subtitle: Text(I18nFmt.currentPortArg(AppConfig.instance.mcpPort)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showNumberPickerDialog(
            title: 'mcp_port'.getString(context),
            currentValue: AppConfig.instance.mcpPort,
            minValue: 1024,
            maxValue: 65530,
            onSave: (value) async {
              final portChanged = value != AppConfig.instance.mcpPort;
              setState(() {
                AppConfig.instance.mcpPort = value;
              });
              // 上游改端口后 McpService.restart；本端 MCP 是独立端口的
              // 独立 server，只需重启它，不动 Web 服务。
              if (portChanged && webService.isRunning) {
                await webService.restartMcpServer();
                if (mounted) setState(() {});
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
            I18nFmt.currentThreadCountArg(AppConfig.instance.threadCount),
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

        // JS 错误详情（本端新增，原项目没有这个开关）
        //
        // 关闭（默认）：只输出引擎原文「≡JS执行失败: <原文>」，与原项目一致。
        // 打开：额外输出出错行源码、函数是否有定义、缺函数排查方向。
        // 用于排查依赖 Packages.java.* 的第三方 jsLib。
        SwitchListTile(
          title: Text('js_error_detail'.getString(context)),
          subtitle: Text('js_error_detail_summary'.getString(context)),
          value: AppConfig.instance.jsErrorDetail,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.jsErrorDetail = value;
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
            unawaited(LogUtils.upLevel());
            // 对应原项目 OtherConfigFragment L266-270：开启 recordLog 时
            // 一并初始化 AppFreezeMonitor 与 DispatchersMonitor（本端为
            // EventLoopMonitor）。两者内部都受 recordLog 守卫，重复调用安全。
            if (value) {
              AppFreezeMonitor().init();
              EventLoopMonitor().init();
            }
          },
        ),

        // 记录 HTTP 请求（对应原项目 XML Line 269-271 recordHttpLog）
        //
        // 开启后所有书源/网络请求会进入内存环形缓冲，供 MCP 的
        // get_http_logs / get_http_log 查询（HttpLogInterceptor 受它控制）。
        SwitchListTile(
          title: Text('record_http_log'.getString(context)),
          value: AppConfig.instance.recordHttpLog,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.recordHttpLog = value;
            });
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

        // 剪贴板监听导入开关已移至「我的」页 Web 服务下方
      ],
    );
  }

  /// 获取语言名称
  ///
  /// 各国语言**一律用其自身的语言显示**（自称），不随当前应用语言变化：
  /// 否则在英文界面下会看到 "Chinese" / "Japanese" 这类译名，
  /// 用户反而更难辨认自己的母语。
  ///
  /// 唯一例外是「跟随系统」(auto)，该项是描述「行为」而非某个语言，
  /// 因此需要跟随当前界面语言。
  String _getLanguageName(String code) {
    switch (code) {
      case 'auto':
        return AppI18n.t('flow_sys');
      case 'zh':
        return '中文';
      case 'zh_rCN':
        return '简体中文';
      case 'zh_rTW':
        return '繁體中文';
      case 'zh_rHK':
        return '繁體中文（香港）';
      case 'en':
        return 'English';
      case 'ja':
        return '日本語';
      case 'vi':
        return 'Tiếng Việt';
      case 'pt':
        return 'Português';
      case 'es':
        return 'Español';
      default:
        return code;
    }
  }

  /// 获取默认首页名称
  String _getHomePageName(String code) {
    switch (code) {
      case 'bookshelf':
        return AppI18n.t('bookshelf');
      case 'explore':
      case 'discovery':
        return AppI18n.t('discovery');
      case 'rss':
        return AppI18n.t('rss');
      case 'my':
        return AppI18n.t('my');
      default:
        return code;
    }
  }

  /// 选择代码编辑器主题（对应上游 ChangeThemeDialog）
  void _showEditorThemeDialog({required bool dark}) {
    final options = dark ? kEditorDarkThemes : kEditorLightThemes;
    final current = dark
        ? AppConfig.instance.editThemeDark
        : AppConfig.instance.editTheme;
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text(
            (dark ? 'edit_theme_dark' : 'edit_theme_light').getString(
              dialogContext,
            ),
          ),
          children: [
            for (var i = 0; i < options.length; i++)
              SimpleDialogOption(
                onPressed: () {
                  setState(() {
                    if (dark) {
                      AppConfig.instance.editThemeDark = i;
                    } else {
                      AppConfig.instance.editTheme = i;
                    }
                  });
                  Navigator.pop(dialogContext);
                },
                child: Row(
                  children: [
                    Expanded(child: Text(options[i].name)),
                    if (current == i) const Icon(Icons.check, size: 20),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 「同步书籍信息」当前值的显示名（对应上游 arrays 的 entryValues）
  String _bookMetadataSyncLabel(String value) {
    return switch (value) {
      'always' => 'book_metadata_sync_always'.getString(context),
      'ask' => 'book_metadata_sync_ask'.getString(context),
      _ => 'book_metadata_sync_never'.getString(context),
    };
  }

  /// 选择同步方式（对应上游 NameListPreference）
  void _showBookMetadataSyncDialog() {
    const options = ['never', 'ask', 'always'];
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text('book_metadata_sync'.getString(dialogContext)),
          children: options.map((value) {
            return SimpleDialogOption(
              onPressed: () {
                AppConfig.instance.bookMetadataSync = value;
                Navigator.pop(dialogContext);
                setState(() {});
              },
              child: Row(
                children: [
                  Expanded(child: Text(_bookMetadataSyncLabel(value))),
                  if (AppConfig.instance.bookMetadataSync == value)
                    const Icon(Icons.check, size: 20),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// 显示语言选择对话框（对应原项目 XML Line 5-10）
  ///
  /// 原项目 R.array.language 只提供 auto/zh/tw/en 四项，但 res/values-*
  /// 实际有 8 种语言资源。既然 ja / vi / pt / es / zh_rHK 的翻译文件齐备，
  /// 这里一并提供，否则这些语言虽存在却无从选择。
  void _showLanguageDialog() {
    // 只声明语言代码，显示名称统一由 _getLanguageName 提供，
    // 避免列表与名称两处维护产生不一致。
    const languageCodes = [
      'auto',
      'zh',
      'zh_rCN',
      'zh_rTW',
      'zh_rHK',
      'en',
      'ja',
      'vi',
      'pt',
      'es',
    ];

    unawaited(
      showDialog(
        context: context,
        builder: (context) => SimpleDialog(
          title: Text('language'.getString(context)),
          children: languageCodes.map((code) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.pop(context);
                final changed = AppConfig.instance.language != code;
                if (changed) {
                  // 动态切换语言，无需重启应用
                  // AppConfig.language setter 会更新 localeNotifier，
                  // 触发 LegavaApp 重建 MaterialApp 应用新 locale
                  // 直接传设置值：auto 由 changeLanguage 内部解析为系统语言
                  // （原先这里写死成 'zh'，导致「跟随系统」实际总是简体中文）
                  AppLocalizationsConfig.changeLanguage(code);
                  AppConfig.instance.language = code;
                }
              },
              child: Row(
                children: [
                  Expanded(child: Text(_getLanguageName(code))),
                  if (AppConfig.instance.language == code)
                    const Icon(Icons.check, size: 20),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// 显示默认首页选择对话框（对应原项目 XML Line 45-52）
  void _showDefaultHomePageDialog() {
    // 值与 AppArrays.defaultHomePageValue / MainActivity._upHomePage 一致。
    final pages = [
      (AppI18n.t('bookshelf'), 'bookshelf'),
      (AppI18n.t('discovery'), 'explore'),
      (AppI18n.t('rss'), 'rss'),
      (AppI18n.t('my'), 'my'),
    ];

    unawaited(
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

    unawaited(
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
      ),
    );
  }

  /// 显示 UserAgent 编辑对话框（对应原项目 OtherConfigFragment.showUserAgentDialog Line 254-271）
  Future<void> _showUserAgentDialog() =>
      _showUserAgentDialogImpl(context: context, state: this);

  /// 显示自定义 Hosts 编辑对话框（对应原项目 customHosts Preference）
  Future<void> _showCustomHostsDialog() =>
      _showCustomHostsDialogImpl(context: context, state: this);

  /// 显示 Web 与 MCP 访问令牌编辑对话框（对应原项目 OtherConfigFragment jsSourceApiToken）
  Future<void> _showWebServiceTokenDialog() =>
      _showWebServiceTokenDialogImpl(context: context, state: this);

  /// 显示书籍存储目录对话框（对应原项目 XML Line 77-80）
  Future<void> _showBookTreeUriDialog() =>
      _showBookTreeUriDialogImpl(context: context, state: this);

  /// 显示数字选择对话框（对应原项目 NumberPickerDialog）
  void _showNumberPickerDialog({
    required String title,
    required int currentValue,
    required int minValue,
    required int maxValue,
    required ValueChanged<int> onSave,
  }) => _showNumberPickerDialogImpl(
    context: context,
    title: title,
    currentValue: currentValue,
    minValue: minValue,
    maxValue: maxValue,
    onSave: onSave,
  );

  /// 显示清除缓存对话框（对应原项目 Line 273-283）
  void _showClearCacheDialog(ConfigViewModel viewModel) =>
      _showClearCacheDialogImpl(context: context, viewModel: viewModel);

  /// 显示清除 WebView 数据对话框（对应原项目 Line 294-301）
  void _showClearWebViewDataDialog(ConfigViewModel viewModel) =>
      _showClearWebViewDataDialogImpl(context: context, viewModel: viewModel);

  /// 显示压缩数据库对话框（对应原项目 Line 285-292）
  void _showShrinkDatabaseDialog(ConfigViewModel viewModel) =>
      _showShrinkDatabaseDialogImpl(context: context, viewModel: viewModel);

  /// 显示直链上传规则配置对话框（对应原项目 DirectLinkUploadConfig.kt）
  Future<void> _showDirectLinkUploadConfig() =>
      _showDirectLinkUploadConfigImpl(context: context, state: this);

  /// 导入默认规则（对应原项目 DirectLinkUploadConfig.importDefault）
  Future<void> _importDefaultRule(
    BuildContext dialogContext,
    void Function(UploadRule rule) onSelected,
  ) async {
    final defaultRules = await DirectLinkUpload.defaultRules;
    if (!dialogContext.mounted) return;
    unawaited(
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
      ),
    );
  }

  /// 复制规则到剪贴板（对应原项目 DirectLinkUploadConfig.menu_copy_rule）
  Future<void> _copyRuleToClipboard(BuildContext dialogContext) async {
    final currentConfig = await DirectLinkUpload.getConfig();
    if (currentConfig != null) {
      final json = jsonEncode(currentConfig);
      unawaited(Clipboard.setData(ClipboardData(text: json)));
      if (dialogContext.mounted) {
        AppToast.showMessage(AppI18n.t('rule_copied_to_clipboard'));
      }
    }
  }

  /// 从剪贴板粘贴规则（对应原项目 DirectLinkUploadConfig.menu_paste_rule）
  Future<void> _pasteRuleFromClipboard(
    BuildContext dialogContext,
    void Function(UploadRule rule) onSelected,
  ) async {
    try {
      final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
      if (clipboardData == null || clipboardData.text == null) {
        if (dialogContext.mounted) {
          AppToast.showMessage(AppI18n.t('clipboard_empty_or_invalid_format'));
        }
        return;
      }

      final json = jsonDecode(clipboardData.text!) as Map<String, dynamic>;
      final rule = UploadRule.fromJson(json);
      onSelected(rule);
    } catch (e) {
      if (dialogContext.mounted) {
        AppToast.showMessage(AppI18n.t('clipboard_empty_or_invalid_format'));
      }
    }
  }

  /// 测试上传规则（对应原项目 DirectLinkUploadConfig.test）
  Future<void> _testUploadRule(BuildContext dialogContext) async {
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
  void _showTestResultDialog(BuildContext dialogContext, String result) =>
      _showTestResultDialogImpl(context: dialogContext, result: result);

  /// 供分片文件在回调中触发重建（避免在 part 中直接调用受保护的 setState）
  void _requestRebuild() {
    if (mounted) setState(() {});
  }

  /// 设置项中显示的下载目录：用户自定义则用自定义值，否则显示默认位置
  Future<String> _downloadPathDisplay() async {
    final custom = AppConfig.instance.downloadPath;
    if (custom != null && custom.trim().isNotEmpty) return custom.trim();
    return DownloadPathHelper.defaultDownloadPath();
  }

  /// 选择下载保存目录
  Future<void> _showDownloadPathDialog() async {
    final current = await _downloadPathDisplay();

    if (!mounted) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('download_path_title'.getString(dialogContext)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('download_path_summary'.getString(dialogContext)),
            const SizedBox(height: 8),
            Text(
              current,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          // 恢复默认：清除自定义值，回到 exe 目录下 download / 系统下载目录
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: Text('restore_default'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () async {
              final path = await pickDirectory(dialogContext);
              if (dialogContext.mounted) Navigator.pop(dialogContext, path);
            },
            child: Text('select_folder_to_save'.getString(dialogContext)),
          ),
        ],
      ),
    );

    if (selected == null) return;
    AppConfig.instance.downloadPath = selected.isEmpty ? null : selected;
    if (mounted) setState(() {});
  }

  Future<void> _showAudioCacheFolderDialog() async {
    final current = AppConfig.instance.audioCacheFolder ?? '';
    if (!mounted) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('audio_cache_folder_title'.getString(dialogContext)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('audio_cache_folder_summary'.getString(dialogContext)),
            const SizedBox(height: 8),
            Text(
              current.isEmpty
                  ? 'audio_cache_folder_default'.getString(dialogContext)
                  : current,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, ''),
            child: Text('restore_default'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.getString(dialogContext)),
          ),
          TextButton(
            onPressed: () async {
              final path = await pickDirectory(dialogContext);
              if (dialogContext.mounted) Navigator.pop(dialogContext, path);
            },
            child: Text('select_folder_to_save'.getString(dialogContext)),
          ),
        ],
      ),
    );
    if (selected == null) return;
    AppConfig.instance.audioCacheFolder = selected.isEmpty ? null : selected;
    if (mounted) setState(() {});
  }
}
