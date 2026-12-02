import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_drop/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart'; // getTemporaryDirectory
import 'package:legava/constants/event_bus.dart';
import 'package:legava/constants/app_log.dart' as app_log;
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart' as theme_config_helper;
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/http/http_helper.dart';
import 'package:legava/helpers/default_data.dart';
import 'package:legava/helpers/read/review_icon_loader.dart';
import 'package:legava/helpers/storage/export_file.dart';
import 'package:legava/utils/app_i18n.dart'; // AppI18n
import 'package:legava/utils/color_utils.dart';
import 'package:legava/utils/md5_utils.dart';
import 'package:legava/utils/zip_utils.dart';
import 'package:legava/utils/app_paths.dart'; // AppPaths
import 'package:legava/ui/widget/mouse_drag_scroll.dart';

import 'bg_adapter.dart';
import 'read_style_preview.dart';

/// 背景文本配置对话框 - 对应原 Android 项目的 BgTextConfigDialog.kt
///
/// 对齐原项目 dialog_read_bg_text.xml 布局：
/// 1. 配置名称编辑 (tvName + ivEdit)
/// 2. 恢复预设按钮 (tvRestore)
/// 3. 暗色状态栏图标开关 (swDarkStatusIcon)
/// 4. 下划线开关 (swUnderline)
/// 5. 文字颜色选择 (tvTextColor)
/// 6. 背景颜色选择 (tvBgColor)
/// 7. 导入配置 (ivImport)
/// 8. 导出配置 (ivExport)
/// 9. 删除配置 (ivDelete)
/// 10. 背景透明度滑块 (sbBgAlpha)
/// 11. 背景图片横向列表 (recyclerView)
class BgTextConfigDialog extends StatefulWidget {
  /// 配置索引
  final int configIndex;

  const BgTextConfigDialog({super.key, required this.configIndex});

  @override
  State<BgTextConfigDialog> createState() => _BgTextConfigDialogState();
}

class _BgTextConfigDialogState extends State<BgTextConfigDialog> {
  late Config _config;
  late bool _isEditingName;
  late TextEditingController _nameController;
  late TextEditingController _reviewIconSvgController;
  late FocusNode _nameFocusNode;

  /// 预设背景颜色列表（对应原项目 assets/bg 中的颜色项）
  static const List<Color> _presetBgColors = [
    Color(0xFFFFFFFF), // 白色
    Color(0xFFEEEEEE), // 浅灰
    Color(0xFFC0EDC6), // 浅绿（微信读书）
    Color(0xFFDDC090), // 浅棕
    Color(0xFFC2D8AA), // 绿色
    Color(0xFFDBB8E2), // 紫色
    Color(0xFFABCEE0), // 蓝色
    Color(0xFFFCE4EC), // 粉色
    Color(0xFFFFF9C4), // 黄色
    Color(0xFF000000), // 黑色（夜间）
    Color(0xFF3C3F43), // 深灰（夜间）
  ];

  /// 背景图片适配器（对应原项目 `private val adapter by lazy { BgAdapter(...) }`）
  ///
  /// 管理 `assets/bg/` 目录下的背景图片文件名列表。
  final BgAdapter _bgAdapter = BgAdapter();

  /// 预设文字颜色列表
  static const List<Color> _presetTextColors = [
    Color(0xFF000000), // 黑色
    Color(0xFF3E3D3B), // 深灰
    Color(0xFF0B0B0B), // 微信读书
    Color(0xFF3E3422), // 棕色
    Color(0xFF596C44), // 绿色
    Color(0xFF68516C), // 紫色
    Color(0xFF3D4C54), // 蓝色
    Color(0xFFADADAD), // 浅灰（夜间）
    Color(0xFFFFFFFF), // 白色（夜间）
    Color(0xFFDCDFE1), // 浅色（夜间）
    Color(0xFF88C16F), // 亮绿（夜间）
  ];

  @override
  void initState() {
    super.initState();
    _isEditingName = false;
    _nameController = TextEditingController();
    _nameFocusNode = FocusNode();
    _reviewIconSvgController = TextEditingController(
      text: ReadBookConfig().reviewIconSvg,
    );
    _loadConfig();
    // 加载 assets/bg/ 目录下的背景图片文件名
    // 对应原项目 BgTextConfigDialog.kt Line 161-163:
    //   requireContext().assets.list("bg")?.let { adapter.setItems(it.toList()) }
    unawaited(_loadAssetBackgrounds());
  }

  /// 加载 assets/bg/ 目录下的背景图片文件名
  Future<void> _loadAssetBackgrounds() async {
    await _bgAdapter.loadAssetBackgrounds();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nameFocusNode.dispose();
    _reviewIconSvgController.dispose();
    super.dispose();
  }

  /// 加载当前配置
  void _loadConfig() {
    final index = widget.configIndex.clamp(
      0,
      ReadBookConfig.configList.length - 1,
    );
    _config = ReadBookConfig.configList[index];
    _nameController.text = _config.name;
  }

  /// 获取当前主题的背景颜色值
  Color _getCurBgColor() {
    final bgStr = _config.curBgStr();
    if (bgStr.startsWith('#')) {
      try {
        final hex = bgStr.substring(1);
        if (hex.length == 6) {
          return Color(0xFF000000 | int.parse(hex, radix: 16));
        }
        return Color(int.parse(hex, radix: 16));
      } catch (_) {}
    }
    return const Color(0xFFEEEEEE);
  }

  /// 获取当前主题的文字颜色值
  Color _getCurTextColor() {
    return Color(_config.curTextColor());
  }

  /// 获取当前主题的暗色状态栏图标
  bool _getCurDarkStatusIcon() {
    if (AppConfig.instance.isEInkMode) {
      return _config.darkStatusIconEInk;
    } else if (AppConfig.instance.isNightTheme) {
      return _config.darkStatusIconNight;
    } else {
      return _config.darkStatusIcon;
    }
  }

  /// 设置当前主题的暗色状态栏图标
  void _setCurDarkStatusIcon(bool value) {
    if (AppConfig.instance.isEInkMode) {
      _config.darkStatusIconEInk = value;
    } else if (AppConfig.instance.isNightTheme) {
      _config.darkStatusIconNight = value;
    } else {
      _config.darkStatusIcon = value;
    }
  }

  /// 设置当前主题的背景字符串
  void _setCurBgStr(String value) {
    if (AppConfig.instance.isEInkMode) {
      _config.bgStrEInk = value;
    } else if (AppConfig.instance.isNightTheme) {
      _config.bgStrNight = value;
    } else {
      _config.bgStr = value;
    }
  }

