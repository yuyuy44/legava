import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/helpers/config/read_tip_config.dart';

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
  static const List<MapEntry<String, int>> _tipColorPresets = [
    MapEntry('跟随文字', 0),
    MapEntry('黑色', 0xFF000000),
    MapEntry('深灰', 0xFF444444),
    MapEntry('灰色', 0xFF888888),
    MapEntry('浅灰', 0xFFCCCCCC),
    MapEntry('白色', 0xFFFFFFFF),
    MapEntry('红色', 0xFFFF4444),
    MapEntry('绿色', 0xFF44AA44),
    MapEntry('蓝色', 0xFF4444FF),
    MapEntry('黄色', 0xFFFFFF44),
    MapEntry('紫色', 0xFFAA44AA),
    MapEntry('青色', 0xFF44AAAA),
    MapEntry('橙色', 0xFFFFAA44),
    MapEntry('棕色', 0xFF8B4513),
  ];

  /// 分隔线颜色预设（-1=跟随背景, 0=跟随文字）
  static const List<MapEntry<String, int>> _tipDividerColorPresets = [
    MapEntry('跟随背景', -1),
    MapEntry('跟随文字', 0),
    MapEntry('黑色', 0xFF000000),
    MapEntry('深灰', 0xFF444444),
    MapEntry('灰色', 0xFF888888),
    MapEntry('浅灰', 0xFFCCCCCC),
    MapEntry('白色', 0xFFFFFFFF),
    MapEntry('红色', 0xFFFF4444),
    MapEntry('绿色', 0xFF44AA44),
    MapEntry('蓝色', 0xFF4444FF),
    MapEntry('黄色', 0xFFFFFF44),
    MapEntry('紫色', 0xFFAA44AA),
    MapEntry('青色', 0xFF44AAAA),
    MapEntry('橙色', 0xFFFFAA44),
    MapEntry('棕色', 0xFF8B4513),
  ];

  // ==================== 标题位置选项 ====================
  static const List<MapEntry<String, int>> _titleModeOptions = [
    MapEntry('居左', 0),
    MapEntry('居中', 1),
    MapEntry('隐藏', 2),
  ];

  // ==================== 页眉显示模式 ====================
  static const List<MapEntry<String, int>> _headerModeOptions = [
    MapEntry('状态栏显示时隐藏', 0),
    MapEntry('显示', 1),
    MapEntry('隐藏', 2),
  ];

  // ==================== 页脚显示模式 ====================
  static const List<MapEntry<String, int>> _footerModeOptions = [
    MapEntry('显示', 0),
    MapEntry('隐藏', 1),
  ];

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

  @override
  Widget build(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    final textColor = isLight ? Colors.black87 : Colors.white70;
    final bgColor = isLight ? const Color(0xFFEEEEEE) : const Color(0xFF2C2C2C);

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 标题栏
                _buildTitleBar(textColor),
                // 标题设置
                _buildSectionLabel('标题设置', textColor),
                _buildTitleModeRow(textColor),
                _buildSliderRow(
                  label: '字号偏移',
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
                  label: '上方间距',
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
                  label: '下方间距',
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
                _buildSectionLabel('页眉设置', textColor),
                _buildModeRow(
                  label: '显示模式',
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
                  label: '左侧',
                  currentValue: _tipHeaderLeft,
                  textColor: textColor,
                  onChanged: (value) => _setHeaderTip(0, value),
                ),
                _buildTipContentRow(
                  label: '中间',
                  currentValue: _tipHeaderMiddle,
                  textColor: textColor,
                  onChanged: (value) => _setHeaderTip(1, value),
                ),
                _buildTipContentRow(
                  label: '右侧',
                  currentValue: _tipHeaderRight,
                  textColor: textColor,
                  onChanged: (value) => _setHeaderTip(2, value),
                ),
                _buildDivider(),
                // 页脚设置
                _buildSectionLabel('页脚设置', textColor),
                _buildModeRow(
                  label: '显示模式',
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
                  label: '左侧',
                  currentValue: _tipFooterLeft,
                  textColor: textColor,
                  onChanged: (value) => _setFooterTip(0, value),
                ),
                _buildTipContentRow(
                  label: '中间',
                  currentValue: _tipFooterMiddle,
                  textColor: textColor,
                  onChanged: (value) => _setFooterTip(1, value),
                ),
                _buildTipContentRow(
                  label: '右侧',
                  currentValue: _tipFooterRight,
                  textColor: textColor,
                  onChanged: (value) => _setFooterTip(2, value),
                ),
                _buildDivider(),
                // 颜色设置
                _buildSectionLabel('颜色设置', textColor),
                _buildColorRow(
                  label: '提示文字颜色',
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
                  label: '分隔线颜色',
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
            '提示配置',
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
              '标题位置',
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
                    option.key,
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
                    option.key,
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
                ReadTipConfig.tipNames[currentValue] ?? '无',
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
    return Wrap(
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
                        ? Theme.of(context).colorScheme.primary
                        : textColor.withValues(alpha: 0.3),
                    width: isSelected ? 2.5 : 1,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: isSpecial
                    ? Center(
                        child: Text(
                          preset.key.substring(0, 2),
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
                preset.key,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.7),
                  fontSize: 9,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  // ==================== 操作方法 ====================

  /// 设置页眉提示内容（对应原项目 llHeaderLeft/Middle/Right 点击事件）
  /// position: 0=左侧, 1=中间, 2=右侧
  void _setHeaderTip(int position, int value) {
    setState(() {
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
      // 清除同区域重复内容（对应原项目 clearRepeat 逻辑）
      _clearRepeat('header', position, value);
    });
    _saveConfig();
  }

  /// 设置页脚提示内容（对应原项目 llFooterLeft/Middle/Right 点击事件）
  /// position: 0=左侧, 1=中间, 2=右侧
  void _setFooterTip(int position, int value) {
    setState(() {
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
      // 清除同区域重复内容（对应原项目 clearRepeat 逻辑）
      _clearRepeat('footer', position, value);
    });
    _saveConfig();
  }

  /// 清除同区域重复内容（对应原项目 clearRepeat 逻辑）
  ///
  /// 同一区域（页眉或页脚）内，同一位置不能有重复内容
  /// 当选择某个内容时，如果其他位置已有相同内容，则将其重置为"无"
  void _clearRepeat(String section, int position, int value) {
    if (value == ReadTipConfig.none) return; // "无"可以重复

    if (section == 'header') {
      if (position != 0 && _tipHeaderLeft == value) {
        _tipHeaderLeft = ReadTipConfig.none;
        ReadBookConfig.durConfig.tipHeaderLeft = ReadTipConfig.none;
      }
      if (position != 1 && _tipHeaderMiddle == value) {
        _tipHeaderMiddle = ReadTipConfig.none;
        ReadBookConfig.durConfig.tipHeaderMiddle = ReadTipConfig.none;
      }
      if (position != 2 && _tipHeaderRight == value) {
        _tipHeaderRight = ReadTipConfig.none;
        ReadBookConfig.durConfig.tipHeaderRight = ReadTipConfig.none;
      }
    } else if (section == 'footer') {
      if (position != 0 && _tipFooterLeft == value) {
        _tipFooterLeft = ReadTipConfig.none;
        ReadBookConfig.durConfig.tipFooterLeft = ReadTipConfig.none;
      }
      if (position != 1 && _tipFooterMiddle == value) {
        _tipFooterMiddle = ReadTipConfig.none;
        ReadBookConfig.durConfig.tipFooterMiddle = ReadTipConfig.none;
      }
      if (position != 2 && _tipFooterRight == value) {
        _tipFooterRight = ReadTipConfig.none;
        ReadBookConfig.durConfig.tipFooterRight = ReadTipConfig.none;
      }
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
          title: Text('选择$label提示类型'),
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
                        ? Theme.of(context).colorScheme.primary
                        : null,
                  ),
                  title: Text(ReadTipConfig.tipNames[value] ?? '未知'),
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
        return preset.key;
      }
    }
    return '自定义';
  }

  /// 保存配置（对应原项目保存配置逻辑）
  void _saveConfig() {
    ReadBookConfig.saveConfigList();
    postEvent(EventBus.upConfig, [2]);
  }
}
