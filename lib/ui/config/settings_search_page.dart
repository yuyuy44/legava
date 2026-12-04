/// 设置搜索页 - 对应上游 2026/08/20
/// 「其它、主题、备份、封面和启动页设置支持按标题、摘要和分类搜索」
library;

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:legava/ui/widget/empty_view.dart'; // EmptyView（统一空态）

import 'package:legava/ui/config/config_activity.dart';
import 'package:legava/ui/config/config_tag.dart';
import 'package:legava/ui/config/settings_anchor_list.dart';
import 'package:legava/ui/config/settings_search_index.dart';
import 'package:legava/utils/app_i18n.dart';

/// 设置搜索页
class SettingsSearchPage extends StatefulWidget {
  const SettingsSearchPage({super.key});

  @override
  State<SettingsSearchPage> createState() => _SettingsSearchPageState();
}

class _SettingsSearchPageState extends State<SettingsSearchPage> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 分类（设置页）显示名
  String _categoryLabel(String configTag) {
    switch (configTag) {
      case ConfigTag.otherConfig:
        return AppI18n.t('other_setting');
      case ConfigTag.themeConfig:
        return AppI18n.t('theme_setting');
      case ConfigTag.backupConfig:
        return AppI18n.t('backup_restore');
      case ConfigTag.coverConfig:
        return AppI18n.t('cover_setting');
      case ConfigTag.coverFontConfig:
        return AppI18n.t('cover_font_config');
      case ConfigTag.welcomeConfig:
        return AppI18n.t('welcome_setting');
      default:
        return '';
    }
  }

  List<SettingsSearchEntry> _results() {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return const [];
    return settingsSearchIndex.where((entry) {
      // 桌面端主题页隐藏了更换图标入口，搜索结果也要同步过滤，
      // 否则点进去滚动定位找不到目标项
      if (entry.titleKey == 'change_app_icon' &&
          !(Platform.isAndroid || Platform.isIOS)) {
        return false;
      }
      final title = AppI18n.t(entry.titleKey).toLowerCase();
      final subtitle = entry.subtitleKey == null
          ? ''
          : AppI18n.t(entry.subtitleKey!).toLowerCase();
      final category = _categoryLabel(entry.configTag).toLowerCase();
      return title.contains(query) ||
          subtitle.contains(query) ||
          category.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final results = _results();
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: AppI18n.t('search'),
            border: InputBorder.none,
            hintStyle: TextStyle(
              color: Theme.of(context).appBarTheme.foregroundColor
                  ?.withValues(alpha: 0.7),
            ),
          ),
          // 保留 fallback：自定义主题没设 foregroundColor 时仍可读
          style: TextStyle(
            color:
                Theme.of(context).appBarTheme.foregroundColor ??
                Theme.of(context).colorScheme.onSurface,
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
        actions: [
          if (_query.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () {
                _searchController.clear();
                setState(() => _query = '');
              },
            ),
        ],
      ),
      body: _query.trim().isEmpty
          ? _buildHint()
          : results.isEmpty
          ? _buildEmpty()
          : ListView.builder(
              itemCount: results.length,
              itemBuilder: (context, index) {
                final entry = results[index];
                return ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(AppI18n.t(entry.titleKey)),
                  subtitle: Text(_categoryLabel(entry.configTag)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    // 对应上游 scrollToPreference：把目标标题交给设置页的
                    // SettingsAnchorList，进入后滚动并高亮具体设置项，
                    // 而不是只跳到整页顶部让用户自己找。
                    SettingsScrollTarget.request(
                      configTag: entry.configTag,
                      title: AppI18n.t(entry.titleKey),
                    );
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) =>
                            ConfigActivity(configTag: entry.configTag),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildHint() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          AppI18n.t('settings_search_hint'),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }

  Widget _buildEmpty() {
    return EmptyView(text: AppI18n.t('settings_search_empty'));
  }
}
