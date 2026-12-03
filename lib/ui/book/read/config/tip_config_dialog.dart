import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/read_tip_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/ui/font/font_select_dialog.dart';

import 'draggable_sheet.dart';
import 'read_style_preview.dart';

/// 提示配置对话框 - 对应原 Android 项目的 TipConfigDialog.kt / dialog_tip_config.xml
///
/// 提供阅读器顶部/底部提示信息的配置功能，包括：
/// - 标题设置（位置、标题字体/字重/行距、字号偏移、上下间距）
/// - 页眉设置（显示模式、左中右内容）
/// - 页脚设置（显示模式、左中右内容）
/// - 颜色设置（提示文字颜色、分隔线颜色）
class TipConfigDialog extends StatefulWidget {
  const TipConfigDialog({super.key});

  @override
  State<TipConfigDialog> createState() => _TipConfigDialogState();
}

class _TipConfigDialogState extends State<TipConfigDialog> {
  // ==================== 标题设置 ====================
  late int _titleMode;
  late int _titleSize;
  late int _titleTopSpacing;
  late int _titleBottomSpacing;
  /// 章节名颜色，0 = 跟随正文（对应原项目 titleColor）
  late int _titleColor;

  /// 标题字体路径（空 = 跟随正文字体，对应原项目 ReadBookConfig.titleFont）
  late String _titleFont;

  /// 标题字重（-1 跟随文字，0 正常，1 粗体，2 细体，对应原项目 titleBold）
  late int _titleBold;

  /// 标题行距偏移，单位 0.1，范围 -20..30（对应原项目 titleLineSpacingExtra）
  late int _titleLineSpacingExtra;

  // ==================== 章节编号样式（上游同在 TipConfigDialog）====================

  /// 编号字号偏移，相对正文字号，范围 0..20（对应上游 dsb_title_number_size）
  late int _titleNumberSize;

  /// 编号颜色，0 = 跟随正文色（对应上游 titleNumberColor）
  late int _titleNumberColor;

  /// 编号行下边距，范围 -50..100（对应上游 dsb_title_number_spacing）
  late int _titleNumberSpacing;

  // ==================== 页眉设置 ====================
  late int _headerMode;
  late int _tipHeaderLeft;
  late int _tipHeaderMiddle;
  late int _tipHeaderRight;

  // ==================== 页脚设置 ====================
  late int _footerMode;
  late int _tipFooterLeft;
  late int _tipFooterMiddle;
  late int _tipFooterRight;

  // ==================== 颜色设置 ====================
  late int _tipColor;
  late int _tipDividerColor;

  /// 页眉页脚提示字号（对应上游 ReadTipConfig.tipTextSize）
  late int _tipTextSize;

  // ==================== 预设颜色 ====================

  /// 提示文字颜色预设（0=跟随文字颜色）
  /// key 存储 i18n key，运行时通过 key.getString(context) 解析
  static const List<MapEntry<String, int>> _tipColorPresets = [
    MapEntry('follow_text', 0),
    MapEntry('color_black', 0xFF000000),
    MapEntry('color_dark_gray', 0xFF444444),
    MapEntry('color_gray', 0xFF888888),
    MapEntry('color_light_gray', 0xFFCCCCCC),
    MapEntry('color_white', 0xFFFFFFFF),
    MapEntry('color_red', 0xFFFF4444),
    MapEntry('color_green', 0xFF44AA44),
    MapEntry('color_blue', 0xFF4444FF),
    MapEntry('color_yellow', 0xFFFFFF44),
    MapEntry('color_purple', 0xFFAA44AA),
    MapEntry('color_cyan', 0xFF44AAAA),
    MapEntry('color_orange', 0xFFFFAA44),
    MapEntry('color_brown', 0xFF8B4513),
  ];

  /// 分隔线颜色预设（-1=跟随背景, 0=跟随文字）
  /// key 存储 i18n key，运行时通过 key.getString(context) 解析
  static const List<MapEntry<String, int>> _tipDividerColorPresets = [
    MapEntry('follow_background', -1),
    MapEntry('follow_text', 0),
    MapEntry('color_black', 0xFF000000),
    MapEntry('color_dark_gray', 0xFF444444),
    MapEntry('color_gray', 0xFF888888),
    MapEntry('color_light_gray', 0xFFCCCCCC),
    MapEntry('color_white', 0xFFFFFFFF),
    MapEntry('color_red', 0xFFFF4444),
    MapEntry('color_green', 0xFF44AA44),
    MapEntry('color_blue', 0xFF4444FF),
    MapEntry('color_yellow', 0xFFFFFF44),
    MapEntry('color_purple', 0xFFAA44AA),
    MapEntry('color_cyan', 0xFF44AAAA),
    MapEntry('color_orange', 0xFFFFAA44),
    MapEntry('color_brown', 0xFF8B4513),
  ];

