import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/color_utils.dart';
import 'read_style_preview.dart';

/// 边距配置对话框 - 对应原 Android 项目的 PaddingConfigDialog.kt
///
/// 对齐原项目 dialog_read_padding.xml 布局：
/// 1. 页眉边距：显示分隔线开关 + 上/下/左/右边距滑块
/// 2. 正文边距：上/下/左/右边距滑块
/// 3. 页脚边距：显示分隔线开关 + 上/下/左/右边距滑块
///
/// 关闭对话框时自动保存配置（对应原项目 onDismiss 中 ReadBookConfig.save()）
class PaddingConfigDialog extends StatefulWidget {
  const PaddingConfigDialog({super.key});

  @override
  State<PaddingConfigDialog> createState() => _PaddingConfigDialogState();
}

class _PaddingConfigDialogState extends State<PaddingConfigDialog> {
  // 页眉边距（对应原项目 cbShowTopLine / dsbHeaderPadding*）
  late bool _showHeaderLine;
  late int _headerPaddingTop;
  late int _headerPaddingBottom;
  late int _headerPaddingLeft;
  late int _headerPaddingRight;

  // 正文边距（对应原项目 dsbPadding*）
  late int _paddingTop;
  late int _paddingBottom;
  late int _paddingLeft;
  late int _paddingRight;

  /// 上下边距联动（对应原项目 swLockTb / Config.paddingTopBottomLinked）
  late bool _paddingTopBottomLinked;

  // 页脚边距（对应原项目 cbShowBottomLine / dsbFooterPadding*）
  late bool _showFooterLine;
  late int _footerPaddingTop;
  late int _footerPaddingBottom;
  late int _footerPaddingLeft;
  late int _footerPaddingRight;

  @override
  void initState() {
    super.initState();
    final config = ReadBookConfig.durConfig;
    // 页眉
    _showHeaderLine = config.showHeaderLine;
    _headerPaddingTop = config.headerPaddingTop;
    _headerPaddingBottom = config.headerPaddingBottom;
    _headerPaddingLeft = config.headerPaddingLeft;
    _headerPaddingRight = config.headerPaddingRight;
    // 正文
    _paddingTop = config.paddingTop;
    _paddingBottom = config.paddingBottom;
    _paddingLeft = config.paddingLeft;
    _paddingRight = config.paddingRight;
    _paddingTopBottomLinked = config.paddingTopBottomLinked;
    // 页脚
    _showFooterLine = config.showFooterLine;
    _footerPaddingTop = config.footerPaddingTop;
    _footerPaddingBottom = config.footerPaddingBottom;
    _footerPaddingLeft = config.footerPaddingLeft;
    _footerPaddingRight = config.footerPaddingRight;
  }

  @override
  void dispose() {
    // 对应原项目 onDismiss 中 ReadBookConfig.save()
    unawaited(ReadBookConfig.saveConfigList());
    postEvent(EventBus.upConfig, [2, 5]);
    super.dispose();
  }

