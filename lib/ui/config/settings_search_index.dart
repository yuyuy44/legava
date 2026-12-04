/// 设置页搜索索引 - 对应上游 2026/08/20
/// 「其它、主题、备份、封面和启动页设置支持按标题、摘要和分类搜索」
library;

import 'package:legava/ui/config/config_tag.dart';

/// 设置搜索条目
class SettingsSearchEntry {
  /// 标题 i18n key
  final String titleKey;

  /// 摘要 i18n key（可空，参与搜索匹配）
  final String? subtitleKey;

  /// 所属设置页（对应上游"分类"）
  final String configTag;

  const SettingsSearchEntry({
    required this.titleKey,
    this.subtitleKey,
    required this.configTag,
  });
}

/// 全部设置条目（标题/摘要/分类均可搜索）
///
/// 覆盖其它/主题/备份/封面/启动页五个设置页的主要条目。
const List<SettingsSearchEntry> settingsSearchIndex = [
  // ==================== 其它设置 ====================
  SettingsSearchEntry(titleKey: 'language', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(
    titleKey: 'book_metadata_sync',
    subtitleKey: 'book_metadata_sync_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'code_editor',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'edit_font_scale',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'edit_auto_wrap',
    subtitleKey: 'edit_auto_wrap_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'edit_auto_complete',
    subtitleKey: 'edit_auto_complete_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'edit_theme_auto',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'edit_theme_light',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'edit_theme_dark',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'pt_auto_refresh',
    subtitleKey: 'ps_auto_refresh',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'default_open_last_read',
    subtitleKey: 'ps_default_read',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'show_discovery',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(titleKey: 'show_rss', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(
    titleKey: 'default_home_page',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'set_local_password',
    subtitleKey: 'set_local_password_summary',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(titleKey: 'user_agent', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(
    titleKey: 'web_service_wake_lock',
    subtitleKey: 'web_service_wake_lock_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'book_tree_uri_t',
    subtitleKey: 'book_tree_uri_s',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'source_edit_text_max_line',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'check_source_config',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'direct_link_upload_rule',
    subtitleKey: 'direct_link_upload_rule_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'bitmap_cache_size',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'image_retain_number',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'pre_download',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'replace_enable_default_t',
    subtitleKey: 'replace_enable_default_s',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'media_button_on_exit_title',
    subtitleKey: 'media_button_on_exit_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'read_aloud_by_media_button_title',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'ignore_audio_focus_title',
    subtitleKey: 'ignore_audio_focus_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'auto_clear_expired',
    subtitleKey: 'auto_clear_expired_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'show_add_to_shelf_alert_title',
    subtitleKey: 'show_add_to_shelf_alert_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'update_to_variant_title',
    subtitleKey: 'update_to_variant_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'show_manga_ui',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(titleKey: 'web_port', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'mcp_port', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(
    titleKey: 'web_service_token',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'clear_cache',
    subtitleKey: 'clear_cache_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'clear_webview_data',
    subtitleKey: 'clear_webview_data_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'shrink_database',
    subtitleKey: 'shrink_database_summary',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'threads_num_title',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'record_log',
    subtitleKey: 'record_debug_log',
    configTag: ConfigTag.otherConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'record_heap_dump_t',
    subtitleKey: 'record_heap_dump_s',
    configTag: ConfigTag.otherConfig,
  ),

  // ==================== 主题设置 ====================
  SettingsSearchEntry(
    titleKey: 'change_app_icon',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'welcome_style',
    subtitleKey: 'welcome_style_summary',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'navigation_bar_shadow',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(titleKey: 'font_size', configTag: ConfigTag.themeConfig),
  SettingsSearchEntry(
    titleKey: 'cover_setting',
    subtitleKey: 'cover_setting_summary',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'theme_list',
    subtitleKey: 'theme_list_summary',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'primary_color',
    subtitleKey: 'day_primary_color',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'accent_color',
    subtitleKey: 'day_accent_color',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'background_color',
    subtitleKey: 'day_background_color',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'bottom_bar_color',
    subtitleKey: 'day_bottom_bar_color',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'background_image',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'save_theme_config',
    subtitleKey: 'save_day_theme_summary',
    configTag: ConfigTag.themeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'restore_default_theme',
    subtitleKey: 'restore_default_theme_summary',
    configTag: ConfigTag.themeConfig,
  ),

  // ==================== 备份与恢复 ====================
  SettingsSearchEntry(
    titleKey: 'web_dav_url',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'web_dav_account',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'web_dav_pw',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(titleKey: 'sub_dir', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(
    titleKey: 'webdav_device_name',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'backup',
    subtitleKey: 'backup_summary',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'restore',
    subtitleKey: 'restore_summary',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'select_restore_file',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'sync_book_progress_t',
    subtitleKey: 'sync_book_progress_s',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'sync_book_progress_plus_t',
    subtitleKey: 'sync_book_progress_plus_s',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'only_latest_backup_t',
    subtitleKey: 'only_latest_backup_s',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'auto_check_new_backup_t',
    subtitleKey: 'auto_check_new_backup_s',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'restore_ignore',
    subtitleKey: 'restore_ignore_summary',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'backup_path',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'lan_backup_transfer',
    configTag: ConfigTag.backupConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'menu_import_old_version',
    subtitleKey: 'import_old_summary',
    configTag: ConfigTag.backupConfig,
  ),

  // ==================== 封面设置 ====================
  SettingsSearchEntry(
    titleKey: 'use_default_cover',
    subtitleKey: 'use_default_cover_s',
    configTag: ConfigTag.coverConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'wifi_only',
    subtitleKey: 'wifi_only_summary',
    configTag: ConfigTag.coverConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'cover_rule',
    subtitleKey: 'cover_rule_summary',
    configTag: ConfigTag.coverConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'default_cover',
    configTag: ConfigTag.coverConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'cover_show_name',
    subtitleKey: 'cover_show_name_summary',
    configTag: ConfigTag.coverConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'cover_show_author',
    subtitleKey: 'cover_show_author_summary',
    configTag: ConfigTag.coverConfig,
  ),

  // ==================== 启动页设置 ====================
  SettingsSearchEntry(
    titleKey: 'custom_welcome_t',
    subtitleKey: 'custom_welcome_summary',
    configTag: ConfigTag.welcomeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'show_welcome_text',
    subtitleKey: 'welcome_text',
    configTag: ConfigTag.welcomeConfig,
  ),
  SettingsSearchEntry(
    titleKey: 'show_welcome_icon',
    subtitleKey: 'show_default_book_icon',
    configTag: ConfigTag.welcomeConfig,
  ),
  // 补登记：设置页里有控件、此前索引漏掉的条目（护栏测试会锁住）
  SettingsSearchEntry(titleKey: 'show_discovery_fast_scroller', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'js_error_detail', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'bottom_bar_height', configTag: ConfigTag.themeConfig),
  SettingsSearchEntry(titleKey: 'bottom_bar_icon_size', configTag: ConfigTag.themeConfig),
  SettingsSearchEntry(titleKey: 'web_service_token_required', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'allow_insecure_https', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'download_path_title', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'video_setting', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'record_http_log', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'switch_theme_mode', configTag: ConfigTag.themeConfig),
  SettingsSearchEntry(titleKey: 'backup_keep_count', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'webdav_book_auto_upload', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'auto_backup_t', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'auto_backup_interval_t', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'auto_backup_webdav_t', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'backup_scope', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'cover_font_config', configTag: ConfigTag.coverConfig),
  SettingsSearchEntry(titleKey: 'cover_keep_punctuation', configTag: ConfigTag.coverConfig),
  SettingsSearchEntry(titleKey: 'welcome_show_time', subtitleKey: 'welcome_show_time_summary', configTag: ConfigTag.welcomeConfig),
  SettingsSearchEntry(titleKey: 'auto_update_variant', subtitleKey: 'auto_update_variant_summary', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'only_update_read', subtitleKey: 'only_update_read_summary', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'backup_content', subtitleKey: 'backup_content_summary', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'read_record_cover_day', subtitleKey: 'read_record_cover_summary', configTag: ConfigTag.coverConfig),
  SettingsSearchEntry(titleKey: 'read_record_cover_night', subtitleKey: 'read_record_cover_summary', configTag: ConfigTag.coverConfig),
  SettingsSearchEntry(titleKey: 'webdav_book_auto_restore_t', subtitleKey: 'webdav_book_auto_restore_s', configTag: ConfigTag.backupConfig),
  SettingsSearchEntry(titleKey: 'cover_author_large_size', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_author_small_size', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_custom_font_size', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_font_select', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_horizontal', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_title_adaptive', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_title_large_size', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'cover_title_small_size', configTag: ConfigTag.coverFontConfig),
  SettingsSearchEntry(titleKey: 'custom_hosts', subtitleKey: 'custom_hosts_summary', configTag: ConfigTag.otherConfig),
  SettingsSearchEntry(titleKey: 'bottom_bar_skin', subtitleKey: 'bottom_bar_skin_summary', configTag: ConfigTag.themeConfig),
];
