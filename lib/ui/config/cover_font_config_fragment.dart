/// 默认书名样式设置 - 对应原项目 CoverFontConfigFragment.kt / pref_config_cover_font.xml
///
/// 上游把封面书名/作者的排版配置放在独立子页，本端此前只搬了
/// `coverKeepPunctuation` 一个开关。这里补齐其余 9 项与封面预览，
/// 所有配置都由 [CoverTextStyle] 接进真实绘制器（不是空开关）。
///
/// **默认外观不变**：`coverCustomFontSize` / `coverHorizontal` /
/// `coverTitleAdaptive` 默认关闭（上游 adaptive 默认开，本端绘制器沿用
/// 旧版基准，为免升级后封面突变故默认关），100% 字号 = 原有大字号。
library;

import 'config_tag.dart';
import 'settings_anchor_list.dart';
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/ui/font/font_select_dialog.dart';
import 'package:legava/ui/widget/image/cover_image_view.dart';
import 'package:legava/ui/widget/image/cover_text_style.dart';
import 'package:legava/ui/widget/number/number_picker_dialog.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/font_loader_service.dart';

class CoverFontConfigFragment extends ConsumerStatefulWidget {
  const CoverFontConfigFragment({super.key});

  @override
  ConsumerState<CoverFontConfigFragment> createState() =>
      _CoverFontConfigFragmentState();
}

class _CoverFontConfigFragmentState
    extends ConsumerState<CoverFontConfigFragment> {
  /// 写配置 → 刷新本页 → 通知所有封面重绘
  void _update(void Function() action) {
    action();
    if (mounted) setState(() {});
    CoverTextStyle.notifyChanged();
  }

  @override
  Widget build(BuildContext context) {
    final config = AppConfig.instance;
    return SettingsAnchorList(
      configTag: ConfigTag.coverFontConfig,
      children: [
        // ==================== 封面预览（对应上游 CoverPreviewPreference）====================
        _buildPreview(),
        const Divider(),

        SwitchListTile(
          title: Text('cover_horizontal'.getString(context)),
          subtitle: Text('cover_horizontal_summary'.getString(context)),
          value: config.coverHorizontal,
          onChanged: (v) => _update(() => config.coverHorizontal = v),
        ),
        SwitchListTile(
          title: Text('cover_title_adaptive'.getString(context)),
          subtitle: Text('cover_title_adaptive_summary'.getString(context)),
          value: config.coverTitleAdaptive,
          onChanged: (v) => _update(() => config.coverTitleAdaptive = v),
        ),
        SwitchListTile(
          title: Text('cover_keep_punctuation'.getString(context)),
          subtitle: Text('cover_keep_punctuation_summary'.getString(context)),
          value: config.coverKeepPunctuation,
          onChanged: (v) => _update(() => config.coverKeepPunctuation = v),
        ),

        // 字体文件：长按恢复默认（对应上游菜单 reset）
        ListTile(
          title: Text('cover_font_select'.getString(context)),
          subtitle: Text(
            config.coverFont.isEmpty
                ? AppI18n.t('default_font')
                : config.coverFont.split(Platform.pathSeparator).last,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.font_download_outlined),
          onTap: _selectFont,
          onLongPress: config.coverFont.isEmpty
              ? null
              : () => _update(() => config.coverFont = ''),
        ),

        const Divider(),
        SwitchListTile(
          title: Text('cover_custom_font_size'.getString(context)),
          subtitle: Text('cover_custom_font_size_summary'.getString(context)),
          value: config.coverCustomFontSize,
          onChanged: (v) => _update(() => config.coverCustomFontSize = v),
        ),

        // 4 个字号（上游 dependency=coverCustomFontSize，关闭时置灰）
        _sizeTile(
          titleKey: 'cover_title_large_size',
          value: config.coverTitleLargeSize,
          enabled: config.coverCustomFontSize,
          onSave: (v) => config.coverTitleLargeSize = v,
        ),
        _sizeTile(
          titleKey: 'cover_title_small_size',
          value: config.coverTitleSmallSize,
          enabled: config.coverCustomFontSize,
          onSave: (v) => config.coverTitleSmallSize = v,
        ),
        _sizeTile(
          titleKey: 'cover_author_large_size',
          value: config.coverAuthorLargeSize,
          enabled: config.coverCustomFontSize,
          onSave: (v) => config.coverAuthorLargeSize = v,
        ),
        _sizeTile(
          titleKey: 'cover_author_small_size',
          value: config.coverAuthorSmallSize,
          enabled: config.coverCustomFontSize,
          onSave: (v) => config.coverAuthorSmallSize = v,
        ),
      ],
    );
  }

  Widget _buildPreview() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: ValueListenableBuilder<int>(
        valueListenable: CoverTextStyle.revision,
        builder: (context, revision, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _previewItem(revision, '开源阅读', '开源阅读LegadoTeam'),
            _previewItem(
              revision,
              '开源阅读可以看小说、看漫画、听书',
              '开源阅读',
            ),
          ],
        ),
      ),
    );
  }

  Widget _previewItem(int revision, String name, String author) {
    // key 带上 revision：配置变化后重建 State，让「保留标点」等
    // 在 initState 里读取的配置也立即反映到预览上。
    return CoverImageView(
      key: ValueKey('cover_preview_${revision}_$name'),
      name: name,
      author: author,
      width: 96,
      height: 134,
    );
  }

  Widget _sizeTile({
    required String titleKey,
    required int value,
    required bool enabled,
    required void Function(int) onSave,
  }) {
    return ListTile(
      enabled: enabled,
      title: Text(titleKey.getString(context)),
      trailing: Text('$value%'),
      onTap: enabled
          ? () {
              NumberPickerDialog(context)
                  .setTitle(titleKey.getString(context))
                  .setMinValue(CoverTextStyle.minPercent)
                  .setMaxValue(CoverTextStyle.maxPercent)
                  .setValue(value)
                  .show((picked) => _update(() => onSave(picked)));
            }
          : null,
    );
  }

  Future<void> _selectFont() async {
    await showDialog<void>(
      context: context,
      builder: (_) => FontSelectDialog(callback: _CoverFontCallback(this)),
    );
  }

  void _applyFont(String fontPath) {
    _update(() => AppConfig.instance.coverFont = fontPath);
    if (fontPath.isNotEmpty) {
      // 先把字体装进 Flutter 引擎缓存，再通知封面重绘，
      // 这样 CoverImageView 同步 getFontFamily 就能拿到 family。
      unawaited(FontLoaderService().loadFont(fontPath).then((_) {
        if (mounted) CoverTextStyle.notifyChanged();
      }));
    }
  }
}

class _CoverFontCallback implements FontSelectDialogCallback {
  _CoverFontCallback(this.state);

  final _CoverFontConfigFragmentState state;

  @override
  String get curFontPath => AppConfig.instance.coverFont;

  @override
  void selectFont(String path) {
    state._applyFont(path);
    if (state.mounted) Navigator.of(state.context).pop();
  }
}