  /// 章节编号颜色预设：首项 0 = 跟随正文色（对应上游 tipColorNames 首项「跟随内容」）
  /// 其余色值与提示文字共用同一套预设。
  static const List<MapEntry<String, int>> _titleNumberColorPresets =
      _tipColorPresets;

  // ==================== 标题位置选项 ====================
  /// key 存储 i18n key，运行时通过 key.getString(context) 解析
  static const List<MapEntry<String, int>> _titleModeOptions = [
    MapEntry('align_left', 0),
    MapEntry('title_center', 1),
    MapEntry('hide', 2),
    MapEntry('right', 3),
  ];

  // ==================== 页眉显示模式 ====================
  /// key 存储 i18n key，运行时通过 key.getString(context) 解析
  static const List<MapEntry<String, int>> _headerModeOptions = [
    MapEntry('hide_when_status_bar_show', 0),
    MapEntry('show', 1),
    MapEntry('hide', 2),
  ];

  // ==================== 页脚显示模式 ====================
  /// key 存储 i18n key，运行时通过 key.getString(context) 解析
  static const List<MapEntry<String, int>> _footerModeOptions = [
    MapEntry('show', 0),
    MapEntry('hide', 1),
  ];

  // ==================== 提示类型 i18n key 映射 ====================
  /// 对应 ReadTipConfig.tipNames，存储 i18n key，运行时通过 key.getString(context) 解析
  static const Map<int, String> _tipNameKeys = {
    ReadTipConfig.none: 'none_value',
    ReadTipConfig.bookName: 'book_name',
    ReadTipConfig.chapterTitle: 'title',
    ReadTipConfig.time: 'tip_time',
    ReadTipConfig.battery: 'tip_battery',
    ReadTipConfig.batteryPercentage: 'tip_battery_percentage',
    ReadTipConfig.page: 'tip_page',
    ReadTipConfig.totalProgress: 'tip_total_progress',
    ReadTipConfig.totalProgress1: 'tip_total_progress_format',
    ReadTipConfig.pageAndTotal: 'tip_page_and_progress',
    ReadTipConfig.timeBattery: 'tip_time_battery',
    ReadTipConfig.timeBatteryPercentage: 'tip_time_battery_percentage',
  };

  @override
  void initState() {
    super.initState();
    final config = ReadBookConfig.durConfig;
    _titleMode = config.titleMode;
    _titleSize = config.titleSize;
    _titleTopSpacing = config.titleTopSpacing;
    _titleBottomSpacing = config.titleBottomSpacing;
    _titleColor = config.titleColor;
    _titleFont = ReadBookConfig().titleFont;
    _titleBold = ReadBookConfig().titleBold;
    _titleLineSpacingExtra = ReadBookConfig().titleLineSpacingExtra;
    _titleNumberSize = config.titleNumberSize;
    _titleNumberColor = config.titleNumberColor;
    _titleNumberSpacing = config.titleNumberSpacing;
    _headerMode = config.headerMode;
    _tipHeaderLeft = config.tipHeaderLeft;
    _tipHeaderMiddle = config.tipHeaderMiddle;
    _tipHeaderRight = config.tipHeaderRight;
    _footerMode = config.footerMode;
    _tipFooterLeft = config.tipFooterLeft;
    _tipFooterMiddle = config.tipFooterMiddle;
    _tipFooterRight = config.tipFooterRight;
    _tipColor = config.tipColor;
    _tipDividerColor = config.tipDividerColor;
    _tipTextSize = ReadTipConfig.tipTextSize;
  }