  /// 设置当前主题的背景类型
  void _setCurBgType(int value) {
    if (AppConfig.instance.isEInkMode) {
      _config.bgTypeEInk = value;
    } else if (AppConfig.instance.isNightTheme) {
      _config.bgTypeNight = value;
    } else {
      _config.bgType = value;
    }
  }

  /// 设置当前主题的文字颜色
  void _setCurTextColor(String value) {
    // 必须走 Config.setCurTextColor(int)：它同步维护 _textColorInt* 缓存。
    // 直接写 textColor 字符串时，curTextColor() 仍返回首次解析的旧缓存值，
    // 表现就是「点颜色不出现 √、阅读页文字颜色也不变」。
    final hex = value.startsWith('#') ? value.substring(1) : value;
    int? argb;
    try {
      argb = hex.length <= 6
          ? 0xFF000000 | int.parse(hex, radix: 16)
          : int.parse(hex, radix: 16);
    } catch (_) {
      argb = null;
    }
    if (argb == null) return;
    _config.setCurTextColor(argb);
  }

  /// 通知配置变更并保存
  void _notifyConfigChanged([List<int>? upCodes]) {
    unawaited(ReadBookConfig.saveConfigList());
    unawaited(ReadBookConfig.upBg());
    postEvent(EventBus.upConfig, upCodes ?? [1, 2]);
    setState(() {});
  }

  /// 获取主题强调色（与 read_menu / more_config_dialog 一致）
  /// 对应原项目 accentColor（ThemeStore.accentColor）
  Color _getAccentColor() =>
      Color(theme_config_helper.ThemeConfig.getAccentColor());

