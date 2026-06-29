import 'dart:io';
import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/constants/page_anim.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/ui/book/read/config/bg_text_config_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/draggable_sheet.dart';
import 'package:legado_flutter/ui/book/read/config/padding_config_dialog.dart';
import 'package:legado_flutter/ui/book/read/config/tip_config_dialog.dart';
import 'package:legado_flutter/ui/font/font_select_dialog.dart';
import 'package:legado_flutter/utils/chinese_utils.dart';
import 'package:legado_flutter/utils/color_utils.dart';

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
    // 跟随阅读配置的背景色和文字色（与 read_menu 一致的沉浸式颜色）
    final accentColor = Theme.of(context).colorScheme.primary;
    final bgColor = _getDialogBgColor();
    final textColor = _getDialogTextColor();

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 Dialog 点击外部关闭行为）
      // Align 占满全屏但只有底部有 Material，上方空白区域需要响应点击关闭
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.bottomCenter,
        // 对应原项目 ReadStyleDialog.onStart: setLayout(MATCH_PARENT, WRAP_CONTENT)
        // SizedBox(width: double.infinity) 使对话框全屏宽，对齐原项目行为
        child: SizedBox(
          width: double.infinity,
          child: Material(
          color: bgColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
          child: SafeArea(
            top: false,
            child: DraggableSheet(
              handleColor: textColor,
              child: SingleChildScrollView(
                child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                // 顶部按钮行（对应原项目第一行：字体粗细、字体、缩进、繁简转换、边距、提示信息）
                _buildTopButtonRow(textColor, accentColor),

                // 字号滑块（对应原项目 dsb_text_size）
                _buildDetailSeekBar(
                  title: '字号',
                  value: (_textSize - 5).toDouble(),
                  max: 45,
                  valueFormat: (_textSize - 5).toString(),
                  textColor: textColor,
                  accentColor: accentColor,
                  onChanged: (value) {
                    setState(() => _textSize = value.toInt() + 5);
                    ReadBookConfig.durConfig.textSize = _textSize;
                    _notifyConfigChanged([8, 5]);
                  },
                ),

                // 字间距滑块（对应原项目 dsb_text_letter_spacing）
                _buildDetailSeekBar(
                  title: '字距',
                  value: (_letterSpacing * 100 + 50),
                  max: 100,
                  valueFormat: _letterSpacing.toStringAsFixed(2),
                  textColor: textColor,
                  accentColor: accentColor,
                  onChanged: (value) {
                    setState(() => _letterSpacing = (value - 50) / 100);
                    ReadBookConfig.durConfig.letterSpacing = _letterSpacing;
                    _notifyConfigChanged([8, 5]);
                  },
                ),

                // 行距滑块（对应原项目 dsb_line_size）
                _buildDetailSeekBar(
                  title: '行距',
                  value: _lineSpacingExtra.toDouble(),
                  max: 20,
                  valueFormat: ((_lineSpacingExtra - 10) / 10).toStringAsFixed(1),
                  textColor: textColor,
                  accentColor: accentColor,
                  onChanged: (value) {
                    setState(() => _lineSpacingExtra = value.toInt());
                    ReadBookConfig.durConfig.lineSpacingExtra = _lineSpacingExtra;
                    _notifyConfigChanged([8, 5]);
                  },
                ),

                // 段间距滑块（对应原项目 dsb_paragraph_spacing）
                _buildDetailSeekBar(
                  title: '段距',
                  value: _paragraphSpacing.toDouble(),
                  max: 20,
                  valueFormat: (_paragraphSpacing / 10).toStringAsFixed(1),
                  textColor: textColor,
                  accentColor: accentColor,
                  onChanged: (value) {
                    setState(() => _paragraphSpacing = value.toInt());
                    ReadBookConfig.durConfig.paragraphSpacing = _paragraphSpacing;
                    _notifyConfigChanged([8, 5]);
                  },
                ),

                // 分隔线
                _buildDivider(),

                // 翻页动画（对应原项目 tv_page_anim + rg_page_anim）
                _buildPageAnimSection(textColor, accentColor),

                // 分隔线
                _buildDivider(),

                // 背景主题样式（对应原项目 tv_bg_ts + rv_style）
                _buildStyleSection(textColor, accentColor),
              ],
            ),
          ),
        ),
        ),
        ),
        ),
      ),
    );
  }

  /// 获取对话框背景色（跟随阅读配置）
  Color _getDialogBgColor() {
    final immersiveMenu = AppConfig.instance.readBarStyleFollowPage &&
        ReadBookConfig.durConfig.curBgType() == 0;
    if (immersiveMenu) {
      try {
        final bgStr = ReadBookConfig.durConfig.curBgStr();
        final hex = bgStr.startsWith('#') ? bgStr.substring(1) : bgStr;
        return Color(0xFF000000 | int.parse(hex, radix: 16));
      } catch (_) {}
    }
    // 非沉浸模式：使用主题 bottomBackground
    final isNight = AppConfig.instance.isNightTheme;
    if (isNight) {
      return Color(AppConfig.instance.colorBottomBackgroundNight);
    }
    return Color(AppConfig.instance.colorBottomBackground);
  }

  /// 获取对话框文字色（跟随阅读配置）
  Color _getDialogTextColor() {
    final immersiveMenu = AppConfig.instance.readBarStyleFollowPage &&
        ReadBookConfig.durConfig.curBgType() == 0;
    if (immersiveMenu) {
      return Color(ReadBookConfig.durConfig.curTextColor());
    }
    return ColorUtils.getContrastColor(_getDialogBgColor());
  }

  /// 构建顶部按钮行（对应原项目第一行按钮）
  ///
  /// 对齐原项目布局：wrap_content 按钮 + Space(weight=1) 均匀间距
  /// 每个按钮文字居中对齐（对应原项目 android:gravity="center"）
  Widget _buildTopButtonRow(Color textColor, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        children: [
          // 字体粗细（对应原项目 text_font_weight_converter）
          _buildTopButton(
            label: _textBold == 1 ? '粗体' : (_textBold == 2 ? '细体' : '正常'),
            textColor: textColor,
            accentColor: accentColor,
            isSelected: _textBold != 0,
            onTap: _cycleTextBold,
          ),
          const Spacer(),
          // 字体选择（对应原项目 tv_text_font）
          _buildTopButton(
            label: '字体',
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showFontSelect,
          ),
          const Spacer(),
          // 缩进（对应原项目 tv_text_indent）
          _buildTopButton(
            label: '缩进',
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showIndentSelect,
          ),
          const Spacer(),
          // 繁简转换（对应原项目 chinese_converter）
          _buildTopButton(
            label: _getChineseConverterLabel(),
            textColor: textColor,
            accentColor: accentColor,
            isSelected: AppConfig.instance.chineseConverterType != 0,
            onTap: _cycleChineseConverter,
          ),
          const Spacer(),
          // 边距（对应原项目 tv_padding）
          _buildTopButton(
            label: '边距',
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showPaddingConfig,
          ),
          const Spacer(),
          // 提示信息（对应原项目 tv_tip，原项目标签为"信息"）
          // Flutter 改为"顶栏底栏"以明确该按钮用于自定义顶栏和底栏内容
          _buildTopButton(
            label: '顶栏底栏',
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showTipConfig,
          ),
        ],
      ),
    );
  }

  Widget _buildTopButton({
    required String label,
    required Color textColor,
    required Color accentColor,
    required VoidCallback onTap,
    bool isSelected = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? accentColor : textColor.withValues(alpha: 0.3),
          ),
          borderRadius: BorderRadius.circular(3),
        ),
        // 对齐原项目 android:gravity="center"，文字在按钮内居中
        alignment: Alignment.center,
        child: Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isSelected ? accentColor : textColor,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  /// 构建详细滑块（对应原项目 DetailSeekBar）
  /// 布局：[标题] [减号按钮] [Slider] [加号按钮] [当前值]
  Widget _buildDetailSeekBar({
    required String title,
    required double value,
    required double max,
    required String valueFormat,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          // 标题（对应原项目 tv_seek_title，宽度60dp）
          SizedBox(
            width: 60,
            child: Text(
              title,
              style: TextStyle(color: textColor, fontSize: 13),
            ),
          ),
          // 减号按钮（对应原项目 iv_seek_reduce）
          GestureDetector(
            onTap: () {
              final newValue = (value - 1).clamp(0.0, max);
              onChanged(newValue);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.remove, size: 20, color: textColor),
            ),
          ),
          // 滑块（对应原项目 seek_bar，权重4）
          Expanded(
            flex: 4,
            child: SliderTheme(
              data: SliderThemeData(
                activeTrackColor: accentColor,
                thumbColor: accentColor,
                inactiveTrackColor: textColor.withValues(alpha: 0.3),
                overlayColor: accentColor.withValues(alpha: 0.12),
                trackHeight: 3,
              ),
              child: Slider(
                value: value.clamp(0, max),
                min: 0,
                max: max,
                divisions: max.toInt(),
                onChanged: onChanged,
              ),
            ),
          ),
          // 加号按钮（对应原项目 iv_seek_plus）
          GestureDetector(
            onTap: () {
              final newValue = (value + 1).clamp(0.0, max);
              onChanged(newValue);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Icon(Icons.add, size: 20, color: textColor),
            ),
          ),
          // 当前值（对应原项目 tv_seek_value，宽度60dp，右对齐）
          SizedBox(
            width: 60,
            child: Text(
              valueFormat,
              textAlign: TextAlign.right,
              style: TextStyle(color: textColor, fontSize: 13),
            ),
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
  Widget _buildPageAnimSection(Color textColor, Color accentColor) {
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
                    // 对应原项目 ThemeRadioNoButton：2dp 圆角、2dp 边框
                    // 选中：实心 accentColor 背景 + accentColor 边框 + 白色文字
                    // 未选中：透明背景 + textColor 边框 + textColor 文字
                    decoration: BoxDecoration(
                      color: isSelected ? accentColor : Colors.transparent,
                      border: Border.all(
                        color: isSelected ? accentColor : textColor,
                        width: 2,
                      ),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: Text(
                      PageAnim.getAnimName(index),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: isSelected
                            ? ColorUtils.getContrastColor(accentColor)
                            : textColor,
                        fontSize: 12,
                      ),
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
  Widget _buildStyleSection(Color textColor, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '文字颜色和背景（长按自定义）',
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.75),
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                '共用布局',
                style: TextStyle(color: textColor, fontSize: 12),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: ReadBookConfig.instance.shareLayout,
                  activeColor: accentColor,
                  onChanged: (value) {
                    setState(() {
                      ReadBookConfig.instance.shareLayout = value ?? false;
                    });
                    _notifyConfigChanged([1, 2, 5]);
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
                  return _buildAddStyleItem(textColor, accentColor);
                }
                return _buildStyleItem(index, textColor, accentColor);
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 构建样式项（对应原项目 item_read_style.xml 的 CircleImageView）
  Widget _buildStyleItem(int index, Color textColor, Color accentColor) {
    final config = ReadBookConfig.configList[index];
    final isSelected = index == _styleSelect;
    final fgColor = _parseConfigTextColor(config);

    return GestureDetector(
      onTap: () => _changeStyleSelect(index),
      onLongPress: () => _showBgTextConfig(index),
      child: Container(
        width: 60,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 圆形预览（对应原项目 CircleImageView iv_style）
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                // 背景支持纯色和图片（对应原项目 ivStyle.setImageDrawable(item.curBgDrawable(100, 150))）
                color: config.curBgType() == 0 ? _parseConfigBgColor(config) : null,
                image: config.curBgType() != 0
                    ? DecorationImage(
                        image: _getConfigBgImage(config),
                        fit: BoxFit.cover,
                      )
                    : null,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? accentColor : fgColor.withValues(alpha: 0.3),
                  width: isSelected ? 2 : 1,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                // 对应原项目 ivStyle.setText(item.name.ifBlank { "文字" })
                config.name.isNotEmpty ? config.name : '文字',
                style: TextStyle(
                  color: fgColor,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建添加样式按钮（对应原项目 styleAdapter.addFooterView，圆形样式）
  Widget _buildAddStyleItem(Color textColor, Color accentColor) {
    return GestureDetector(
      onTap: () {
        // 对应原项目：添加新配置后立即打开 BgTextConfigDialog 让用户编辑
        ReadBookConfig.configList.add(Config());
        final newIndex = ReadBookConfig.configList.length - 1;
        ReadBookConfig.saveConfigList();
        setState(() {});
        _showBgTextConfig(newIndex);
      },
      child: Container(
        width: 60,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 圆形添加按钮（对应原项目 CircleImageView 添加按钮）
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: textColor.withValues(alpha: 0.3)),
              ),
              alignment: Alignment.center,
              child: Icon(Icons.add, color: textColor, size: 24),
            ),
          ],
        ),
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
    _notifyConfigChanged([8, 9, 6]);
  }

  /// 显示字体选择（对应原项目 tvTextFont.setOnClickListener）
  void _showFontSelect() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      builder: (_) => FontSelectDialog(
        callback: _FontSelectCallback(this),
      ),
    );
  }

  /// 显示缩进选择（对应原项目 tvTextIndent.setOnClickListener）
  void _showIndentSelect() {
    final indentOptions = ['无缩进', '一字符缩进', '二字符缩进', '三字符缩进', '四字符缩进'];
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
              _notifyConfigChanged([8, 5]);
            },
            child: Row(
              children: [
                Icon(
                  entry.key == selectedIndex
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: entry.key == selectedIndex
                      ? Theme.of(context).colorScheme.primary
                      : Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                ),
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
    // 对应原项目 ChineseUtils.unLoad(*TransType.entries.toTypedArray())
    ChineseUtils.unLoad(TransType.values);
    setState(() {});
    _notifyConfigChanged([5]);
  }

  /// 显示边距配置（对应原项目 tvPadding.setOnClickListener）
  /// 原项目先关闭 ReadStyleDialog 再打开 PaddingConfigDialog
  void _showPaddingConfig() {
    // 对应原项目 dismissAllowingStateLoss() 后 callBack?.showPaddingConfig()
    final navigator = Navigator.of(context);
    navigator.pop();
    // 使用 WidgetsBinding 在下一帧打开新对话框，避免 context 失效
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          constraints: const BoxConstraints(maxWidth: double.infinity),
          builder: (_) => const PaddingConfigDialog(),
        );
      }
    });
  }

  /// 显示提示信息配置（对应原项目 tvTip.setOnClickListener）
  void _showTipConfig() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: double.infinity),
      builder: (_) => const TipConfigDialog(),
    );
  }

  /// 设置翻页动画（对应原项目 rgPageAnim.setOnCheckedChangeListener）
  void _setPageAnim(int anim) {
    // 对应原项目 ReadBook.book?.setPageAnim(-1) 重置当前翻页动画
    ReadBookConfig.durConfig.setCurPageAnim(-1);
    setState(() => _pageAnim = anim);
    ReadBookConfig.durConfig.setCurPageAnim(anim);
    _notifyConfigChanged([1, 2, 5, 12]); // 12=upPageAnim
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
      _notifyConfigChanged([1, 2, 5]);
      if (AppConfig.instance.readBarStyleFollowPage) {
        postEvent(EventBus.updateReadActionBar, true);
      }
    }
  }

  /// 显示背景文字配置（对应原项目 showBgTextConfig）
  /// 原项目先关闭 ReadStyleDialog 再打开 BgTextConfigDialog
  void _showBgTextConfig(int index) {
    _changeStyleSelect(index);
    // 对应原项目 dismissAllowingStateLoss() 后 callBack?.showBgTextConfig()
    Navigator.pop(context);
    if (mounted) {
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        constraints: const BoxConstraints(maxWidth: double.infinity),
        builder: (_) => BgTextConfigDialog(configIndex: index),
      );
    }
  }

  /// 通知配置变更（对应原项目 postEvent(EventBus.UP_CONFIG, ...)）
  /// [upCodes] 更新类型列表，对应原项目的 arrayListOf：
  /// 0=upSystemUiVisibility, 1=upBg, 2=upStyle, 5=upContent, 6=upTextSize,
  /// 8=upTextLetterSpacing/lineSpacingExtra/paragraphSpacing, 9=upTextBold
  void _notifyConfigChanged([List<int>? upCodes]) {
    ReadBookConfig.saveConfigList();
    postEvent(EventBus.upConfig, upCodes ?? [1, 2, 5]);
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

  /// 获取配置背景图片（对应原项目 item.curBgDrawable(100, 150)）
  /// bgType=1 为 Assets 图片，bgType=2 为本地文件图片，bgType=3 为网络图片
  /// 预览图仅 48x48 显示，使用 ResizeImage 限制解码尺寸避免全图解码浪费内存
  ImageProvider _getConfigBgImage(Config config) {
    final bgType = config.curBgType();
    final bgStr = config.curBgStr();
    if (bgType == 1 && bgStr.isNotEmpty) {
      // Assets 图片
      return ResizeImage(AssetImage(bgStr), width: 96);
    } else if (bgType == 2 && bgStr.isNotEmpty) {
      // 本地文件图片
      return ResizeImage(FileImage(File(bgStr)), width: 96);
    } else if (bgType == 3 && bgStr.isNotEmpty) {
      // 网络图片（Flutter 的 NetworkImage 自动处理下载和缓存）
      return ResizeImage(NetworkImage(bgStr), width: 96);
    }
    // 回退到默认颜色
    return const AssetImage('');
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
      _dialog._notifyConfigChanged([2, 5]);
    }
  }
}