  /// 获取底部背景色（对应原项目 context.bottomBackground）
  Color _getBottomBackgroundColor() {
    return Color(AppConfig.instance.curBottomBackgroundColor);
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目: 文本使用 @color/primaryText
    // 对应 Flutter ColorUtils.getPrimaryTextColor(isLight)
    final bgColor = _getBottomBackgroundColor();
    final isLight = !ColorUtils.isDarkColor(bgColor);
    final textColor = ColorUtils.getPrimaryTextColor(isLight);

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        // 边距调整面板移至屏幕中间（对应上游 2026/08/20：Gravity.CENTER）
        alignment: Alignment.center,
        child: ConstrainedBox(
          // 所有平台统一限高：不要再出现「占满整页」。
          // 内容超过这个高度时由内部 SingleChildScrollView 滚动。
          constraints: BoxConstraints(
            // 上游 setLayout(0.9f, WRAP_CONTENT)：宽度限定为屏幕 90%，
            // 高度仍保留本端的 85% 上限（避免占满整页）。
            maxWidth: MediaQuery.of(context).size.width * 0.9,
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Material(
            color: bgColor,
            // 对应原项目 BaseDialogFragment: 平面矩形，无圆角
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 标题栏固定，不随内容滚动
                  _buildTitleBar(textColor),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 页眉边距
                          _buildHeaderPaddingSection(textColor),
                          _buildDivider(),
                          // 正文边距
                          _buildBodyPaddingSection(textColor),
                          _buildDivider(),
                          // 页脚边距
                          _buildFooterPaddingSection(textColor),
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

  /// 标题栏：标题 + 关闭按钮
  ///
  /// 上游这个对话框没有标题栏（点外部关闭），真机上找不到关闭入口，
  /// 这里补一个显式按钮；外部点击关闭的行为保留。
  Widget _buildTitleBar(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'read_padding'.getString(context),
              style: TextStyle(
                color: textColor,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.visibility_outlined),
            color: textColor,
            tooltip: 'read_style_preview'.getString(context),
            onPressed: () => showReadStylePreview(context),
          ),
          // 关闭按钮用强调色 + 圆形底色，便于快速定位
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Color(ThemeConfig.getAccentColor()).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close,
                size: 18,
                color: Color(ThemeConfig.getAccentColor()),
              ),
            ),
            tooltip: 'close'.getString(context),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  /// 构建页眉边距区域（对应原项目 ll_header_padding）
  Widget _buildHeaderPaddingSection(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行 + 显示分隔线开关（对应原项目 tv_header_padding + cb_show_top_line）
          Row(
            children: [
              Expanded(
                child: Text(
                  'header'.getString(context),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // 文案在多语言下长短不一，允许省略号，避免窄屏溢出
              Flexible(
                child: Text(
                  'padding_show_line'.getString(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: textColor, fontSize: 14),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: _showHeaderLine,
                  onChanged: (value) {
                    setState(() => _showHeaderLine = value ?? false);
                    ReadBookConfig.durConfig.showHeaderLine = _showHeaderLine;
                    postEvent(EventBus.upConfig, [2]);
                  },
                ),
              ),
            ],
          ),
          // 上边距（对应原项目 dsb_header_padding_top, max=100）
          _buildSeekBar(
            title: 'padding_top'.getString(context),
            value: _headerPaddingTop.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _headerPaddingTop = value.toInt());
              ReadBookConfig.durConfig.headerPaddingTop = _headerPaddingTop;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
          // 下边距（对应原项目 dsb_header_padding_bottom, max=100）
          _buildSeekBar(
            title: 'padding_bottom'.getString(context),
            value: _headerPaddingBottom.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _headerPaddingBottom = value.toInt());
              ReadBookConfig.durConfig.headerPaddingBottom =
                  _headerPaddingBottom;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
          // 左边距（对应原项目 dsb_header_padding_left, max=100）
          _buildSeekBar(
            title: 'padding_left'.getString(context),
            value: _headerPaddingLeft.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _headerPaddingLeft = value.toInt());
              ReadBookConfig.durConfig.headerPaddingLeft = _headerPaddingLeft;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
          // 右边距（对应原项目 dsb_header_padding_right, max=100）
          _buildSeekBar(
            title: 'padding_right'.getString(context),
            value: _headerPaddingRight.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _headerPaddingRight = value.toInt());
              ReadBookConfig.durConfig.headerPaddingRight = _headerPaddingRight;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
        ],
      ),
    );
  }

  /// 应用正文上/下边距；联动开启时同步另一侧（对应上游 applyEdit 的
  /// linkTopBottom 分支：改 TOP 同步 BOTTOM，改 BOTTOM 同步 TOP）。
  void _applyBodyPadding(int value, {required bool isTop}) {
    setState(() {
      if (isTop) {
        _paddingTop = value;
        if (_paddingTopBottomLinked) _paddingBottom = value;
      } else {
        _paddingBottom = value;
        if (_paddingTopBottomLinked) _paddingTop = value;
      }
    });
    final config = ReadBookConfig.durConfig;
    config.paddingTop = _paddingTop;
    config.paddingBottom = _paddingBottom;
    postEvent(EventBus.upConfig, [10, 5]);
  }

  /// 构建正文边距区域（对应原项目 tv_body_padding + dsbPadding*）
  Widget _buildBodyPaddingSection(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题（对应原项目 tv_body_padding）
          // 长按切换大号调节控件：上游是长按分区按钮（readPaddingLargeControls），
          // 本端没有分区按钮，改用长按标题这个等价入口。
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: GestureDetector(
              onLongPress: _toggleLargeControls,
              child: Text(
                'main_body'.getString(context),
                style: TextStyle(
                  color: textColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
          // 上下边距联动开关（对应原项目 swLockTb，仅正文区可见）
          SwitchListTile(
            title: Text(
              'lock_top_bottom_padding'.getString(context),
              style: TextStyle(color: textColor, fontSize: 14),
            ),
            value: _paddingTopBottomLinked,
            dense: true,
            contentPadding: EdgeInsets.zero,
            onChanged: (value) {
              setState(() => _paddingTopBottomLinked = value);
              ReadBookConfig.durConfig.paddingTopBottomLinked = value;
              unawaited(ReadBookConfig.saveConfigList());
              // 上游开启时立刻把当前上边距同步到下边距
              if (value && _paddingTop != _paddingBottom) {
                setState(() => _paddingBottom = _paddingTop);
                ReadBookConfig.durConfig.paddingBottom = _paddingTop;
              }
              postEvent(EventBus.upConfig, [10, 5]);
            },
          ),
          // 上边距（对应原项目 dsb_padding_top, max=200）
          _buildSeekBar(
            title: 'padding_top'.getString(context),
            value: _paddingTop.toDouble(),
            max: 200,
            textColor: textColor,
            onChanged: (value) => _applyBodyPadding(value.toInt(), isTop: true),
          ),
          // 下边距（对应原项目 dsb_padding_bottom, max=100）
          _buildSeekBar(
            title: 'padding_bottom'.getString(context),
            value: _paddingBottom.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) =>
                _applyBodyPadding(value.toInt(), isTop: false),
          ),
          // 左边距（对应原项目 dsb_padding_left, max=100）
          _buildSeekBar(
            title: 'padding_left'.getString(context),
            value: _paddingLeft.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _paddingLeft = value.toInt());
              ReadBookConfig.durConfig.paddingLeft = _paddingLeft;
              postEvent(EventBus.upConfig, [10, 5]);
            },
          ),
          // 右边距（对应原项目 dsb_padding_right, max=100）
          _buildSeekBar(
            title: 'padding_right'.getString(context),
            value: _paddingRight.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _paddingRight = value.toInt());
              ReadBookConfig.durConfig.paddingRight = _paddingRight;
              postEvent(EventBus.upConfig, [10, 5]);
            },
          ),
        ],
      ),
    );
  }

  /// 构建页脚边距区域（对应原项目 footer 区域）
  Widget _buildFooterPaddingSection(Color textColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行 + 显示分隔线开关（对应原项目 footer 标题 + cb_show_bottom_line）
          Row(
            children: [
              Expanded(
                child: Text(
                  'footer'.getString(context),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              // 文案在多语言下长短不一，允许省略号，避免窄屏溢出
              Flexible(
                child: Text(
                  'padding_show_line'.getString(context),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: textColor, fontSize: 14),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: _showFooterLine,
                  onChanged: (value) {
                    setState(() => _showFooterLine = value ?? false);
                    ReadBookConfig.durConfig.showFooterLine = _showFooterLine;
                    postEvent(EventBus.upConfig, [2]);
                  },
                ),
              ),
            ],
          ),
          // 上边距（对应原项目 dsb_footer_padding_top, max=100）
          _buildSeekBar(
            title: 'padding_top'.getString(context),
            value: _footerPaddingTop.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _footerPaddingTop = value.toInt());
              ReadBookConfig.durConfig.footerPaddingTop = _footerPaddingTop;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
          // 下边距（对应原项目 dsb_footer_padding_bottom, max=100）
          _buildSeekBar(
            title: 'padding_bottom'.getString(context),
            value: _footerPaddingBottom.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _footerPaddingBottom = value.toInt());
              ReadBookConfig.durConfig.footerPaddingBottom =
                  _footerPaddingBottom;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
          // 左边距（对应原项目 dsb_footer_padding_left, max=100）
          _buildSeekBar(
            title: 'padding_left'.getString(context),
            value: _footerPaddingLeft.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _footerPaddingLeft = value.toInt());
              ReadBookConfig.durConfig.footerPaddingLeft = _footerPaddingLeft;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
          // 右边距（对应原项目 dsb_footer_padding_right, max=100）
          _buildSeekBar(
            title: 'padding_right'.getString(context),
            value: _footerPaddingRight.toDouble(),
            max: 100,
            textColor: textColor,
            onChanged: (value) {
              setState(() => _footerPaddingRight = value.toInt());
              ReadBookConfig.durConfig.footerPaddingRight = _footerPaddingRight;
              postEvent(EventBus.upConfig, [2]);
            },
          ),
        ],
      ),
    );
  }

  /// 切换大号调节控件（对应上游长按分区按钮切换 readPaddingLargeControls）
  ///
  /// 尺寸立即变化（−/+ 从 28 放大到 48，对齐上游），不需要额外提示文案。
  void _toggleLargeControls() {
    setState(() {
      AppConfig.instance.readPaddingLargeControls =
          !AppConfig.instance.readPaddingLargeControls;
    });
  }

  /// 构建滑块（对应原项目 DetailSeekBar）
  ///
  /// 上游用 `readPaddingLargeControls` 切换调节按钮尺寸（长按分区按钮）；
  /// 本端没有分区按钮，改为长按分区标题切换，−/+ 在 28 / 48 之间放大。
  Widget _buildSeekBar({
    required String title,
    required double value,
    required double max,
    required Color textColor,
    required ValueChanged<double> onChanged,
  }) {
    final large = AppConfig.instance.readPaddingLargeControls;
    // 上游 PaddingConfigDialog.updateControlSizes：按钮 28→48dp。
    // 图标按 Flutter IconButton 的绘制方式取略小于按钮的值（Android 的
    // iconSize 是 ImageView 边界，图标本身还带内置 padding）。
    final buttonSize = large ? 48.0 : 28.0;
    final iconSize = large ? 26.0 : 16.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      // 防误触：拖动只更新本地显示，松手/± 才提交配置（对齐上游 DetailSeekBar）
      child: StatefulBuilder(
        builder: (context, setRowState) {
          var current = value.clamp(0, max.toInt()).toDouble();
          void commit(double v) {
            final next = v.clamp(0, max.toInt()).toDouble();
            setRowState(() => current = next);
            if (next != value) onChanged(next);
          }

          Widget adjustButton(IconData icon, int delta) {
            return IconButton(
              onPressed: () => commit(current + delta.toDouble()),
              icon: Icon(icon, size: iconSize),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              // 用紧凑 constraints 压住 48dp 最小点击区，避免每行被撑高
              // 导致整个对话框超出屏幕高度上限（既有 UI 测试会失败）。
              constraints: BoxConstraints.tightFor(
                width: buttonSize,
                height: buttonSize,
              ),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: TextStyle(color: textColor, fontSize: 13),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    current.toInt().toString(),
                    style: TextStyle(color: textColor, fontSize: 13),
                  ),
                ],
              ),
              Row(
                children: [
                  adjustButton(Icons.remove, -1),
                  Expanded(
                    child: Slider(
                      value: current,
                      max: max,
                      divisions: max.toInt(),
                      onChanged: (v) => setRowState(() => current = v),
                      onChangeEnd: commit,
                    ),
                  ),
                  adjustButton(Icons.add, 1),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// 构建分隔线
  Widget _buildDivider() {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Divider(height: 0.8, thickness: 0.8),
    );
  }
}
