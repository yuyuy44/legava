import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/constants/event_bus.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/config/read_book_config.dart';
import 'package:legava_flutter/helpers/config/read_tip_config.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/color_utils.dart';

import 'draggable_sheet.dart';

/// 提示配置对话框 - 对应原 Android 项目的 TipConfigDialog.kt / dialog_tip_config.xml
///
/// 提供阅读器顶部/底部提示信息的配置功能，包括：
/// - 标题设置（位置、字号偏移、上下间距）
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

  // ==================== 标题位置选项 ====================
  /// key 存储 i18n key，运行时通过 key.getString(context) 解析
  static const List<MapEntry<String, int>> _titleModeOptions = [
    MapEntry('align_left', 0),
    MapEntry('title_center', 1),
    MapEntry('hide', 2),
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
  }

  /// 获取底部背景色（对应原项目 context.bottomBackground）
  Color _getBottomBackgroundColor() {
    final isNight = AppConfig.instance.isNightTheme;
    if (isNight) {
      return Color(AppConfig.instance.colorBottomBackgroundNight);
    } else {
      return Color(AppConfig.instance.colorBottomBackground);
    }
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
                            _saveConfig();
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
                            ReadBookConfig.durConfig.titleTopSpacing = _titleTopSpacing;
                            _saveConfig();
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
                            setState(() => _titleBottomSpacing = value.toInt());
                            ReadBookConfig.durConfig.titleBottomSpacing =
                                _titleBottomSpacing;
                            _saveConfig();
                          },
                        ),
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
                        ),
                        _buildTipContentRow(
                          label: 'align_middle'.getString(context),
                          currentValue: _tipHeaderMiddle,
                          textColor: textColor,
                          onChanged: (value) => _setHeaderTip(1, value),
                        ),
                        _buildTipContentRow(
                          label: 'right_side'.getString(context),
                          currentValue: _tipHeaderRight,
                          textColor: textColor,
                          onChanged: (value) => _setHeaderTip(2, value),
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
                        ),
                        _buildTipContentRow(
                          label: 'align_middle'.getString(context),
                          currentValue: _tipFooterMiddle,
                          textColor: textColor,
                          onChanged: (value) => _setFooterTip(1, value),
                        ),
                        _buildTipContentRow(
                          label: 'right_side'.getString(context),
                          currentValue: _tipFooterRight,
                          textColor: textColor,
                          onChanged: (value) => _setFooterTip(2, value),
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
                            ReadBookConfig.durConfig.tipDividerColor = _tipDividerColor;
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
            icon: Icon(Icons.close, color: textColor, size: 20),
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
                  _saveConfig();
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

  /// 构建滑块行（对应原项目 DetailSeekBar: dsbTitleSize, dsbTitleTop, dsbTitleBottom）
  Widget _buildSliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required String valueText,
    required Color textColor,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 72,
                child: Text(
                  label,
                  style: TextStyle(color: textColor, fontSize: 13),
                ),
              ),
              Expanded(
                child: Slider(
                  value: value.clamp(min, max),
                  min: min,
                  max: max,
                  divisions: (max - min).toInt(),
                  onChanged: onChanged,
                ),
              ),
              SizedBox(
                width: 32,
                child: Text(
                  valueText,
                  textAlign: TextAlign.end,
                  style: TextStyle(color: textColor, fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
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
            return Expanded(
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
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  /// 构建提示内容选择行（对应原项目 llHeaderLeft/Middle/Right, llFooterLeft/Middle/Right）
  Widget _buildTipContentRow({
    required String label,
    required int currentValue,
    required Color textColor,
    required ValueChanged<int> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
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
                (_tipNameKeys[currentValue] ?? 'none_value').getString(context),
                style: TextStyle(color: textColor, fontSize: 13),
              ),
            ),
            Icon(Icons.chevron_right, color: textColor.withValues(alpha: 0.5), size: 18),
          ],
        ),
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
                              style: TextStyle(
                                color: textColor,
                                fontSize: 8,
                              ),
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
  void _showCustomColorPicker(
    int currentValue,
    ValueChanged<int> onChanged,
  ) {
    // 初始颜色：如果是特殊值则默认黑色，否则使用当前颜色
    final initialColor = currentValue > 0 ? Color(currentValue) : const Color(0xFF000000);
    final controller = TextEditingController(
      text: '#${initialColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
    );
    Color selectedColor = initialColor;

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
                children: [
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
                      final hex = '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';
                      controller.text = hex;
                      setDialogState(() => selectedColor = color);
                    },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: color,
                        border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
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

  /// 显示提示内容选择器（对应原项目选择提示类型的弹窗）
  void _showTipContentSelector(
    String label,
    int currentValue,
    ValueChanged<int> onChanged,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(AppI18n.tFormat('select_tip_type', [label])),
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
                    (_tipNameKeys[value] ?? 'unknown_value').getString(context),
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
    ReadBookConfig.saveConfigList();
    postEvent(EventBus.upConfig, [2]);
  }
}