  /// 获取底部背景色（对应原项目 context.bottomBackground）
  Color _getBottomBackgroundColor() {
    return Color(AppConfig.instance.curBottomBackgroundColor);
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目: 文本使用 @color/primaryText
    // 对应 Flutter ColorUtils.getPrimaryTextColor(isLight)
    final dialogBgColor = _getBottomBackgroundColor();
    final isLight = !ColorUtils.isDarkColor(dialogBgColor);
    final dialogTextColor = ColorUtils.getPrimaryTextColor(isLight);

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: (Platform.isWindows || Platform.isMacOS)
                ? MediaQuery.of(context).size.height / 2
                : double.infinity,
          ),
          child: Material(
            color: dialogBgColor,
            // 对应原项目 BaseDialogFragment: 平面矩形，无圆角
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部标题栏（固定在顶部，不随内容滚动）
                  _buildTitleBar(dialogTextColor),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 配置内容区域
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // 恢复预设按钮（对应原项目 tvRestore）
                                _buildRestoreButton(dialogTextColor),

                                const SizedBox(height: 8),

                                // 暗色状态栏图标开关（对应原项目 swDarkStatusIcon）
                                _buildDarkStatusIconSwitch(dialogTextColor),

                                // 下划线开关（对应原项目 swUnderline，图片书籍时隐藏）
                                if (!ReadBookConfig.isComic)
                                  _buildUnderlineSwitch(dialogTextColor),

                                // 章节序号与标题分行开关（对应原项目 swSplitChapterTitle）
                                if (!ReadBookConfig.isComic)
                                  _buildSplitChapterTitleSwitch(
                                    dialogTextColor,
                                  ),

                                const SizedBox(height: 8),

                                // 文字颜色选择（对应原项目 tvTextColor）
                                _buildTextColorRow(dialogTextColor),

                                const SizedBox(height: 8),

                                // 强调文字颜色（对应原项目 tvTextAccentColor）
                                _buildAccentColorRow(dialogTextColor),

                                const SizedBox(height: 8),

                                // 背景颜色选择（对应原项目 tvBgColor）
                                _buildBgColorRow(dialogTextColor),

                                const SizedBox(height: 8),

                                // 背景透明度滑块（对应原项目 sbBgAlpha）
                                _buildBgAlphaSlider(dialogTextColor),

                                const SizedBox(height: 12),

                                // 背景图片横向列表（对应原项目 recyclerView）
                                _buildBgImageList(dialogTextColor),

                                // 段评图标 SVG 与缩放（对应上游 BgTextConfigDialog 的
                                // tvReviewIconSvg / showReviewIconSvgEditor / reviewIconScale）
                                if (!ReadBookConfig.isComic)
                                  _buildReviewIconSection(dialogTextColor),
                              ],
                            ),
                          ),

                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建顶部标题栏（对应原项目 tvName + ivEdit + ivDelete + ivImport + ivExport）
  Widget _buildTitleBar(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        children: [
          // 样式预览
          IconButton(
            icon: Icon(Icons.visibility_outlined, color: textColor, size: 20),
            tooltip: 'read_style_preview'.getString(context),
            onPressed: () => showReadStylePreview(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          const SizedBox(width: 4),
          // 关闭按钮（强调色 + 圆形底色，便于快速定位）
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: _getAccentColor().withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: 16, color: _getAccentColor()),
            ),
            onPressed: () => Navigator.pop(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
          ),
          const SizedBox(width: 4),
          // 配置名称（对应原项目 tvName + ivEdit）
          Expanded(
            child: _isEditingName
                ? TextField(
                    controller: _nameController,
                    focusNode: _nameFocusNode,
                    style: TextStyle(color: textColor, fontSize: 16),
                    decoration: InputDecoration(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    onSubmitted: (_) => _finishEditingName(),
                  )
                : GestureDetector(
                    onTap: _startEditingName,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            _config.name.isEmpty
                                ? 'unnamed'.getString(context)
                                : _config.name,
                            style: TextStyle(
                              color: textColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.edit,
                          color: textColor.withValues(alpha: 0.6),
                          size: 16,
                        ),
                      ],
                    ),
                  ),
          ),
          // 导入配置（对应原项目 ivImport）
          IconButton(
            icon: Icon(
              Icons.file_download,
              color: textColor.withValues(alpha: 0.7),
              size: 20,
            ),
            onPressed: _importConfig,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'import_config'.getString(context),
          ),
          // 导出配置（对应原项目 ivExport）
          IconButton(
            icon: Icon(
              Icons.file_upload,
              color: textColor.withValues(alpha: 0.7),
              size: 20,
            ),
            onPressed: _exportConfig,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'export_config'.getString(context),
          ),
          // 删除配置（对应原项目 ivDelete）
          IconButton(
            icon: Icon(
              Icons.delete_outline,
              color: textColor.withValues(alpha: 0.7),
              size: 20,
            ),
            onPressed: _deleteConfig,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            tooltip: 'delete_config'.getString(context),
          ),
        ],
      ),
    );
  }

  /// 构建恢复预设按钮（对应原项目 tvRestore）
  Widget _buildRestoreButton(Color textColor) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        icon: const Icon(Icons.restore, size: 16),
        label: Text('restore_preset'.getString(context)),
        onPressed: _restorePreset,
        style: OutlinedButton.styleFrom(
          foregroundColor: textColor,
          side: BorderSide(color: textColor.withValues(alpha: 0.3)),
          padding: const EdgeInsets.symmetric(vertical: 6),
        ),
      ),
    );
  }

  /// 构建暗色状态栏图标开关（对应原项目 swDarkStatusIcon）
  Widget _buildDarkStatusIconSwitch(Color textColor) {
    return SwitchListTile(
      title: Text(
        'dark_status_icon_title'.getString(context),
        style: TextStyle(color: textColor, fontSize: 14),
      ),
      subtitle: Text(
        'dark_status_icon_summary'.getString(context),
        style: TextStyle(color: textColor.withValues(alpha: 0.6), fontSize: 12),
      ),
      value: _getCurDarkStatusIcon(),
      onChanged: (value) {
        _setCurDarkStatusIcon(value);
        _notifyConfigChanged([0, 1, 2]);
      },
      dense: true,
      contentPadding: EdgeInsets.zero,
    );
  }

  /// 段评图标设置（SVG 模板 + 缩放，对应上游 BgTextConfigDialog 的同名区块）
  Widget _buildReviewIconSection(Color textColor) {
    final config = ReadBookConfig();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          AppI18n.t('review_icon_svg'),
          style: TextStyle(color: textColor, fontSize: 13),
        ),
        const SizedBox(height: 4),
        // SVG 模板库（对应上游 BgTextConfigDialog.showReviewIconTemplates）
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _showReviewIconTemplates,
            icon: const Icon(Icons.collections_outlined, size: 18),
            label: Text(AppI18n.t('review_icon_templates_title')),
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          controller: _reviewIconSvgController,
          maxLines: 3,
          style: TextStyle(color: textColor, fontSize: 12),
          decoration: const InputDecoration(
            isDense: true,
            hintText: '<svg ...>{{count}}</svg>',
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.all(8),
          ),
          onSubmitted: (_) => _saveReviewIconSvg(),
          onEditingComplete: _saveReviewIconSvg,
        ),
        Row(
          children: [
            Text(
              AppI18n.t('review_icon_scale'),
              style: TextStyle(color: textColor, fontSize: 12),
            ),
            Expanded(
              child: Slider(
                value: config.reviewIconScale.toDouble().clamp(50, 200),
                min: 50,
                max: 200,
                divisions: 15,
                label: '${config.reviewIconScale}%',
                onChanged: (value) {
                  config.reviewIconScale = value.round();
                  ReviewIconLoader.clear();
                  _notifyConfigChanged([6, 9, 11]);
                },
              ),
            ),
            Text(
              '${config.reviewIconScale}%',
              style: TextStyle(color: textColor, fontSize: 12),
            ),
          ],
        ),
      ],
    );
  }

  /// 段评 SVG 模板库（对应上游 showReviewIconTemplates）
  ///
  /// 点击套用、长按删除，底部按钮把当前 SVG 另存为命名模板。
  Future<void> _showReviewIconTemplates() async {
    final config = ReadBookConfig();
    final templates = List<ReviewIconSvgTemplate>.from(
      config.reviewIconSvgTemplates,
    );
    if (!mounted) return;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('review_icon_templates_title')),
        content: SizedBox(
          width: double.maxFinite,
          child: templates.isEmpty
              ? Text(AppI18n.t('review_icon_template_no_svg'))
              : GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisExtent: 72,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: templates.length,
                  itemBuilder: (context, index) {
                    final template = templates[index];
                    return InkWell(
                      onTap: () => Navigator.of(ctx).pop('apply:$index'),
                      onLongPress: () => Navigator.of(ctx).pop('delete:$index'),
                      child: Card(
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(
                              template.name.isEmpty
                                  ? AppI18n.t('review_icon_template_unnamed')
                                  : template.name,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('save'),
            child: Text(AppI18n.t('review_icon_template_save')),
          ),
        ],
      ),
    );

    if (action == null || !mounted) return;
    if (action.startsWith('apply:')) {
      final index = int.tryParse(action.substring(6));
      if (index == null || index >= templates.length) return;
      final svg = templates[index].svg;
      _reviewIconSvgController.text = svg;
      _saveReviewIconSvg();
    } else if (action.startsWith('delete:')) {
      final index = int.tryParse(action.substring(7));
      if (index == null || index >= templates.length) return;
      config.removeReviewIconSvgTemplate(templates[index].svg);
      unawaited(ReadBookConfig.saveConfigList());
      _notifyConfigChanged([6, 9, 11]);
    } else if (action == 'save') {
      final svg = _reviewIconSvgController.text.trim();
      if (svg.isEmpty) {
        app_log.AppLog().put(
          AppI18n.t('review_icon_template_no_svg'),
          toast: true,
        );
        return;
      }
      final nameController = TextEditingController(
        text: AppI18n.t(
          'review_icon_template_default_name',
        ).replaceFirst('%1\$d', '${config.reviewIconSvgTemplates.length + 1}'),
      );
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(AppI18n.t('review_icon_template_name')),
          content: TextField(
            controller: nameController,
            decoration: InputDecoration(
              labelText: AppI18n.t('review_icon_template_name'),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(AppI18n.t('cancel')),
            ),
            TextButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(nameController.text.trim()),
              child: Text(AppI18n.t('ok')),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty || !mounted) return;
      config.putReviewIconSvgTemplate(name, svg);
      unawaited(ReadBookConfig.saveConfigList());
      _notifyConfigChanged([6, 9, 11]);
    }
  }

  void _saveReviewIconSvg() {
    ReadBookConfig().reviewIconSvg = _reviewIconSvgController.text.trim();
    ReviewIconLoader.clear();
    _notifyConfigChanged([6, 9, 11]);
  }

  /// 构建下划线开关（对应原项目 swUnderline）
  Widget _buildUnderlineSwitch(Color textColor) {
    return Column(
      children: [
        SwitchListTile(
          title: Text(
            'text_underline'.getString(context),
            style: TextStyle(color: textColor, fontSize: 14),
          ),
          subtitle: Text(
            'text_underline_summary'.getString(context),
            style: TextStyle(
              color: textColor.withValues(alpha: 0.6),
              fontSize: 12,
            ),
          ),
          value: _config.underline,
          onChanged: (value) {
            _config.underline = value;
            _notifyConfigChanged([6, 9, 11]);
          },
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        // 线型：实线 / 虚线（对应上游 01/13 线型增强）
        SwitchListTile(
          title: Text(
            'text_underline_dashed'.getString(context),
            style: TextStyle(color: textColor, fontSize: 14),
          ),
          value: _config.underlineDashed,
          onChanged: _config.underline
              ? (value) {
                  _config.underlineDashed = value;
                  _notifyConfigChanged([6, 9, 11]);
                }
              : null,
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        // 线型选择（对应上游 UNDERLINE_MODE_* 体系：实线/虚线/点线/双线/波浪/双虚线）
        // 选了线型会同步回旧的 underline / underlineDashed 两个布尔，
        // 保证仍读旧字段的代码看到一致状态。
        ListTile(
          title: Text(
            'text_underline_style'.getString(context),
            style: TextStyle(color: textColor, fontSize: 14),
          ),
          trailing: DropdownButton<int>(
            value: _config.underlineMode,
            items:
                [
                      (1, 'highlight_underline_solid'),
                      (2, 'highlight_underline_dashed'),
                      (3, 'highlight_underline_dotted'),
                      (4, 'highlight_underline_double'),
                      (5, 'highlight_underline_wavy'),
                      (6, 'highlight_underline_double_dashed'),
                    ]
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.$1,
                        child: Text(
                          e.$2.getString(context),
                          style: TextStyle(color: textColor, fontSize: 14),
                        ),
                      ),
                    )
                    .toList(),
            onChanged: _config.underline
                ? (value) {
                    if (value == null) return;
                    _config.underlineMode = value;
                    _config.underline = true;
                    _config.underlineDashed = value == 2 || value == 6;
                    _notifyConfigChanged([6, 9, 11]);
                  }
                : null,
            isDense: true,
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        // 粗细（对应上游 underlineWidth 0..10，默认 1）
        ListTile(
          title: Text(
            'text_underline_width'.getString(context),
            style: TextStyle(color: textColor, fontSize: 14),
          ),
          subtitle: Slider(
            value: _config.underlineWidth,
            min: 0.5,
            max: 10,
            divisions: 19,
            label: _config.underlineWidth.toStringAsFixed(1),
            onChanged: _config.underline
                ? (value) {
                    _config.underlineWidth = value;
                    _notifyConfigChanged([6, 9, 11]);
                  }
                : null,
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
        // 距离（对应上游 underlineDistance 0..30，默认 4）
        ListTile(
          title: Text(
            'text_underline_distance'.getString(context),
            style: TextStyle(color: textColor, fontSize: 14),
          ),
          subtitle: Slider(
            value: _config.underlineDistance,
            min: 0,
            max: 30,
            divisions: 30,
            label: _config.underlineDistance.toStringAsFixed(0),
            onChanged: _config.underline
                ? (value) {
                    _config.underlineDistance = value;
                    _notifyConfigChanged([6, 9, 11]);
                  }
                : null,
          ),
          dense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ],
    );
  }

  /// 构建章节序号与标题分行开关（对应原项目 swSplitChapterTitle）
  ///
  /// 开启后「第一章 标题名」分两行排版：第一行序号，第二行名称
  Widget _buildSplitChapterTitleSwitch(Color textColor) {
    return SwitchListTile(
      title: Text(
        'split_chapter_title'.getString(context),
        style: TextStyle(color: textColor, fontSize: 14),
      ),
      value: _config.splitChapterTitle,
      onChanged: (value) {
        _config.splitChapterTitle = value;
        // 标题行数变化会改变分页结果，需重排样式并重载内容
        _notifyConfigChanged([2, 5]);
      },
      dense: true,
      contentPadding: EdgeInsets.zero,
    );
  }

  /// 构建文字颜色选择行（对应原项目 tvTextColor）
  Widget _buildTextColorRow(Color textColor) {
    final curColor = _getCurTextColor();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'text_color'.getString(context),
              style: TextStyle(color: textColor, fontSize: 13),
            ),
            const Spacer(),
            // 当前颜色预览
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: curColor,
                border: Border.all(color: textColor.withValues(alpha: 0.3)),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // 预设颜色网格
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _presetTextColors.map((color) {
            final isSelected = _colorMatch(color, curColor);
            return GestureDetector(
              onTap: () => _setTextColor(color),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(
                    color: isSelected
                        ? _getAccentColor()
                        : textColor.withValues(alpha: 0.2),
                    width: isSelected ? 2.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: isSelected
                    ? Icon(
                        Icons.check,
                        size: 16,
                        color: _isColorLight(color)
                            ? Colors.black
                            : Colors.white,
                      )
                    : null,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        // 自定义颜色按钮（对应原项目 ColorPickerDialog）
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.color_lens, size: 16),
            label: Text('custom_color'.getString(context)),
            onPressed: () => _showCustomColorPicker(curColor, _setTextColor),
            style: OutlinedButton.styleFrom(
              foregroundColor: textColor,
              side: BorderSide(color: textColor.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
          ),
        ),
      ],
    );
  }

  /// 强调文字颜色（朗读中/搜索结果高亮，对应上游 tvTextAccentColor）
  Widget _buildAccentColorRow(Color textColor) {
    final curColor = Color(ReadBookConfig().textAccentColor);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(
            AppI18n.t('accent_color'),
            style: TextStyle(color: textColor, fontSize: 13),
          ),
          const Spacer(),
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: curColor,
              border: Border.all(color: textColor.withValues(alpha: 0.3)),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.color_lens, size: 16),
            label: Text(AppI18n.t('custom_color')),
            style: OutlinedButton.styleFrom(
              foregroundColor: textColor,
              side: BorderSide(color: textColor.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
            onPressed: () => _showCustomColorPicker(curColor, (color) {
              ReadBookConfig.durConfig.setCurTextAccentColor(color.toARGB32());
              unawaited(ReadBookConfig.saveConfigList());
              _notifyConfigChanged([6, 9, 11]);
            }),
          ),
        ],
      ),
    );
  }

  /// 构建背景颜色选择行（对应原项目 tvBgColor）
  Widget _buildBgColorRow(Color textColor) {
    final curColor = _getCurBgColor();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'bg_color'.getString(context),
              style: TextStyle(color: textColor, fontSize: 13),
            ),
            const Spacer(),
            // 当前颜色预览
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: curColor,
                border: Border.all(color: textColor.withValues(alpha: 0.3)),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // 预设颜色网格
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _presetBgColors.map((color) {
            final isSelected = _colorMatch(color, curColor);
            return GestureDetector(
              onTap: () => _setBgColor(color),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: color,
                  border: Border.all(
                    color: isSelected
                        ? _getAccentColor()
                        : textColor.withValues(alpha: 0.2),
                    width: isSelected ? 2.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: isSelected
                    ? Icon(
                        Icons.check,
                        size: 16,
                        color: _isColorLight(color)
                            ? Colors.black
                            : Colors.white,
                      )
                    : null,
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 8),
        // 自定义颜色按钮（对应原项目 ColorPickerDialog）
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            icon: const Icon(Icons.color_lens, size: 16),
            label: Text('custom_color'.getString(context)),
            onPressed: () => _showCustomColorPicker(curColor, _setBgColor),
            style: OutlinedButton.styleFrom(
              foregroundColor: textColor,
              side: BorderSide(color: textColor.withValues(alpha: 0.3)),
              padding: const EdgeInsets.symmetric(vertical: 6),
            ),
          ),
        ),
      ],
    );
  }

  /// 构建背景透明度滑块（对应原项目 sbBgAlpha，范围 0-100）
  Widget _buildBgAlphaSlider(Color textColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'bg_alpha'.getString(context),
              style: TextStyle(color: textColor, fontSize: 13),
            ),
            const Spacer(),
            Text(
              '${_config.bgAlpha}%',
              style: TextStyle(color: textColor, fontSize: 13),
            ),
          ],
        ),
        Slider(
          value: _config.bgAlpha.toDouble(),
          max: 100,
          divisions: 100,
          onChanged: (value) {
            _config.bgAlpha = value.toInt();
            _notifyConfigChanged([1, 2]);
          },
        ),
      ],
    );
  }

  /// 构建背景图片横向列表（对应原项目 recyclerView）
  ///
  /// 第一项是"选择图片"按钮，后续为预设背景色块，最后为 `assets/bg/` 目录下的背景图片。
  ///
  /// 对应原项目 BgTextConfigDialog.kt Line 147-163:
  /// ```kotlin
  /// recyclerView.adapter = adapter
  /// adapter.addHeaderView { ... }  // "选择图片"按钮
  /// requireContext().assets.list("bg")?.let { adapter.setItems(it.toList()) }
  /// ```
  Widget _buildBgImageList(Color textColor) {
    final curBgType = _config.curBgType();
    final curBgStr = _config.curBgStr();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'background_image'.getString(context),
          style: TextStyle(color: textColor, fontSize: 13),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 80,
          child: MouseDragScroll(
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              // 0: "选择图片"按钮, 1: 间隔, 2..: 预设色块 + 背景图片
              itemCount:
                  2 + _presetBgColors.length + _bgAdapter.bgFileNames.length,
              itemBuilder: (context, index) {
                if (index == 0) {
                  // "选择图片"按钮（对应原项目 recyclerView addHeaderView）
                  return _buildAddImageItem(textColor);
                }
                if (index == 1) {
                  return const SizedBox(width: 8);
                }
                final presetIndex = index - 2;
                if (presetIndex < _presetBgColors.length) {
                  // 预设背景色块
                  final color = _presetBgColors[presetIndex];
                  final isSelected =
                      curBgType == 0 && _colorStrMatch(color, curBgStr);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => _setBgColor(color),
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: color,
                          border: Border.all(
                            color: isSelected
                                ? _getAccentColor()
                                : textColor.withValues(alpha: 0.2),
                            width: isSelected ? 2.5 : 1,
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  );
                }
                // assets/bg/ 目录下的背景图片（对应原项目 adapter.setItems）
                final fileIndex = presetIndex - _presetBgColors.length;
                final fileName = _bgAdapter.bgFileNames[fileIndex];
                final isSelected = curBgType == 1 && curBgStr == fileName;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => _setBgAsset(fileName),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isSelected
                                  ? _getAccentColor()
                                  : textColor.withValues(alpha: 0.2),
                              width: isSelected ? 2.5 : 1,
                            ),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: Image.asset(
                              BgAdapter.getAssetPath(fileName),
                              cacheWidth: 112,
                              fit: BoxFit.cover,
                              width: 56,
                              height: 56,
                              errorBuilder: (context, error, stackTrace) =>
                                  Container(
                                    width: 56,
                                    height: 56,
                                    color: const Color(0xFFEEEEEE),
                                    child: Icon(
                                      Icons.broken_image,
                                      size: 20,
                                      color: textColor.withValues(alpha: 0.4),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        SizedBox(
                          width: 56,
                          child: Text(
                            BgAdapter.getDisplayName(fileName),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: textColor.withValues(alpha: 0.7),
                              fontSize: 9,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// 构建"选择图片"按钮（对应原项目 recyclerView 第一项）
  Widget _buildAddImageItem(Color textColor) {
    return GestureDetector(
      onTap: _pickCustomImage,
      child: Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          border: Border.all(color: textColor.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate, color: textColor, size: 20),
            const SizedBox(height: 2),
            Text(
              'select_image_short'.getString(context),
              style: TextStyle(color: textColor, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== 操作方法 ====================

  /// 开始编辑配置名称
  void _startEditingName() {
    setState(() {
      _isEditingName = true;
      _nameController.text = _config.name;
      _nameController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _nameController.text.length,
      );
    });
    _nameFocusNode.requestFocus();
  }

  /// 完成编辑配置名称
  void _finishEditingName() {
    final newName = _nameController.text.trim();
    if (newName.isNotEmpty) {
      _config.name = newName;
      _notifyConfigChanged([1, 2]);
    }
    setState(() => _isEditingName = false);
  }

  /// 恢复预设（对应原项目 tvRestore.setOnClickListener）
  ///
  /// 弹出选择器让用户选择预设布局（对应原项目 selector 弹窗）
  /// 从 DefaultData.readConfigs 恢复当前索引的预设配置
  Future<void> _restorePreset() async {
    final presetConfigs = await DefaultData.readConfigs;
    final layoutNames = presetConfigs.map((e) => e.name).toList();

    if (!mounted) return;

    // 对应原项目: context?.selector("选择预设布局", layoutNames)
    final selectedIndex = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(AppI18n.t('select_preset_layout')),
        children: layoutNames.asMap().entries.map((entry) {
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, entry.key),
            child: Text(entry.value),
          );
        }).toList(),
      ),
    );

    if (selectedIndex == null || !mounted) return;
    if (selectedIndex < 0 || selectedIndex >= presetConfigs.length) return;

    final preset = presetConfigs[selectedIndex];
    // 保留 name 不变，恢复其他属性
    final name = _config.name;
    _config.bgStr = preset.bgStr;
    _config.bgStrNight = preset.bgStrNight;
    _config.bgStrEInk = preset.bgStrEInk;
    _config.bgType = preset.bgType;
    _config.bgTypeNight = preset.bgTypeNight;
    _config.bgTypeEInk = preset.bgTypeEInk;
    _config.textColor = preset.textColor;
    _config.textColorNight = preset.textColorNight;
    _config.textColorEInk = preset.textColorEInk;
    // curTextColor() 有延迟缓存，直接改字符串后必须重新解析，
    // 否则「恢复预设」只换背景、文字颜色不动
    _config.resetColorCache();
    _config.darkStatusIcon = preset.darkStatusIcon;
    _config.darkStatusIconNight = preset.darkStatusIconNight;
    _config.darkStatusIconEInk = preset.darkStatusIconEInk;
    _config.bgAlpha = preset.bgAlpha;
    _config.underline = preset.underline;
    _config.underlineDashed = preset.underlineDashed;
    _config.name = name;
    _notifyConfigChanged([0, 1, 2, 5]);
  }

  /// 设置文字颜色
  void _setTextColor(Color color) {
    _setCurTextColor(_colorToHex(color));
    _notifyConfigChanged([1, 2, 5]);
  }

  /// 设置背景颜色
  void _setBgColor(Color color) {
    _setCurBgStr(_colorToHex(color));
    _setCurBgType(0);
    _notifyConfigChanged([1, 2, 5]);
  }

  /// 设置 Assets 背景图片
  ///
  /// 对应原项目 BgAdapter.kt Line 42-45:
  /// ```kotlin
  /// ReadBookConfig.durConfig.setCurBg(1, it)  // bgType=1 表示 assets 图片
  /// postEvent(EventBus.UP_CONFIG, arrayListOf(1))
  /// ```
  ///
  /// [fileName] assets/bg/ 目录下的图片文件名
  void _setBgAsset(String fileName) {
    _setCurBgStr(fileName);
    _setCurBgType(1);
    _notifyConfigChanged([1, 2, 5]);
  }

  /// 选择自定义图片作为背景（对应原项目 recyclerView 第一项点击 + setBgFromUri）
  Future<void> _pickCustomImage() async {
    try {
      // 使用 file_selector 选择图片文件（对应原项目 selectBgImage.launch IMAGE 模式）
      final typeGroup = XTypeGroup(
        label: AppI18n.t('image_file'),
        extensions: const ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'gif'],
      );
      final xFile = await openFile(acceptedTypeGroups: [typeGroup]);
      if (xFile == null) return;

      final filePath = xFile.path;
      final file = File(filePath);
      if (!await file.exists()) return;

      // 读取文件字节，计算 MD5 作为文件名（对应原项目 MD5Utils.md5Encode + suffix）
      final bytes = await file.readAsBytes();
      final suffix = filePath.substring(filePath.lastIndexOf('.'));
      final fileName = '${MD5Utils.md5EncodeBytes(bytes)}$suffix';

      // 获取 bg 目录路径并复制文件（对应原项目 externalFiles/bg/fileName）
      final bgDir = Directory(await AppPaths.bgDir);
      if (!await bgDir.exists()) {
        await bgDir.create(recursive: true);
      }
      final bgPath = '${bgDir.path}/$fileName';

      // 如果目标文件不存在，复制过去
      if (!await File(bgPath).exists()) {
        await file.copy(bgPath);
      }

      // 设置当前背景为图片类型（对应原项目 ReadBookConfig.durConfig.setCurBg(2, fileName)）
      _setCurBgType(2);
      _setCurBgStr(bgPath);
      _notifyConfigChanged([1, 2, 5]);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.selectBgImageFailed(e)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 导入配置（对应原项目 ivImport.setOnClickListener + selectImportDoc + importConfig）
  ///
  /// 支持从 ZIP 文件或 URL 导入配置
  Future<void> _importConfig() async {
    // 弹出选择对话框：文件导入 / 网络导入（对应原项目 selectImportDoc 的 otherActions）
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(AppI18n.t('import_config')),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'file'),
            child: ListTile(
              leading: const Icon(Icons.folder_open),
              title: Text(AppI18n.t('import_from_file')),
              subtitle: Text(AppI18n.t('select_zip_config_file')),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'url'),
            child: ListTile(
              leading: const Icon(Icons.language),
              title: Text(AppI18n.t('import_on_line')),
              subtitle: Text(AppI18n.t('import_from_url')),
            ),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (result == 'file') {
      await _importFromFile();
    } else if (result == 'url') {
      await _importFromUrl();
    }
  }

  /// 从 ZIP 文件导入配置（对应原项目 importConfig(uri)）
  Future<void> _importFromFile() async {
    try {
      final typeGroup = XTypeGroup(
        label: AppI18n.t('zip_file'),
        extensions: const ['zip'],
      );
      final xFile = await openFile(acceptedTypeGroups: [typeGroup]);
      if (xFile == null) return;

      final bytes = await xFile.readAsBytes();
      await _doImport(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.importFailedArg(e)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 从 URL 导入配置（对应原项目 importNetConfigAlert + importNetConfig）
  Future<void> _importFromUrl() async {
    final urlController = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('input_address')),
        content: TextField(
          controller: urlController,
          decoration: InputDecoration(
            hintText: AppI18n.t('please_input_config_url'),
            isDense: true,
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, urlController.text.trim()),
            child: Text(AppI18n.t('confirm')),
          ),
        ],
      ),
    );
    urlController.dispose();

    if (url == null || url.isEmpty || !mounted) return;

    try {
      // 下载 ZIP 文件（对应原项目 okHttpClient.newCallResponseBody）
      final response = await HttpHelper().dio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = Uint8List.fromList(response.data!);
      await _doImport(bytes);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.networkImportFailedArg(e)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 执行导入操作（对应原项目 importConfig(byteArray)）
  Future<void> _doImport(Uint8List bytes) async {
    try {
      final config = await ReadBookConfig.import(bytes);
      // 将导入的配置添加到列表并设为当前配置
      ReadBookConfig.configList.add(config);
      ReadBookConfig.styleSelect = ReadBookConfig.configList.length - 1;
      unawaited(ReadBookConfig.saveConfigList());
      unawaited(ReadBookConfig.upBg());
      postEvent(EventBus.upConfig, [1, 2, 5]);
      if (!mounted) return;
      setState(() {
        _loadConfig();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('import_success')),
          duration: const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.importFailedArg(e)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 导出配置（对应原项目 ivExport.setOnClickListener + exportConfig）
  ///
  /// 将当前配置导出为 ZIP 文件，包含 readConfig.json、字体文件和背景图片
  Future<void> _exportConfig() async {
    try {
      // 获取导出配置（对应原项目 ReadBookConfig.getExportConfig()）
      final exportConfig = _getExportConfig();

      // 导出文件名（对应原项目 exportFileName）
      final exportFileName = exportConfig.name.isEmpty
          ? 'readConfig.zip'
          : '${exportConfig.name}.zip';

      // 创建临时目录用于打包（对应原项目 externalCache/readConfig）
      final cacheDir = await getTemporaryDirectory();
      final configDir = Directory('${cacheDir.path}/readConfig');
      if (await configDir.exists()) {
        await configDir.delete(recursive: true);
      }
      await configDir.create(recursive: true);

      final exportFiles = <File>[];

      // 1. 写入配置 JSON 文件（对应原项目 configFile.writeText）
      final configFile = File('${configDir.path}/readConfig.json');
      await configFile.writeAsString(jsonEncode(exportConfig.toJson()));
      exportFiles.add(configFile);

      // 2. 处理字体文件（对应原项目 fontPath 处理）
      // 正文字体与标题字体分别处理；两者相同时只导出一次（importFont 幂等）。
      for (final isTitle in const [false, true]) {
        final fontPath = isTitle
            ? exportConfig.titleFont
            : exportConfig.textFont;
        // 与正文字体相同的标题字体已导出，跳过（避免重复拷贝与覆盖）
        if (isTitle && fontPath == exportConfig.textFont) continue;
        if (fontPath.isEmpty) continue;
        final fontFile = File(fontPath);
        if (await fontFile.exists()) {
          final fontName = path.basename(fontPath);
          final fontExportFile = File('${configDir.path}/$fontName');
          if (!await fontExportFile.exists()) {
            await fontFile.copy(fontExportFile.path);
            exportFiles.add(fontExportFile);
          }
          if (isTitle) {
            exportConfig.titleFont = fontName;
          } else {
            exportConfig.textFont = fontName;
          }
          // 更新配置文件中的字体路径为相对文件名
          await configFile.writeAsString(jsonEncode(exportConfig.toJson()));
        } else {
          if (isTitle) {
            exportConfig.titleFont = '';
          } else {
            exportConfig.textFont = '';
          }
          await configFile.writeAsString(jsonEncode(exportConfig.toJson()));
        }
      }

      // 3. 处理背景图片（对应原项目 repeat(3) { copyBgImage }）
      final bgPaths = _getBgPaths(exportConfig);
      for (final bgPath in bgPaths) {
        final bgFile = File(bgPath);
        if (await bgFile.exists()) {
          final bgName = path.basename(bgPath);
          final bgExportFile = File('${configDir.path}/$bgName');
          if (!await bgExportFile.exists()) {
            await bgFile.copy(bgExportFile.path);
            exportFiles.add(bgExportFile);
          }
        }
      }

      // 4. 压缩为 ZIP 文件（对应原项目 ZipUtils.zipFiles）
      final configZipPath = '${cacheDir.path}/readConfig.zip';
      final oldZipFile = File(configZipPath);
      if (await oldZipFile.exists()) {
        await oldZipFile.delete();
      }
      await ZipUtils.zipFiles(
        exportFiles.map((f) => f as FileSystemEntity).toList(),
        File(configZipPath),
      );

      // 5. 保存 ZIP（桌面选位置；移动端写入导出目录）
      final savedPath = await saveExportFile(
        sourcePath: configZipPath,
        suggestedName: exportFileName,
        acceptedTypeGroups: [
          XTypeGroup(label: AppI18n.t('zip_file'), extensions: const ['zip']),
        ],
      );
      if (savedPath == null) return;

      // 清理临时文件
      if (await configDir.exists()) {
        await configDir.delete(recursive: true);
      }
      if (await File(configZipPath).exists()) {
        await File(configZipPath).delete();
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.exportSuccessArg(exportFileName)),
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(I18nFmt.exportFailedArg(e)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  /// 获取导出配置（对应原项目 ReadBookConfig.getExportConfig()）
  ///
  /// 复制当前配置，如果共享排版则合并 shareConfig 的排版属性
  Config _getExportConfig() {
    final exportConfig = _config.copyWith();
    if (ReadBookConfig.instance.shareLayout &&
        ReadBookConfig.shareConfig != null) {
      final shareConfig = ReadBookConfig.shareConfig!;
      exportConfig.textFont = shareConfig.textFont;
      exportConfig.titleFont = shareConfig.titleFont;
      exportConfig.textBold = shareConfig.textBold;
      exportConfig.titleBold = shareConfig.titleBold;
      exportConfig.titleLineSpacingExtra = shareConfig.titleLineSpacingExtra;
      exportConfig.textSize = shareConfig.textSize;
      exportConfig.letterSpacing = shareConfig.letterSpacing;
      exportConfig.lineSpacingExtra = shareConfig.lineSpacingExtra;
      exportConfig.paragraphSpacing = shareConfig.paragraphSpacing;
      exportConfig.titleMode = shareConfig.titleMode;
      exportConfig.titleSize = shareConfig.titleSize;
      exportConfig.titleColor = shareConfig.titleColor;
      exportConfig.splitChapterTitle = shareConfig.splitChapterTitle;
      exportConfig.titleNumberSize = shareConfig.titleNumberSize;
      exportConfig.titleNumberColor = shareConfig.titleNumberColor;
      exportConfig.titleNumberSpacing = shareConfig.titleNumberSpacing;
      exportConfig.titleTopSpacing = shareConfig.titleTopSpacing;
      exportConfig.titleBottomSpacing = shareConfig.titleBottomSpacing;
      exportConfig.paddingBottom = shareConfig.paddingBottom;
      exportConfig.paddingLeft = shareConfig.paddingLeft;
      exportConfig.paddingRight = shareConfig.paddingRight;
      exportConfig.paddingTop = shareConfig.paddingTop;
      exportConfig.headerPaddingBottom = shareConfig.headerPaddingBottom;
      exportConfig.headerPaddingLeft = shareConfig.headerPaddingLeft;
      exportConfig.headerPaddingRight = shareConfig.headerPaddingRight;
      exportConfig.headerPaddingTop = shareConfig.headerPaddingTop;
      exportConfig.footerPaddingBottom = shareConfig.footerPaddingBottom;
      exportConfig.footerPaddingLeft = shareConfig.footerPaddingLeft;
      exportConfig.footerPaddingRight = shareConfig.footerPaddingRight;
      exportConfig.footerPaddingTop = shareConfig.footerPaddingTop;
      exportConfig.showHeaderLine = shareConfig.showHeaderLine;
      exportConfig.showFooterLine = shareConfig.showFooterLine;
      exportConfig.tipHeaderLeft = shareConfig.tipHeaderLeft;
      exportConfig.tipHeaderMiddle = shareConfig.tipHeaderMiddle;
      exportConfig.tipHeaderRight = shareConfig.tipHeaderRight;
      exportConfig.tipFooterLeft = shareConfig.tipFooterLeft;
      exportConfig.tipFooterMiddle = shareConfig.tipFooterMiddle;
      exportConfig.tipFooterRight = shareConfig.tipFooterRight;
      exportConfig.tipColor = shareConfig.tipColor;
      exportConfig.headerMode = shareConfig.headerMode;
      exportConfig.footerMode = shareConfig.footerMode;
    }
    return exportConfig;
  }

  /// 获取配置中所有背景图片路径（对应原项目 getBgPath）
  List<String> _getBgPaths(Config config) {
    final paths = <String>[];
    // 日间模式背景
    if (config.bgType == 2 && config.bgStr.isNotEmpty) {
      paths.add(config.bgStr);
    }
    // 夜间模式背景
    if (config.bgTypeNight == 2 && config.bgStrNight.isNotEmpty) {
      paths.add(config.bgStrNight);
    }
    // EInk 模式背景
    if (config.bgTypeEInk == 2 && config.bgStrEInk.isNotEmpty) {
      paths.add(config.bgStrEInk);
    }
    return paths;
  }

  /// 删除配置（对应原项目 ivDelete.setOnClickListener）
  ///
  /// 最少保留 5 个配置
  void _deleteConfig() {
    if (ReadBookConfig.configList.length <= 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('at_least_keep_5_configs')),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(AppI18n.t('delete_config')),
          content: Text(I18nFmt.confirmDeleteConfig(_config.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(AppI18n.t('cancel')),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                ReadBookConfig.configList.removeAt(widget.configIndex);
                // 调整 styleSelect 索引
                if (ReadBookConfig.styleSelect >=
                    ReadBookConfig.configList.length) {
                  ReadBookConfig.styleSelect =
                      ReadBookConfig.configList.length - 1;
                }
                unawaited(ReadBookConfig.saveConfigList());
                unawaited(ReadBookConfig.upBg());
                postEvent(EventBus.upConfig, [1, 2, 5]);
                if (mounted) {
                  Navigator.pop(context); // 关闭 BgTextConfigDialog
                }
              },
              child: Text(AppI18n.t('action_del')),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== 辅助方法 ====================

  /// Color 转 hex 字符串（带 # 前缀，8位 ARGB）
  String _colorToHex(Color color) {
    return '#${color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }

  /// 判断两个颜色是否匹配（用于选中状态判断）
  bool _colorMatch(Color a, Color b) {
    return a.toARGB32() == b.toARGB32();
  }

  /// 判断颜色字符串是否与 Color 匹配
  bool _colorStrMatch(Color color, String colorStr) {
    try {
      final hex = colorStr.startsWith('#') ? colorStr.substring(1) : colorStr;
      final intValue = int.parse(hex, radix: 16);
      return intValue == color.toARGB32();
    } catch (_) {
      return false;
    }
  }

  /// 判断颜色是否为浅色
  bool _isColorLight(Color color) {
    final r = (color.toARGB32() >> 16) & 0xFF;
    final g = (color.toARGB32() >> 8) & 0xFF;
    final b = color.toARGB32() & 0xFF;
    final luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    return luminance > 0.5;
  }

  /// 显示自定义颜色选择器对话框（对应原项目 ColorPickerDialog）
  void _showCustomColorPicker(
    Color currentColor,
    ValueChanged<Color> onColorSelected,
  ) {
    final controller = TextEditingController(
      text:
          '#${currentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
    );
    Color selectedColor = currentColor;

    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text(AppI18n.t('custom_color')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 颜色预览
                Container(
                  width: double.infinity,
                  height: 48,
                  decoration: BoxDecoration(
                    color: selectedColor,
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 12),
                // 颜色输入框
                TextField(
                  controller: controller,
                  decoration: InputDecoration(
                    labelText: AppI18n.t('color_value_hint'),
                    hintText: '#RRGGBB',
                    isDense: true,
                  ),
                  onChanged: (value) {
                    final color = _parseColor(value);
                    if (color != null) {
                      setDialogState(() => selectedColor = color);
                    }
                  },
                ),
                const SizedBox(height: 12),
                // 预设色板
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children:
                      [
                        const Color(0xFF000000),
                        const Color(0xFF444444),
                        const Color(0xFF888888),
                        const Color(0xFFCCCCCC),
                        const Color(0xFFFFFFFF),
                        const Color(0xFFFF4444),
                        const Color(0xFF44AA44),
                        const Color(0xFF4444FF),
                        const Color(0xFFFFFF44),
                        const Color(0xFFAA44AA),
                        const Color(0xFF44AAAA),
                        const Color(0xFFFFAA44),
                        const Color(0xFF8B4513),
                        const Color(0xFFFF6B6B),
                        const Color(0xFF4ECDC4),
                        const Color(0xFF45B7D1),
                      ].map((color) {
                        return GestureDetector(
                          onTap: () {
                            final hex =
                                '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
                            controller.text = hex;
                            setDialogState(() => selectedColor = color);
                          },
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: color,
                              border: Border.all(
                                color: Colors.grey.withValues(alpha: 0.3),
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        );
                      }).toList(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(AppI18n.t('cancel')),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onColorSelected(selectedColor);
                },
                child: Text(AppI18n.t('confirm')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 解析颜色字符串
  Color? _parseColor(String text) {
    try {
      var hex = text.trim();
      if (hex.startsWith('#')) hex = hex.substring(1);
      if (hex.length == 6) {
        return Color(0xFF000000 | int.parse(hex, radix: 16));
      } else if (hex.length == 8) {
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}
    return null;
  }
}
