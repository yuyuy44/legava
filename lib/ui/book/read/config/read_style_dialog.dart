import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/page_anim.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/ui/book/read/config/bg_text_config_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/padding_config_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/tip_config_dialog.dart';
import 'package:legado_flutter/ui/font/font_select_dialog.dart';

/// 阅读样式对话框 - 对应原 Android 项目的 ReadStyleDialog.kt
///
/// 对齐原项目 dialog_read_book_style.xml 布局：
/// 1. 顶部按钮行：字体粗细、字体选择、缩进、繁简转换、边距、提示信息
/// 2. 字号滑块
/// 3. 字间距滑块
/// 4. 行距滑块
/// 5. 段间距滑块
/// 6. 翻页动画 RadioGroup
/// 7. 背景主题样式横向列表
class ReadStyleDialog extends StatefulWidget {
  const ReadStyleDialog({super.key});

  @override
  State<ReadStyleDialog> createState() => _ReadStyleDialogState();
}

class _ReadStyleDialogState extends State<ReadStyleDialog> {
  late int _textSize;
  late double _letterSpacing;
  late int _lineSpacingExtra;
  late int _paragraphSpacing;
  late int _textBold;
  late int _pageAnim;
  late int _styleSelect;

  @override
  void initState() {
    super.initState();
    final config = ReadBookConfig.durConfig;
    _textSize = config.textSize;
    _letterSpacing = config.letterSpacing;
    _lineSpacingExtra = config.lineSpacingExtra;
    _paragraphSpacing = config.paragraphSpacing;
    _textBold = config.textBold;
    _pageAnim = config.curPageAnim();
    _styleSelect = ReadBookConfig.styleSelect;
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
                // 顶部按钮行（对应原项目第一行：字体粗细、字体、缩进、繁简转换、边距、提示信息）
                _buildTopButtonRow(textColor),

                // 字号滑块（对应原项目 dsb_text_size）
                _buildDetailSeekBar(
                  title: '字号',
                  value: (_textSize - 5).toDouble(),
                  max: 45,
                  valueFormat: (_textSize - 5).toString(),
                  textColor: textColor,
                  onChanged: (value) {
                    setState(() => _textSize = value.toInt() + 5);
                    ReadBookConfig.durConfig.textSize = _textSize;
                    _notifyConfigChanged();
                  },
                ),

                // 字间距滑块（对应原项目 dsb_text_letter_spacing）
                _buildDetailSeekBar(
                  title: '字间距',
                  value: (_letterSpacing * 100 + 50),
                  max: 100,
                  valueFormat: _letterSpacing.toStringAsFixed(2),
                  textColor: textColor,
                  onChanged: (value) {
                    setState(() => _letterSpacing = (value - 50) / 100);
                    ReadBookConfig.durConfig.letterSpacing = _letterSpacing;
                    _notifyConfigChanged();
                  },
                ),

                // 行距滑块（对应原项目 dsb_line_size）
                _buildDetailSeekBar(
                  title: '行距',
                  value: _lineSpacingExtra.toDouble(),
                  max: 20,
                  valueFormat: ((_lineSpacingExtra - 10) / 10).toStringAsFixed(1),
                  textColor: textColor,
                  onChanged: (value) {
                    setState(() => _lineSpacingExtra = value.toInt());
                    ReadBookConfig.durConfig.lineSpacingExtra = _lineSpacingExtra;
                    _notifyConfigChanged();
                  },
                ),

                // 段间距滑块（对应原项目 dsb_paragraph_spacing）
                _buildDetailSeekBar(
                  title: '段距',
                  value: _paragraphSpacing.toDouble(),
                  max: 20,
                  valueFormat: (_paragraphSpacing / 10).toStringAsFixed(1),
                  textColor: textColor,
                  onChanged: (value) {
                    setState(() => _paragraphSpacing = value.toInt());
                    ReadBookConfig.durConfig.paragraphSpacing = _paragraphSpacing;
                    _notifyConfigChanged();
                  },
                ),

                // 分隔线
                _buildDivider(),

                // 翻页动画（对应原项目 tv_page_anim + rg_page_anim）
                _buildPageAnimSection(textColor),

                // 分隔线
                _buildDivider(),

                // 背景主题样式（对应原项目 tv_bg_ts + rv_style）
                _buildStyleSection(textColor),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建顶部按钮行（对应原项目第一行按钮）
  Widget _buildTopButtonRow(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          // 字体粗细（对应原项目 text_font_weight_converter）
          _buildTopButton(
            label: _textBold == 1 ? '粗体' : (_textBold == 2 ? '细体' : '正常'),
            textColor: textColor,
            onTap: _cycleTextBold,
          ),
          const Spacer(),
          // 字体选择（对应原项目 tv_text_font）
          _buildTopButton(
            label: '字体',
            textColor: textColor,
            onTap: _showFontSelect,
          ),
          const Spacer(),
          // 缩进（对应原项目 tv_text_indent）
          _buildTopButton(
            label: '缩进',
            textColor: textColor,
            onTap: _showIndentSelect,
          ),
          const Spacer(),
          // 繁简转换（对应原项目 chinese_converter）
          _buildTopButton(
            label: _getChineseConverterLabel(),
            textColor: textColor,
            onTap: _cycleChineseConverter,
          ),
          const Spacer(),
          // 边距（对应原项目 tv_padding）
          _buildTopButton(
            label: '边距',
            textColor: textColor,
            onTap: _showPaddingConfig,
          ),
          const Spacer(),
          // 提示信息（对应原项目 tv_tip）
          _buildTopButton(
            label: '提示',
            textColor: textColor,
            onTap: _showTipConfig,
          ),
        ],
      ),
    );
  }

  Widget _buildTopButton({
    required String label,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(color: textColor.withValues(alpha: 0.3)),
          borderRadius: BorderRadius.circular(3),
        ),
        child: Text(
          label,
          style: TextStyle(color: textColor, fontSize: 14),
        ),
      ),
    );
  }

  /// 构建详细滑块（对应原项目 DetailSeekBar）
  Widget _buildDetailSeekBar({
    required String title,
    required double value,
    required double max,
    required String valueFormat,
    required Color textColor,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(color: textColor, fontSize: 13),
              ),
              const Spacer(),
              Text(
                valueFormat,
                style: TextStyle(color: textColor, fontSize: 13),
              ),
            ],
          ),
          Slider(
            value: value.clamp(0, max),
            min: 0,
            max: max,
            divisions: max.toInt(),
            onChanged: onChanged,
          ),
        ],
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

  /// 构建翻页动画选择区域（对应原项目 tv_page_anim + rg_page_anim）
  Widget _buildPageAnimSection(Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '翻页动画',
              style: TextStyle(
                color: textColor.withValues(alpha: 0.75),
                fontSize: 12,
              ),
            ),
          ),
          Row(
            children: List.generate(5, (index) {
              final isSelected = index == _pageAnim;
              return Expanded(
                child: GestureDetector(
                  onTap: () => _setPageAnim(index),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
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
                      PageAnim.getAnimName(index),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: textColor, fontSize: 12),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  /// 构建背景主题样式区域（对应原项目 tv_bg_ts + cb_share_layout + rv_style）
  Widget _buildStyleSection(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '文字背景样式',
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.75),
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                '共享排版',
                style: TextStyle(color: textColor, fontSize: 12),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: ReadBookConfig.instance.shareLayout,
                  onChanged: (value) {
                    setState(() {
                      ReadBookConfig.instance.shareLayout = value ?? false;
                    });
                    _notifyConfigChanged();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 样式横向列表（对应原项目 rv_style）
          SizedBox(
            height: 80,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: ReadBookConfig.configList.length + 1,
              itemBuilder: (context, index) {
                if (index == ReadBookConfig.configList.length) {
                  // 添加按钮（对应原项目 styleAdapter.addFooterView）
                  return _buildAddStyleItem(textColor);
                }
                return _buildStyleItem(index, textColor);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 构建样式项（对应原项目 item_read_style.xml）
  Widget _buildStyleItem(int index, Color textColor) {
    final config = ReadBookConfig.configList[index];
    final isSelected = index == _styleSelect;
    final bgColor = _parseConfigBgColor(config);
    final fgColor = _parseConfigTextColor(config);

    return GestureDetector(
      onTap: () => _changeStyleSelect(index),
      onLongPress: () => _showBgTextConfig(index),
      child: Container(
        width: 70,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : fgColor.withValues(alpha: 0.3),
            width: isSelected ? 2 : 1,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          config.name.isEmpty ? '文字' : config.name,
          style: TextStyle(
            color: fgColor,
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }

  /// 构建添加样式按钮
  Widget _buildAddStyleItem(Color textColor) {
    return GestureDetector(
      onTap: () {
        ReadBookConfig.configList.add(Config());
        ReadBookConfig.saveConfigList();
        setState(() {});
      },
      child: Container(
        width: 70,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: textColor.withValues(alpha: 0.3)),
        ),
        alignment: Alignment.center,
        child: Icon(Icons.add, color: textColor, size: 24),
      ),
    );
  }

  // ==================== 操作方法 ====================

  /// 切换字体粗细（对应原项目 textFontWeightConverter）
  void _cycleTextBold() {
    setState(() {
      _textBold = (_textBold + 1) % 3;
      ReadBookConfig.durConfig.textBold = _textBold;
    });
    _notifyConfigChanged();
  }

  /// 显示字体选择（对应原项目 tvTextFont.setOnClickListener）
  void _showFontSelect() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FontSelectDialog(
        callback: _FontSelectCallback(this),
      ),
    );
  }

  /// 显示缩进选择（对应原项目 tvTextIndent.setOnClickListener）
  void _showIndentSelect() {
    final indentOptions = ['无缩进', '1格缩进', '2格缩进', '3格缩进', '4格缩进'];
    final currentIndent = ReadBookConfig.durConfig.paragraphIndent;
    int selectedIndex = 0;
    if (currentIndent.contains('\u3000')) {
      selectedIndex = currentIndent.runes.where((r) => r == 0x3000).length;
    }

    showDialog(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('缩进'),
        children: indentOptions.asMap().entries.map((entry) {
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(ctx);
              final indent = '\u3000' * entry.key;
              ReadBookConfig.durConfig.paragraphIndent = indent;
              _notifyConfigChanged();
            },
            child: Row(
              children: [
                if (entry.key == selectedIndex)
                  const Icon(Icons.check, size: 16)
                else
                  const SizedBox(width: 16),
                const SizedBox(width: 8),
                Text(entry.value),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  /// 获取繁简转换标签
  String _getChineseConverterLabel() {
    final type = AppConfig.instance.chineseConverterType;
    switch (type) {
      case 1:
        return '繁→简';
      case 2:
        return '简→繁';
      default:
        return '繁简';
    }
  }

  /// 切换繁简转换（对应原项目 chineseConverter）
  void _cycleChineseConverter() {
    final type = AppConfig.instance.chineseConverterType;
    AppConfig.instance.chineseConverterType = (type + 1) % 3;
    setState(() {});
    _notifyConfigChanged();
  }

  /// 显示边距配置（对应原项目 tvPadding.setOnClickListener）
  void _showPaddingConfig() {
    Navigator.pop(context);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PaddingConfigDialog(),
    );
  }

  /// 显示提示信息配置（对应原项目 tvTip.setOnClickListener）
  void _showTipConfig() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const TipConfigDialog(),
    );
  }

  /// 设置翻页动画（对应原项目 rgPageAnim.setOnCheckedChangeListener）
  void _setPageAnim(int anim) {
    setState(() => _pageAnim = anim);
    ReadBookConfig.durConfig.setCurPageAnim(anim);
    ReadBookConfig.saveConfigList();
    _notifyConfigChanged();
  }

  /// 切换样式选择（对应原项目 changeBgTextConfig）
  void _changeStyleSelect(int index) {
    if (index != _styleSelect) {
      setState(() => _styleSelect = index);
      ReadBookConfig.styleSelect = index;
      // 重新加载当前配置的值
      final config = ReadBookConfig.durConfig;
      setState(() {
        _textSize = config.textSize;
        _letterSpacing = config.letterSpacing;
        _lineSpacingExtra = config.lineSpacingExtra;
        _paragraphSpacing = config.paragraphSpacing;
        _textBold = config.textBold;
        _pageAnim = config.curPageAnim();
      });
      _notifyConfigChanged();
    }
  }

  /// 显示背景文字配置（对应原项目 showBgTextConfig）
  void _showBgTextConfig(int index) {
    _changeStyleSelect(index);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BgTextConfigDialog(configIndex: index),
    );
  }

  /// 通知配置变更（对应原项目 postEvent(EventBus.UP_CONFIG, ...)）
  void _notifyConfigChanged() {
    ReadBookConfig.saveConfigList();
  }

  /// 解析配置背景颜色
  Color _parseConfigBgColor(Config config) {
    try {
      final bgStr = config.curBgStr();
      if (bgStr.startsWith('#')) {
        final hex = bgStr.substring(1);
        if (hex.length == 6) {
          return Color(0xFF000000 | int.parse(hex, radix: 16));
        }
        return Color(int.parse(hex, radix: 16));
      }
    } catch (_) {}
    return const Color(0xFFEEEEEE);
  }

  /// 解析配置文字颜色
  Color _parseConfigTextColor(Config config) {
    return Color(config.curTextColor());
  }
}

/// 字体选择回调（对应原项目 ReadStyleDialog 实现 FontSelectDialog.CallBack）
class _FontSelectCallback implements FontSelectDialogCallback {
  final _ReadStyleDialogState _dialog;

  _FontSelectCallback(this._dialog);

  @override
  String get curFontPath => ReadBookConfig.durConfig.textFont;

  @override
  void selectFont(String path) {
    if (path != ReadBookConfig.durConfig.textFont || path.isEmpty) {
      ReadBookConfig.durConfig.textFont = path;
      _dialog._notifyConfigChanged();
    }
  }
}