  /// 获取底部背景色（对应原项目 context.bottomBackground）
  Color _getBottomBackgroundColor() {
    return Color(AppConfig.instance.curBottomBackgroundColor);
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 dialog_tip_config.xml: 文本使用 @color/primaryText
    // 对应 Flutter ColorUtils.getPrimaryTextColor(isLight)
    final bgColor = _getBottomBackgroundColor();
    final isLight = !ColorUtils.isDarkColor(bgColor);
    final textColor = ColorUtils.getPrimaryTextColor(isLight);

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Material(
          color: bgColor,
          // 对应原项目 BaseDialogFragment: 平面矩形，无圆角
          child: SafeArea(
            top: false,
            child: DraggableSheet(
              handleColor: textColor,
              // 对齐铁律：所有设置弹窗高度为屏幕一半（全平台统一，移除平台条件判断）
              initialHeight: MediaQuery.of(context).size.height / 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 标题栏（固定在顶部，不随内容滚动）
                  _buildTitleBar(textColor),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 标题设置
                          _buildSectionLabel(
                            'title_setting_label'.getString(context),
                            textColor,
                          ),
                          _buildTitleModeRow(textColor),
                          // 标题字体（对应原项目 llTitleFont -> FontSelectDialog）
                          _buildValueRow(
                            label: 'title_font'.getString(context),
                            value: _titleFontDisplay(),
                            textColor: textColor,
                            onTap: _showTitleFontSelect,
                          ),
                          // 标题字重（对应原项目 llTitleFontWeight -> selector）
                          _buildValueRow(
                            label: 'title_font_weight'.getString(context),
                            value: _titleFontWeightOptions()[_titleBold + 1],
                            textColor: textColor,
                            onTap: _showTitleFontWeightSelect,
                          ),
                          // 章节名颜色（对应原项目 llTitleColor）
                          _buildColorRow(
                            label: 'title_color'.getString(context),
                            presets: _tipColorPresets,
                            currentValue: _titleColor,
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _titleColor = value);
                              ReadBookConfig.durConfig.titleColor = value;
                              _saveTitleConfig();
                            },
                          ),
                          // 标题行距（对应原项目 dsbTitleLineSpacing）
                          _buildSliderRow(
                            label: 'title_line_spacing'.getString(context),
                            value: _titleLineSpacingExtra.toDouble(),
                            min: -20,
                            max: 30,
                            valueText: _titleLineSpacingDisplay(),
                            formatValue: (v) => (v / 10).toStringAsFixed(1),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(
                                () => _titleLineSpacingExtra = value.toInt(),
                              );
                              ReadBookConfig().titleLineSpacingExtra =
                                  _titleLineSpacingExtra;
                              _saveTitleConfig();
                            },
                          ),
                          _buildSliderRow(
                            label: 'text_size_offset'.getString(context),
                            value: _titleSize.toDouble(),
                            min: 0,
                            max: 10,
                            valueText: _titleSize.toString(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _titleSize = value.toInt());
                              ReadBookConfig.durConfig.titleSize = _titleSize;
                              _saveTitleConfig();
                            },
                          ),
                          _buildSliderRow(
                            label: 'padding_top_label'.getString(context),
                            value: _titleTopSpacing.toDouble(),
                            min: 0,
                            max: 100,
                            valueText: _titleTopSpacing.toString(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _titleTopSpacing = value.toInt());
                              ReadBookConfig.durConfig.titleTopSpacing =
                                  _titleTopSpacing;
                              _saveTitleConfig();
                            },
                          ),
                          _buildSliderRow(
                            label: 'padding_bottom_label'.getString(context),
                            value: _titleBottomSpacing.toDouble(),
                            min: 0,
                            max: 100,
                            valueText: _titleBottomSpacing.toString(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(
                                () => _titleBottomSpacing = value.toInt(),
                              );
                              ReadBookConfig.durConfig.titleBottomSpacing =
                                  _titleBottomSpacing;
                              _saveTitleConfig();
                            },
                          ),
                          // 章节编号样式：与上游 llTitleNumberStyle 一样，仅在
                          // 「章节编号与标题分行」开启时显示（开关在背景文字设置页）。
                          if (ReadBookConfig.durConfig.splitChapterTitle) ...[
                            _buildDivider(),
                            _buildSliderRow(
                              label: 'title_number_font_size'.getString(
                                context,
                              ),
                              value: _titleNumberSize.toDouble(),
                              min: 0,
                              max: 20,
                              valueText: _titleNumberSize.toString(),
                              textColor: textColor,
                              onChanged: (value) {
                                setState(
                                  () => _titleNumberSize = value.toInt(),
                                );
                                ReadBookConfig.durConfig.titleNumberSize =
                                    _titleNumberSize;
                                _saveTitleConfig();
                              },
                            ),
                            _buildSliderRow(
                              label: 'title_number_spacing'.getString(context),
                              value: _titleNumberSpacing.toDouble(),
                              min: -50,
                              max: 100,
                              valueText: _titleNumberSpacing.toString(),
                              textColor: textColor,
                              onChanged: (value) {
                                setState(
                                  () => _titleNumberSpacing = value.toInt(),
                                );
                                ReadBookConfig.durConfig.titleNumberSpacing =
                                    _titleNumberSpacing;
                                _saveTitleConfig();
                              },
                            ),
                            // 页眉页脚提示字号（对应上游 dsbTipTextSize）
                            _buildSliderRow(
                              label: 'text_size'.getString(context),
                              value: _tipTextSize.toDouble(),
                              min: ReadTipConfig.minTextSize.toDouble(),
                              max: ReadTipConfig.maxTextSize.toDouble(),
                              valueText: '$_tipTextSize',
                              textColor: textColor,
                              onChanged: (value) {
                                setState(() => _tipTextSize = value.toInt());
                                ReadTipConfig.tipTextSize = _tipTextSize;
                                _saveConfig();
                              },
                            ),
                            _buildColorRow(
                              label: 'title_number_color'.getString(context),
                              presets: _titleNumberColorPresets,
                              currentValue: _titleNumberColor,
                              textColor: textColor,
                              onChanged: (value) {
                                setState(() => _titleNumberColor = value);
                                ReadBookConfig.durConfig.titleNumberColor =
                                    value;
                                _saveTitleConfig();
                              },
                            ),
                          ],
                          _buildDivider(),
                          // 页眉设置
                          _buildSectionLabel(
                            'header_setting'.getString(context),
                            textColor,
                          ),
                          _buildModeRow(
                            label: 'show_mode'.getString(context),
                            options: _headerModeOptions,
                            currentValue: _headerMode,
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _headerMode = value);
                              ReadBookConfig.durConfig.headerMode = _headerMode;
                              _saveConfig();
                            },
                          ),
                          _buildTipContentRow(
                            label: 'left_side'.getString(context),
                            currentValue: _tipHeaderLeft,
                            textColor: textColor,
                            onChanged: (value) => _setHeaderTip(0, value),
                            template: ReadBookConfig.durConfig.tipHeaderLeftTemplate,
                            onTemplateChanged: (v) {
                              ReadBookConfig.durConfig.tipHeaderLeftTemplate = v;
                              _saveConfig();
                            },
                          ),
                          _buildTipContentRow(
                            label: 'align_middle'.getString(context),
                            currentValue: _tipHeaderMiddle,
                            textColor: textColor,
                            onChanged: (value) => _setHeaderTip(1, value),
                            template: ReadBookConfig.durConfig.tipHeaderMiddleTemplate,
                            onTemplateChanged: (v) {
                              ReadBookConfig.durConfig.tipHeaderMiddleTemplate = v;
                              _saveConfig();
                            },
                          ),
                          _buildTipContentRow(
                            label: 'right_side'.getString(context),
                            currentValue: _tipHeaderRight,
                            textColor: textColor,
                            onChanged: (value) => _setHeaderTip(2, value),
                            template: ReadBookConfig.durConfig.tipHeaderRightTemplate,
                            onTemplateChanged: (v) {
                              ReadBookConfig.durConfig.tipHeaderRightTemplate = v;
                              _saveConfig();
                            },
                          ),
                          _buildDivider(),
                          // 页脚设置
                          _buildSectionLabel(
                            'footer_setting'.getString(context),
                            textColor,
                          ),
                          _buildModeRow(
                            label: 'show_mode'.getString(context),
                            options: _footerModeOptions,
                            currentValue: _footerMode,
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _footerMode = value);
                              ReadBookConfig.durConfig.footerMode = _footerMode;
                              _saveConfig();
                            },
                          ),
                          _buildTipContentRow(
                            label: 'left_side'.getString(context),
                            currentValue: _tipFooterLeft,
                            textColor: textColor,
                            onChanged: (value) => _setFooterTip(0, value),
                            template: ReadBookConfig.durConfig.tipFooterLeftTemplate,
                            onTemplateChanged: (v) {
                              ReadBookConfig.durConfig.tipFooterLeftTemplate = v;
                              _saveConfig();
                            },
                          ),
                          _buildTipContentRow(
                            label: 'align_middle'.getString(context),
                            currentValue: _tipFooterMiddle,
                            textColor: textColor,
                            onChanged: (value) => _setFooterTip(1, value),
                            template: ReadBookConfig.durConfig.tipFooterMiddleTemplate,
                            onTemplateChanged: (v) {
                              ReadBookConfig.durConfig.tipFooterMiddleTemplate = v;
                              _saveConfig();
                            },
                          ),
                          _buildTipContentRow(
                            label: 'right_side'.getString(context),
                            currentValue: _tipFooterRight,
                            textColor: textColor,
                            onChanged: (value) => _setFooterTip(2, value),
                            template: ReadBookConfig.durConfig.tipFooterRightTemplate,
                            onTemplateChanged: (v) {
                              ReadBookConfig.durConfig.tipFooterRightTemplate = v;
                              _saveConfig();
                            },
                          ),
                          _buildDivider(),
                          // 颜色设置
                          _buildSectionLabel(
                            'color_setting'.getString(context),
                            textColor,
                          ),
                          _buildColorRow(
                            label: 'tip_text_color'.getString(context),
                            presets: _tipColorPresets,
                            currentValue: _tipColor,
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _tipColor = value);
                              ReadBookConfig.durConfig.tipColor = _tipColor;
                              _saveConfig();
                            },
                          ),
                          _buildColorRow(
                            label: 'tip_divider_color'.getString(context),
                            presets: _tipDividerColorPresets,
                            currentValue: _tipDividerColor,
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() => _tipDividerColor = value);
                              ReadBookConfig.durConfig.tipDividerColor =
                                  _tipDividerColor;
                              _saveConfig();
                            },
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

  // ==================== 构建方法 ====================

  /// 构建标题栏
  Widget _buildTitleBar(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Text(
            'tip_config'.getString(context),
            style: TextStyle(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(Icons.visibility_outlined, color: textColor, size: 20),
            tooltip: 'read_style_preview'.getString(context),
            onPressed: () => showReadStylePreview(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close,
                size: 16,
                color: Color(ThemeConfig.getAccentColor()),
              ),
            ),
            onPressed: () => Navigator.pop(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  /// 构建区域标签
  Widget _buildSectionLabel(String label, Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          style: TextStyle(
            color: textColor.withValues(alpha: 0.6),
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  /// 构建分隔线
  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Divider(height: 0.8, thickness: 0.8),
    );
  }

  /// 构建标题位置选择行（对应原项目 rgTitleMode）
  Widget _buildTitleModeRow(Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              'title_position'.getString(context),
              style: TextStyle(color: textColor, fontSize: 13),
            ),
          ),
          ..._titleModeOptions.map((option) {
            final isSelected = option.value == _titleMode;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => _titleMode = option.value);
                  ReadBookConfig.durConfig.titleMode = _titleMode;
                  _saveTitleConfig();
                },
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? textColor.withValues(alpha: 0.2)
                        : Colors.transparent,
                    border: Border.all(
                      color: isSelected
                          ? textColor.withValues(alpha: 0.6)
                          : textColor.withValues(alpha: 0.2),
                    ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    option.key.getString(context),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textColor, fontSize: 12),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  /// 构建滑块行（对应原项目 DetailSeekBar）
  ///
  /// 防误触：拖动过程只更新本地显示；松手（onChangeEnd）或点 ± 才提交配置。
  /// 与上游 DetailSeekBar 一致：拖动实时预览数值、松手才 onChanged。
  Widget _buildSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required String valueText,
    required Color textColor,
    required ValueChanged<double> onChanged,
    String Function(double)? formatValue,
  }) {
    final displayValue = formatValue ?? (v) => v.toInt().toString();
    final divisions = (max - min).toInt();
    // 步长：有 divisions 时每格 1，否则按 0.1
    const step = 1.0;
    final initial = value.clamp(min, max);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: StatefulBuilder(
        builder: (context, setRowState) {
          var current = initial;
          void commit(double v) {
            final clamped = v.clamp(min, max);
            setRowState(() => current = clamped);
            onChanged(clamped);
          }

          return Row(
            children: [
              SizedBox(
                width: 72,
                child: Text(
                  label,
                  style: TextStyle(color: textColor, fontSize: 13),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  icon: Icon(Icons.remove, size: 16, color: textColor),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'decrease'.getString(context),
                  onPressed: () => commit(current - step),
                ),
              ),
              Expanded(
                child: Slider(
                  value: current,
                  min: min,
                  max: max,
                  divisions: divisions > 0 ? divisions : null,
                  // 拖动只更新显示，松手才提交，避免轻触轨道即误改配置
                  onChanged: (v) => setRowState(() => current = v),
                  onChangeEnd: commit,
                ),
              ),
              SizedBox(
                width: 28,
                height: 28,
                child: IconButton(
                  icon: Icon(Icons.add, size: 16, color: textColor),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: 'increase'.getString(context),
                  onPressed: () => commit(current + step),
                ),
              ),
              SizedBox(
                width: 36,
                child: Text(
                  displayValue(current),
                  textAlign: TextAlign.end,
                  style: TextStyle(color: textColor, fontSize: 13),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 标题字重选项（对应原项目 titleFontWeightOptions）
  ///
  /// 索引即 titleBold + 1：0→跟随文字，1→正常，2→粗体，3→细体。
  List<String> _titleFontWeightOptions() => [
    'title_font_weight_follow'.getString(context),
    'weight_normal'.getString(context),
    'weight_bold'.getString(context),
    'weight_thin'.getString(context),
  ];

  /// 标题字重显示值（0.1 精度的偏移值，如 "1.2" / "-0.5"）
  String _titleLineSpacingDisplay() =>
      (_titleLineSpacingExtra / 10).toStringAsFixed(1);

  /// 标题字体显示值：未设置时显示「跟随正文字体」，否则显示文件名
  /// （对应原项目 upTitleFont 的 Uri.decode + substringAfterLast('/')）
  String _titleFontDisplay() {
    if (_titleFont.isEmpty) return 'follow_text_font'.getString(context);
    final decoded = Uri.decodeComponent(_titleFont);
    final name = decoded.split('/').last.split('\\').last;
    return name.isEmpty ? _titleFont : name;
  }

  /// 打开标题字体选择（对应原项目 llTitleFont 弹出的 FontSelectDialog）
  void _showTitleFontSelect() {
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => FontSelectDialog(callback: _TitleFontCallback(this)),
      ),
    );
  }

  /// 打开标题字重选择（对应原项目 llTitleFontWeight -> context.selector）
  Future<void> _showTitleFontWeightSelect() async {
    final options = _titleFontWeightOptions();
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('title_font_weight'.getString(dialogContext)),
        children: options.asMap().entries.map((entry) {
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, entry.key - 1),
            child: Row(
              children: [
                Icon(
                  entry.key - 1 == _titleBold
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(entry.value),
              ],
            ),
          );
        }).toList(),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _titleBold = selected);
    ReadBookConfig().titleBold = selected;
    _saveTitleConfig();
  }

  /// 构建模式选择行（对应原项目 llHeaderShow / llFooterShow）
  Widget _buildModeRow({
    required String label,
    required List<MapEntry<String, int>> options,
    required int currentValue,
    required Color textColor,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(color: textColor, fontSize: 13),
            ),
          ),
          ...options.map((option) {
            final isSelected = option.value == currentValue;
            // 长文案（如「状态栏显示时隐藏」）需要更多宽度，避免被省略号截断
            final flex = option.key == 'hide_when_status_bar_show' ? 3 : 1;
            return Flexible(
              flex: flex,
              child: GestureDetector(
                onTap: () => onChanged(option.value),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? textColor.withValues(alpha: 0.2)
                        : Colors.transparent,
                    border: Border.all(
                      color: isSelected
                          ? textColor.withValues(alpha: 0.6)
                          : textColor.withValues(alpha: 0.2),
                    ),
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    option.key.getString(context),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: textColor, fontSize: 12),
                    maxLines: 2,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  /// 构建「标签 + 当前值 + 箭头」行（对应原项目 llTitleFont / llTitleFontWeight）
  Widget _buildValueRow({
    required String label,
    required String value,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: GestureDetector(
        onTap: onTap,
        child: Row(
          children: [
            SizedBox(
              width: 72,
              child: Text(
                label,
                style: TextStyle(color: textColor, fontSize: 13),
              ),
            ),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: textColor, fontSize: 13),
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: textColor.withValues(alpha: 0.5),
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  /// 构建提示内容选择行（对应原项目 llHeaderLeft/Middle/Right, llFooterLeft/Middle/Right）
  Widget _buildTipContentRow({
    required String label,
    required int currentValue,
    required Color textColor,
    required ValueChanged<int> onChanged,
    String? template,
    ValueChanged<String?>? onTemplateChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _showTipContentSelector(label, currentValue, onChanged),
              child: Row(
                children: [
                  SizedBox(
                    width: 72,
                    child: Text(
                      label,
                      style: TextStyle(color: textColor, fontSize: 13),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      (_tipNameKeys[currentValue] ?? 'none_value')
                          .getString(context),
                      style: TextStyle(color: textColor, fontSize: 13),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: textColor.withValues(alpha: 0.5),
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
          // 模板编辑入口（对应上游 editTemplate）
          if (onTemplateChanged != null)
            IconButton(
              icon: Icon(Icons.edit_outlined, size: 16, color: textColor),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              tooltip: 'reader_info_template'.getString(context),
              onPressed: () => _showTemplateEditor(label, template, onTemplateChanged),
            ),
        ],
      ),
    );
  }

  /// 构建颜色选择行（对应原项目 llTipColor / llTipDividerColor）
  Widget _buildColorRow({
    required String label,
    required List<MapEntry<String, int>> presets,
    required int currentValue,
    required Color textColor,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(
                  label,
                  style: TextStyle(color: textColor, fontSize: 13),
                ),
              ),
              Expanded(
                child: Text(
                  _getColorLabel(presets, currentValue),
                  style: TextStyle(color: textColor, fontSize: 13),
                  textAlign: TextAlign.end,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildColorGrid(presets, currentValue, textColor, onChanged),
        ],
      ),
    );
  }

  /// 构建颜色网格
  Widget _buildColorGrid(
    List<MapEntry<String, int>> presets,
    int currentValue,
    Color textColor,
    ValueChanged<int> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: presets.map((preset) {
            final isSelected = preset.value == currentValue;
            final isSpecial = preset.value <= 0; // 特殊选项（跟随文字/跟随背景）
            return GestureDetector(
              onTap: () => onChanged(preset.value),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isSpecial ? null : Color(preset.value),
                      border: Border.all(
                        color: isSelected
                            ? Color(ThemeConfig.getAccentColor())
                            : textColor.withValues(alpha: 0.3),
                        width: isSelected ? 2.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: isSpecial
                        ? Center(
                            child: Text(
                              preset.key.getString(context).substring(0, 2),
                              style: TextStyle(color: textColor, fontSize: 8),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    preset.key.getString(context),
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.7),
                      fontSize: 9,
                    ),
                  ),
                ],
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
            onPressed: () => _showCustomColorPicker(currentValue, onChanged),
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

  /// 显示自定义颜色选择器对话框（对应原项目 ColorPickerDialog）
  void _showCustomColorPicker(int currentValue, ValueChanged<int> onChanged) {
    // 初始颜色：如果是特殊值则默认黑色，否则使用当前颜色
    final initialColor = currentValue > 0
        ? Color(currentValue)
        : const Color(0xFF000000);
    final controller = TextEditingController(
      text:
          '#${initialColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
    );
    Color selectedColor = initialColor;

    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Text('custom_color'.getString(context)),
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
                    labelText: 'color_value_hint'.getString(context),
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
                child: Text('cancel'.getString(context)),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onChanged(selectedColor.toARGB32());
                },
                child: Text('confirm'.getString(context)),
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

  // ==================== 操作方法 ====================

  /// 设置页眉提示内容（对应原项目 llHeaderLeft/Middle/Right 点击事件）
  /// position: 0=左侧, 1=中间, 2=右侧
  void _setHeaderTip(int position, int value) {
    setState(() {
      // 先清除跨区域重复内容（对应原项目 clearRepeat 逻辑）
      _clearRepeat(value);
      switch (position) {
        case 0:
          _tipHeaderLeft = value;
          ReadBookConfig.durConfig.tipHeaderLeft = value;
        case 1:
          _tipHeaderMiddle = value;
          ReadBookConfig.durConfig.tipHeaderMiddle = value;
        case 2:
          _tipHeaderRight = value;
          ReadBookConfig.durConfig.tipHeaderRight = value;
      }
    });
    _saveConfig();
  }

  /// 设置页脚提示内容（对应原项目 llFooterLeft/Middle/Right 点击事件）
  /// position: 0=左侧, 1=中间, 2=右侧
  void _setFooterTip(int position, int value) {
    setState(() {
      // 先清除跨区域重复内容（对应原项目 clearRepeat 逻辑）
      _clearRepeat(value);
      switch (position) {
        case 0:
          _tipFooterLeft = value;
          ReadBookConfig.durConfig.tipFooterLeft = value;
        case 1:
          _tipFooterMiddle = value;
          ReadBookConfig.durConfig.tipFooterMiddle = value;
        case 2:
          _tipFooterRight = value;
          ReadBookConfig.durConfig.tipFooterRight = value;
      }
    });
    _saveConfig();
  }

  /// 清除跨区域重复内容（对应原项目 clearRepeat 逻辑）
  ///
  /// 原项目同时检查页眉和页脚6个位置的重复
  /// 当选择某个内容时，如果其他位置已有相同内容，则将其重置为"无"
  void _clearRepeat(int value) {
    if (value == ReadTipConfig.none) return; // "无"可以重复

    // 同时检查页眉和页脚6个位置（对应原项目 clearRepeat）
    if (_tipHeaderLeft == value) {
      _tipHeaderLeft = ReadTipConfig.none;
      ReadBookConfig.durConfig.tipHeaderLeft = ReadTipConfig.none;
    }
    if (_tipHeaderMiddle == value) {
      _tipHeaderMiddle = ReadTipConfig.none;
      ReadBookConfig.durConfig.tipHeaderMiddle = ReadTipConfig.none;
    }
    if (_tipHeaderRight == value) {
      _tipHeaderRight = ReadTipConfig.none;
      ReadBookConfig.durConfig.tipHeaderRight = ReadTipConfig.none;
    }
    if (_tipFooterLeft == value) {
      _tipFooterLeft = ReadTipConfig.none;
      ReadBookConfig.durConfig.tipFooterLeft = ReadTipConfig.none;
    }
    if (_tipFooterMiddle == value) {
      _tipFooterMiddle = ReadTipConfig.none;
      ReadBookConfig.durConfig.tipFooterMiddle = ReadTipConfig.none;
    }
    if (_tipFooterRight == value) {
      _tipFooterRight = ReadTipConfig.none;
      ReadBookConfig.durConfig.tipFooterRight = ReadTipConfig.none;
    }
  }

  /// 编辑页眉页脚模板（对应上游 editTemplate）
  ///
  /// 占位符与 page_view._resolveTipTemplate 一致：中文占位符对齐上游，
  /// 英文占位符为本端既有格式。空串表示清除模板，回退到类型渲染。
  void _showTemplateEditor(
    String label,
    String? template,
    ValueChanged<String?> onSave,
  ) {
    final controller = TextEditingController(text: template ?? '');
    const placeholders = <String>[
      '{书名}', '{章节}', '{时间}', '{电量}', '{页码}',
      '{总页数}', '{阅读进度}', '{章节序号}', '{章节总数}',
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('reader_info_template'.getString(context)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: controller,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: placeholders.join(' '),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: placeholders
                    .map(
                      (p) => ActionChip(
                        label: Text(p, style: const TextStyle(fontSize: 11)),
                        onPressed: () {
                          final pos = controller.selection.baseOffset;
                          final insertPos = pos < 0 ? controller.text.length : pos;
                          controller.text = controller.text.substring(0, insertPos) +
                              p +
                              controller.text.substring(insertPos);
                          controller.selection = TextSelection.collapsed(
                            offset: insertPos + p.length,
                          );
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('cancel'.getString(context)),
          ),
          FilledButton(
            onPressed: () {
              final value = controller.text.trim();
              onSave(value.isEmpty ? null : value);
              Navigator.pop(ctx);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  }

  /// 显示提示内容选择器（对应原项目选择提示类型的弹窗）
  void _showTipContentSelector(
    String label,
    int currentValue,
    ValueChanged<int> onChanged,
  ) {
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            title: Text(I18nFmt.selectTipType(label)),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: ReadTipConfig.tipValues.length,
                itemBuilder: (context, index) {
                  final value = ReadTipConfig.tipValues[index];
                  final isSelected = value == currentValue;
                  return ListTile(
                    leading: Icon(
                      isSelected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: isSelected
                          ? Color(ThemeConfig.getAccentColor())
                          : null,
                    ),
                    title: Text(
                      (_tipNameKeys[value] ?? 'unknown_value').getString(
                        context,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(ctx);
                      onChanged(value);
                    },
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  /// 获取颜色标签
  String _getColorLabel(List<MapEntry<String, int>> presets, int currentValue) {
    for (final preset in presets) {
      if (preset.value == currentValue) {
        return preset.key.getString(context);
      }
    }
    return 'custom_label'.getString(context);
  }

  /// 保存配置（对应原项目保存配置逻辑）
  void _saveConfig() {
    unawaited(ReadBookConfig.saveConfigList());
    postEvent(EventBus.upConfig, [2]);
  }

  /// 保存标题排版相关配置
  ///
  /// 标题字体/字重/行距改变后，必须同时 upStyle（8：重建 painters/measures）
  /// 与 loadContent（5：按新行距重新排版当前章），否则只对新加载的章节生效。
  /// 对应原项目 postEvent(EventBus.UP_CONFIG, arrayListOf(8, 5))。
  void _saveTitleConfig() {
    unawaited(ReadBookConfig.saveConfigList());
    postEvent(EventBus.upConfig, [8, 5]);
  }

  /// 标题字体选择完成（对应原项目 TipConfigDialog.selectFont）
  ///
  /// 空路径表示选择「系统默认字体」——上游此时把 titleFont 置空，
  /// 即回到「跟随正文字体」。
  void _onTitleFontSelected(String path) {
    if (path == _titleFont) return;
    setState(() => _titleFont = path);
    ReadBookConfig().titleFont = path;
    // 触发重新排版（对应原项目 postEvent(EventBus.UP_CONFIG, arrayListOf(8, 5))）
    _saveTitleConfig();
  }
}

/// 标题字体选择回调（对应原项目 TipConfigDialog 实现 FontSelectDialog.CallBack）
///
/// 原项目 `override val curFontPath get() = ReadBookConfig.titleFont`，
/// selectFont 后写回 titleFont 并发 UP_CONFIG 触发重新排版。
class _TitleFontCallback implements FontSelectDialogCallback {
  final _TipConfigDialogState state;
  _TitleFontCallback(this.state);

  @override
  String get curFontPath => state._titleFont;

  @override
  void selectFont(String path) {
    state._onTitleFontSelected(path);
  }
}
