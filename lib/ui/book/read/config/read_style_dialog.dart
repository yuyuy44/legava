import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/constants/page_anim.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/theme_config.dart' as theme_config_helper;
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/ui/book/read/config/bg_text_config_dialog.dart';
import 'package:legava/ui/book/read/config/draggable_sheet.dart';
import 'package:legava/ui/book/read/config/padding_config_dialog.dart';
import 'package:legava/ui/book/read/config/tip_config_dialog.dart';
import 'package:legava/ui/book/read/config/read_style_preview.dart';
import 'package:legava/ui/font/font_select_dialog.dart';
import 'package:legava/utils/chinese_utils.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:legava/ui/widget/mouse_drag_scroll.dart';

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
    final accentColor = _getAccentColor();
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
            // 对应原项目 ReadStyleDialog.onStart: setBackgroundDrawableResource(R.color.background)
            // decorView.setPadding(0, 0, 0, 0) 原项目为平面矩形，无圆角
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

                      // 字号滑块（对应原项目 dsb_text_size，marginTop=8dp）
                      _buildDetailSeekBar(
                        title: 'text_size'.getString(context),
                        value: (_textSize - 5).toDouble(),
                        // 上限 95（+5 偏移 → 字号最大 100），对应上游 65d3ad16a
                        max: 95,
                        valueFormat: (_textSize - 5).toString(),
                        textColor: textColor,
                        accentColor: accentColor,
                        marginTop: 8,
                        onChanged: (value) {
                          setState(() => _textSize = value.toInt() + 5);
                          ReadBookConfig.durConfig.textSize = _textSize;
                          _notifyConfigChanged([8, 5]);
                        },
                      ),

                      // 字间距滑块（对应原项目 dsb_text_letter_spacing，无垂直外边距）
                      _buildDetailSeekBar(
                        title: 'text_letter_spacing'.getString(context),
                        value: (_letterSpacing * 100 + 50),
                        max: 100,
                        valueFormat: _letterSpacing.toStringAsFixed(2),
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          setState(() => _letterSpacing = (value - 50) / 100);
                          ReadBookConfig.durConfig.letterSpacing =
                              _letterSpacing;
                          _notifyConfigChanged([8, 5]);
                        },
                      ),

                      // 行距滑块（对应原项目 dsb_line_size + lineSpacingToProgress）
                      // 上游配置范围 -10..40（即 -2.0~+3.0），进度 0..50 偏移 10
                      _buildDetailSeekBar(
                        title: 'line_size'.getString(context),
                        value: (_lineSpacingExtra + 10).clamp(0, 50).toDouble(),
                        max: 50,
                        valueFormat: ((_lineSpacingExtra - 10) / 10)
                            .toStringAsFixed(1),
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          setState(() {
                            _lineSpacingExtra = (value.toInt() - 10).clamp(
                              -10,
                              40,
                            );
                          });
                          ReadBookConfig.durConfig.lineSpacingExtra =
                              _lineSpacingExtra;
                          _notifyConfigChanged([8, 5]);
                        },
                      ),

                      // 段间距滑块（对应原项目 dsb_paragraph_spacing，无垂直外边距）
                      _buildDetailSeekBar(
                        title: 'paragraph_size'.getString(context),
                        value: _paragraphSpacing.toDouble(),
                        max: 20,
                        valueFormat: (_paragraphSpacing / 10).toStringAsFixed(
                          1,
                        ),
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          setState(() => _paragraphSpacing = value.toInt());
                          ReadBookConfig.durConfig.paragraphSpacing =
                              _paragraphSpacing;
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

  /// 获取对话框背景色（对应原项目 requireContext().bottomBackground）
  ///
  /// 直接使用主题 bottomBackground，无沉浸式逻辑（原项目 ReadStyleDialog.kt Line 71）
  Color _getDialogBgColor() =>
      Color(AppConfig.instance.curBottomBackgroundColor);

  /// 获取对话框文字色（对应原项目 getPrimaryTextColor(isLight)）
  ///
  /// 原项目：浅色背景返回 md_light_primary_text (#DE000000, 87%黑)，
  /// 深色背景返回 md_dark_primary_text (#FFFFFFFF, 纯白)
  Color _getDialogTextColor() {
    final bg = _getDialogBgColor();
    return ColorUtils.getPrimaryTextColor(!ColorUtils.isDarkColor(bg));
  }

  /// 获取主题强调色（与 read_menu / more_config_dialog 一致）
  /// 对应原项目 accentColor（ThemeStore.accentColor）
  Color _getAccentColor() =>
      Color(theme_config_helper.ThemeConfig.getAccentColor());

  /// 构建顶部按钮行（对应原项目第一行按钮）
  ///
  /// 对齐原项目布局：wrap_content 按钮 + Space(weight=1) 均匀间距
  /// 每个按钮文字居中对齐（对应原项目 android:gravity="center"）
  Widget _buildTopButtonRow(Color textColor, Color accentColor) {
    return Padding(
      // 对应原项目：marginTop=16dp，无 marginBottom
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          // 字体粗细（对应原项目 TextFontWeightConverter）
          // 显示 "中/粗/细"，当前选中字符用 accentColor 高亮（对应原项目 upUi ForegroundColorSpan）
          _buildTopButton(
            label: 'font_weight_text'.getString(context),
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showTextBoldSelect,
            labelSpan: _buildTextBoldSpan(textColor, accentColor),
          ),
          const Spacer(),
          // 字体选择（对应原项目 tv_text_font）
          _buildTopButton(
            label: 'text_font'.getString(context),
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showFontSelect,
          ),
          const Spacer(),
          // 缩进（对应原项目 tv_text_indent）
          _buildTopButton(
            label: 'text_indent'.getString(context),
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showIndentSelect,
          ),
          const Spacer(),
          // 简繁转换（对应原项目 ChineseConverter）
          // 显示 "简/繁"，当前选中字符用 accentColor 高亮（对应原项目 upUi ForegroundColorSpan）
          _buildTopButton(
            label: 'simple_traditional'.getString(context),
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showChineseConverterSelect,
            labelSpan: _buildChineseConverterSpan(textColor, accentColor),
          ),
          const Spacer(),
          // 边距（对应原项目 tv_padding）
          _buildTopButton(
            label: 'padding'.getString(context),
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showPaddingConfig,
          ),
          const Spacer(),
          // 信息（对应原项目 tv_tip，标签为"信息"）
          _buildTopButton(
            label: 'information'.getString(context),
            textColor: textColor,
            accentColor: accentColor,
            onTap: _showTipConfig,
          ),
          const Spacer(),
          // 样式预览（紧凑图标，避免顶部按钮行溢出）
          IconButton(
            icon: Icon(Icons.visibility_outlined, color: textColor, size: 20),
            tooltip: 'read_style_preview'.getString(context),
            onPressed: () => showReadStylePreview(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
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
    TextSpan? labelSpan,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          // 对应原项目 StrokeTextView: 未选中边框色 = getPrimaryTextColor(isLight)（100%不透明）
          border: Border.all(color: isSelected ? accentColor : textColor),
          borderRadius: BorderRadius.circular(3),
        ),
        // 对齐原项目 android:gravity="center"，文字在按钮内居中
        alignment: Alignment.center,
        child: labelSpan != null
            ? Text.rich(
                labelSpan,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              )
            : Text(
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
  ///
  /// 对齐 view_detail_seek_bar.xml：
  /// - 标题 tv_seek_title: 60dp 宽，无 textSize（默认 14sp）
  /// - 减号 iv_seek_reduce: 24x24dp，无 padding
  /// - 滑块 seek_bar: weight=4, height=25dp
  /// - 加号 iv_seek_plus: 24x24dp，无 padding
  /// - 当前值 tv_seek_value: 60dp 宽，右对齐，无 textSize（默认 14sp）
  /// - root LinearLayout gravity=center（垂直居中）
  Widget _buildDetailSeekBar({
    required String title,
    required double value,
    required double max,
    required String valueFormat,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<double> onChanged,
    double marginTop = 0,
  }) {
    return Padding(
      // 对应原项目 dialog_read_book_style.xml 中 DetailSeekBar 的 marginHorizontal=16dp
      // 原项目 DetailSeekBar 自身无垂直 padding（纵向紧邻排列），marginTop 仅第一项为 8dp
      padding: EdgeInsets.fromLTRB(16, marginTop, 16, 0),
      child: Row(
        children: [
          // 标题（对应原项目 tv_seek_title，宽度60dp，默认 textSize=14sp）
          SizedBox(
            width: 60,
            child: Text(
              title,
              style: TextStyle(color: textColor, fontSize: 14),
            ),
          ),
          // 减号按钮（对应原项目 iv_seek_reduce，24x24dp，无 padding）
          GestureDetector(
            onTap: () {
              final newValue = (value - 1).clamp(0.0, max);
              onChanged(newValue);
            },
            child: Icon(Icons.remove, size: 24, color: textColor),
          ),
          // 滑块（对应原项目 seek_bar，权重4，高度25dp）
          Expanded(
            flex: 4,
            child: SizedBox(
              // 对齐原项目 SeekBar height=25dp：强制固定视觉高度
              height: 25,
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: accentColor,
                  thumbColor: accentColor,
                  inactiveTrackColor: textColor.withValues(alpha: 0.3),
                  trackHeight: 2,
                  // 对齐原项目 SeekBar height=25dp：缩小 thumb，减少行高
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 6,
                  ),
                  // 移除 overlay（原项目无 overlay 效果）
                  overlayShape: SliderComponentShape.noOverlay,
                ),
                child: Slider(
                  value: value.clamp(0, max),
                  max: max,
                  // 对应原项目 SeekBar 连续滑动，无 divisions
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
          // 加号按钮（对应原项目 iv_seek_plus，24x24dp，无 padding）
          GestureDetector(
            onTap: () {
              final newValue = (value + 1).clamp(0.0, max);
              onChanged(newValue);
            },
            child: Icon(Icons.add, size: 24, color: textColor),
          ),
          // 当前值（对应原项目 tv_seek_value，宽度60dp，右对齐，默认 textSize=14sp）
          SizedBox(
            width: 60,
            child: Text(
              valueFormat,
              textAlign: TextAlign.right,
              style: TextStyle(color: textColor, fontSize: 14),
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
  /// 原项目：标签 marginHorizontal=16dp，RadioGroup marginHorizontal=11dp，按钮 margin=4dp padding=5dp
  Widget _buildPageAnimSection(Color textColor, Color accentColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标签（对应原项目 tv_page_anim：marginHorizontal=16dp）
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text(
            'page_anim'.getString(context),
            style: TextStyle(
              color: textColor.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
        ),
        // 按钮组（对应原项目 rg_page_anim：marginHorizontal=11dp，按钮 margin=4dp）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11),
          child: Row(
            children: List.generate(6, (slot) {
              // 0..4 对应常规动画，第 6 个是墨水屏瞬翻（PageAnim.eInkPageAnim = 6）
              const animValues = [0, 1, 2, 3, 4, PageAnim.eInkPageAnim];
              final index = animValues[slot];
              final isSelected = index == _pageAnim;
              return Expanded(
                child: GestureDetector(
                  onTap: () => _setPageAnim(index),
                  child: Container(
                    margin: const EdgeInsets.all(4),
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
        ),
      ],
    );
  }

  /// 构建背景主题样式区域（对应原项目 tv_bg_ts + cb_share_layout + rv_style）
  ///
  /// 对齐 dialog_read_book_style.xml:
  /// - 外层 LinearLayout 无 padding（直接跟随上方分隔线的 8dp 底部间距）
  /// - tv_bg_ts marginStart=16dp, alpha=0.75, textSize=12sp
  /// - tv_share_layout 无 textSize（默认 14sp），textColor 100% 不透明
  /// - cb_share_layout 20x20dp, marginStart=6dp, marginEnd=16dp
  /// - rv_style marginTop=8dp, marginBottom=16dp, paddingHorizontal=12dp
  Widget _buildStyleSection(Color textColor, Color accentColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标签行（对应原项目 LinearLayout：tv_bg_ts + tv_share_layout + cb_share_layout）
        Padding(
          // tv_bg_ts.marginStart=16dp, cb_share_layout.marginEnd=16dp
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'text_bg_style'.getString(context),
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.75),
                  fontSize: 12,
                ),
              ),
              const Spacer(),
              Text(
                'share_layout'.getString(context),
                // 对应原项目 tv_share_layout：无 textSize（默认 14sp），textColor 100% 不透明
                style: TextStyle(color: textColor, fontSize: 14),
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
        ),
        // 样式横向列表（对应原项目 rv_style: marginTop=8dp, marginBottom=16dp, paddingHorizontal=12dp, height=wrap_content）
        // 原项目 item_read_style.xml: CircleImageView 48x48dp，wrap_content 高度即为 48dp
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: SizedBox(
            height: 48,
            child: MouseDragScroll(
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
          ),
        ),
      ],
    );
  }

  /// 构建样式项（对应原项目 item_read_style.xml 的 CircleImageView）
  ///
  /// 对齐 item_read_style.xml:
  /// - CircleImageView 48x48dp, marginHorizontal=6dp
  /// - civ_border_width=1dp（固定，不随选中状态变化）
  /// - civ_border_color=@color/primaryText（默认）
  ///
  /// 对齐 ReadStyleDialog.kt StyleAdapter.convert:
  /// - 选中: borderColor=accentColor, textBold=true
  /// - 未选中: borderColor=item.curTextColor()（fgColor，100%不透明）, textBold=false
  Widget _buildStyleItem(int index, Color textColor, Color accentColor) {
    final config = ReadBookConfig.configList[index];
    final isSelected = index == _styleSelect;
    final fgColor = _parseConfigTextColor(config);

    return GestureDetector(
      onTap: () => _changeStyleSelect(index),
      onLongPress: () => _showBgTextConfig(index),
      child: Container(
        // 对应原项目 CircleImageView: 48x48dp + marginHorizontal=6dp
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          // 背景支持纯色和图片（对应原项目 ivStyle.setImageDrawable(item.curBgDrawable(100, 150))）
          //
          // 底色**始终**给上：图片类背景（bgType 1/2/3）一旦加载失败
          // （文件被删/路径变化/网络不可达），若 color 为 null 圆圈就会整个
          // 空白 —— 真机反馈的「样式圆圈空白/看不见」就是这么来的。
          color: _parseConfigBgColor(config),
          image: _buildConfigBgImage(config),
          shape: BoxShape.circle,
          // 对应原项目 civ_border_width=1dp（固定，不随选中状态变化）
          // 对应原项目 StyleAdapter.convert: 选中=accentColor, 未选中=item.curTextColor()
          border: Border.all(color: isSelected ? accentColor : fgColor),
        ),
        alignment: Alignment.center,
        child: SizedBox(
          // 让 Text 占满容器宽度，使 textAlign:center 生效居中文本
          // 对应原项目 CircleImageView 文字绘制居中（Canvas.drawText + Paint.textAlign=CENTER）
          width: double.infinity,
          child: Text(
            // 对应原项目 ivStyle.setText(item.name.ifBlank { "文字" })
            config.name.isNotEmpty ? config.name : 'text'.getString(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: fgColor,
              fontSize: 12,
              // 对应原项目 StyleAdapter.convert: 选中=setTextBold(true), 未选中=setTextBold(false)
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  /// 构建添加样式按钮（对应原项目 styleAdapter.addFooterView，圆形样式）
  ///
  /// 对齐 ReadStyleDialog.kt addFooterView (Line 88-100):
  /// - CircleImageView 48x48dp, marginHorizontal=6dp
  /// - setPadding(6,6,6,6): icon 内边距 6dp
  /// - setColorFilter(textColor): 图标色 = textColor
  /// - borderColor = textColor（100%不透明，非 30% alpha）
  /// - setImageResource(ic_add)
  Widget _buildAddStyleItem(Color textColor, Color accentColor) {
    return GestureDetector(
      onTap: () {
        // 对应原项目：添加新配置后立即打开 BgTextConfigDialog 让用户编辑
        ReadBookConfig.configList.add(Config());
        final newIndex = ReadBookConfig.configList.length - 1;
        unawaited(ReadBookConfig.saveConfigList());
        setState(() {});
        _showBgTextConfig(newIndex);
      },
      child: Container(
        // 对应原项目 CircleImageView: 48x48dp + marginHorizontal=6dp
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          // 对应原项目 ivStyle.borderColor = textColor（100%不透明）
          border: Border.all(color: textColor),
        ),
        // 对应原项目 setPadding(6,6,6,6): 图标内边距 6dp
        padding: const EdgeInsets.all(6),
        alignment: Alignment.center,
        child: Icon(Icons.add, color: textColor, size: 24),
      ),
    );
  }

  // ==================== 操作方法 ====================

  /// 构建字重按钮文本（对应原项目 TextFontWeightConverter.upUi）
  ///
  /// 显示 "中/粗/细"，当前选中字符用 accentColor + bold 高亮，其余用 textColor。
  /// 原项目通过 ForegroundColorSpan 高亮：type=0 高亮"中"(0-1)，type=1 高亮"粗"(2-3)，type=2 高亮"细"(4-5)
  TextSpan _buildTextBoldSpan(Color textColor, Color accentColor) {
    final text = 'font_weight_text'.getString(context);
    return TextSpan(
      children: List.generate(text.length, (i) {
        final isActive = i == _textBold * 2;
        return TextSpan(
          text: text[i],
          style: TextStyle(
            color: isActive ? accentColor : textColor,
            fontSize: 14,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        );
      }),
    );
  }

  /// 显示字重选择对话框（对应原项目 TextFontWeightConverter.selectType）
  ///
  /// 点击按钮后弹出选择对话框，标题 "文章字重切换"，选项 ["正常", "粗体", "细体"]
  void _showTextBoldSelect() {
    final options = [
      'weight_normal'.getString(context),
      'weight_bold'.getString(context),
      'weight_thin'.getString(context),
    ];
    final accentColor = _getAccentColor();
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text('text_font_weight_converter'.getString(context)),
          children: options.asMap().entries.map((entry) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.pop(ctx);
                setState(() {
                  _textBold = entry.key;
                  ReadBookConfig.instance.textBold = _textBold;
                });
                _notifyConfigChanged([8, 9, 6]);
              },
              child: Row(
                children: [
                  Icon(
                    entry.key == _textBold
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: entry.key == _textBold
                        ? accentColor
                        : Theme.of(context).textTheme.bodySmall?.color
                              ?.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 8),
                  Text(entry.value),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// 显示字体选择（对应原项目 tvTextFont.setOnClickListener）
  void _showFontSelect() {
    unawaited(
      // 字体选择本身是 Dialog（90% 宽高的居中面板），不能用底部弹窗打开：
      // showModalBottomSheet + isScrollControlled + 无高度约束会让 sheet 铺满
      // 全屏，Dialog 外面那圈全被 sheet 占住，点外部关不掉。
      showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (_) => FontSelectDialog(callback: _FontSelectCallback(this)),
      ),
    );
  }

  /// 显示缩进选择（对应原项目 tvTextIndent.setOnClickListener）
  void _showIndentSelect() {
    final indentOptions = [
      'indent_0'.getString(context),
      'indent_1'.getString(context),
      'indent_2'.getString(context),
      'indent_3'.getString(context),
      'indent_4'.getString(context),
    ];
    final currentIndent = ReadBookConfig.durConfig.paragraphIndent;
    int selectedIndex = 0;
    if (currentIndent.contains('\u3000')) {
      selectedIndex = currentIndent.runes.where((r) => r == 0x3000).length;
    }
    final accentColor = _getAccentColor();

    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text('text_indent'.getString(context)),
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
                        ? accentColor
                        : Theme.of(context).textTheme.bodySmall?.color
                              ?.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 8),
                  Text(entry.value),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  /// 构建简繁转换按钮文本（对应原项目 ChineseConverter.upUi）
  ///
  /// 显示 "简/繁"，当前选中字符用 accentColor + bold 高亮，其余用全透明度 textColor。
  /// 原项目通过 ForegroundColorSpan 高亮：type=1 高亮"简"(0-1)，type=2 高亮"繁"(2-3)，type=0 无高亮
  TextSpan _buildChineseConverterSpan(Color textColor, Color accentColor) {
    final text = 'simple_traditional'.getString(context);
    final type = AppConfig.instance.chineseConverterType;
    return TextSpan(
      children: List.generate(text.length, (i) {
        // type=1 高亮索引0("简")，type=2 高亮索引2("繁")
        final isActive = (type == 1 && i == 0) || (type == 2 && i == 2);
        return TextSpan(
          text: text[i],
          style: TextStyle(
            color: isActive ? accentColor : textColor,
            fontSize: 14,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        );
      }),
    );
  }

  /// 显示简繁转换选择对话框（对应原项目 ChineseConverter.selectType）
  ///
  /// 点击按钮后弹出选择对话框，标题 "中文简繁体转换"，选项 ["关闭", "繁体转简体", "简体转繁体"]
  void _showChineseConverterSelect() {
    // 对应原项目 arrays.xml chinese_mode: ["关闭", "繁体转简体", "简体转繁体"]
    final options = [
      'convert_off'.getString(context),
      'convert_t2s'.getString(context),
      'convert_s2t'.getString(context),
    ];
    final currentType = AppConfig.instance.chineseConverterType;
    final accentColor = _getAccentColor();
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text('chinese_converter'.getString(context)),
          children: options.asMap().entries.map((entry) {
            return SimpleDialogOption(
              onPressed: () {
                Navigator.pop(ctx);
                AppConfig.instance.chineseConverterType = entry.key;
                // 对应原项目 ChineseUtils.unLoad(*TransType.entries.toTypedArray())
                ChineseUtils.unLoad(TransType.values);
                setState(() {});
                _notifyConfigChanged([5]);
              },
              child: Row(
                children: [
                  Icon(
                    entry.key == currentType
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: entry.key == currentType
                        ? accentColor
                        : Theme.of(context).textTheme.bodySmall?.color
                              ?.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 8),
                  Text(entry.value),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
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
        unawaited(
          // 边距面板是「居中对话框」（上游 BaseDialogFragment + Gravity.CENTER），
          // 之前用 showModalBottomSheet(isScrollControlled + 无高度约束)，
          // 面板高度没有上限、也没有下拉把手，在手机上会占满整页且没有关闭入口。
          // 改用 showDialog 后：居中显示、高度受限、点外部即可关闭，
          // 面板内还有显式关闭按钮。
          showDialog<void>(
            context: context,
            barrierDismissible: true,
            builder: (_) => const PaddingConfigDialog(),
          ),
        );
      }
    });
  }

  /// 显示提示信息配置（对应原项目 tvTip.setOnClickListener）
  void _showTipConfig() {
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        constraints: const BoxConstraints(),
        builder: (_) => const TipConfigDialog(),
      ),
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
      unawaited(
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          backgroundColor: Colors.transparent,
          constraints: const BoxConstraints(),
          builder: (_) => BgTextConfigDialog(configIndex: index),
        ),
      );
    }
  }

  /// 通知配置变更（对应原项目 postEvent(EventBus.UP_CONFIG, ...)）
  /// [upCodes] 更新类型列表，对应原项目的 arrayListOf：
  /// 0=upSystemUiVisibility, 1=upBg, 2=upStyle, 5=upContent, 6=upTextSize,
  /// 8=upTextLetterSpacing/lineSpacingExtra/paragraphSpacing, 9=upTextBold
  void _notifyConfigChanged([List<int>? upCodes]) {
    unawaited(ReadBookConfig.saveConfigList());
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
  ///
  /// 返回 null 表示「这张图解析不出来」，调用方只用纯色底。
  /// 之前解析失败时返回 `AssetImage('')` —— 那是**非法资源**，
  /// 既画不出图也会让圆圈彻底变空（真机反馈的「圆圈空白」）。
  ImageProvider? _getConfigBgImage(Config config) {
    final bgType = config.curBgType();
    final bgStr = config.curBgStr();
    if (bgStr.isEmpty) return null;

    if (bgType == 1) {
      // Assets 图片（对应上游 "bg/" + curBgStr()）
      return ResizeImage(AssetImage(bgStr), width: 96);
    }
    if (bgType == 2) {
      // 本地文件图片：bgStr 可能只是文件名，必须落到 BG 目录下
      // （对应上游 FileUtils.getPath(appCtx.externalFiles, "bg", curBgStr())）
      final path = ReadBookConfig.resolveBgFilePath(bgStr);
      if (!File(path).existsSync()) return null;
      return ResizeImage(FileImage(File(path)), width: 96);
    }
    if (bgType == 3) {
      // 网络图片（Flutter 的 NetworkImage 自动处理下载和缓存）
      return ResizeImage(NetworkImage(bgStr), width: 96);
    }
    // bgType == 0：纯色，不需要图片
    return null;
  }

  /// 组装 [DecorationImage]（图片不可用时返回 null，只显示纯色底）
  DecorationImage? _buildConfigBgImage(Config config) {
    final provider = _getConfigBgImage(config);
    if (provider == null) return null;
    return DecorationImage(image: provider, fit: BoxFit.cover);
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
