import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legava_flutter/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava_flutter/utils/color_utils.dart'; // ColorUtils
import '../../read/config/draggable_sheet.dart'; // DraggableSheet
import 'manga_color_filter_config.dart';

/// 漫画颜色滤镜对话框 - 对应原项目 MangaColorFilterDialog.kt / dialog_manga_color_filter.xml
///
/// 实现功能：
/// - 亮度调节（0-255）
/// - R/G/B/A 通道调节（0-255）
/// - 实时预览更新
/// - 关闭时保存配置到 AppConfig（对应原项目 onDismiss Line 70-73）
class MangaColorFilterDialog extends StatefulWidget {
  final MangaColorFilterConfig initialConfig;
  final Function(MangaColorFilterConfig)? onConfigChanged;

  MangaColorFilterDialog({
    super.key,
    MangaColorFilterConfig? initialConfig,
    this.onConfigChanged,
  }) : initialConfig = initialConfig ?? MangaColorFilterConfig();

  @override
  State<MangaColorFilterDialog> createState() => _MangaColorFilterDialogState();
}

class _MangaColorFilterDialogState extends State<MangaColorFilterDialog> {
  late MangaColorFilterConfig config;

  @override
  void initState() {
    super.initState();
    config = MangaColorFilterConfig(
      r: widget.initialConfig.r,
      g: widget.initialConfig.g,
      b: widget.initialConfig.b,
      a: widget.initialConfig.a,
      l: widget.initialConfig.l,
    );
  }

  /// 关闭时保存配置到 AppConfig（对应原项目 onDismiss Line 70-73）
  @override
  void deactivate() {
    AppConfig.instance.mangaColorFilter = config.toJson();
    super.deactivate();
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
    final bgColor = _getBottomBackgroundColor();
    final isLight = !ColorUtils.isDarkColor(bgColor);
    final textColor = ColorUtils.getPrimaryTextColor(isLight);
    // 对齐原项目 AccentTextView 标题颜色（硬约束：accent 类组件必须使用 getAccentColor）
    final accentColor = Color(ThemeConfig.getAccentColor());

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
              // 对齐铁律：所有设置弹窗高度为屏幕一半
              initialHeight: MediaQuery.of(context).size.height / 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 标题栏（对应原项目 AccentTextView 文案 manga_color_filter, 18sp）
                  _buildTitleBar(textColor, accentColor),
                  // 内容区域（对应原项目 NestedScrollView + LinearLayout）
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // 亮度滑块（对应原项目 dsbBrightness Line 37-38, 47-50）
                          _buildSlider(
                            label: 'brightness'.getString(context),
                            value: config.l.toDouble(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() {
                                config.l = value.toInt();
                              });
                              widget.onConfigChanged?.call(config);
                            },
                          ),
                          // R 通道滑块（对应原项目 dsbR Line 38, 51-54）
                          _buildSlider(
                            label: 'R',
                            value: config.r.toDouble(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() {
                                config.r = value.toInt();
                              });
                              widget.onConfigChanged?.call(config);
                            },
                          ),
                          // G 通道滑块（对应原项目 dsbG Line 39, 55-58）
                          _buildSlider(
                            label: 'G',
                            value: config.g.toDouble(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() {
                                config.g = value.toInt();
                              });
                              widget.onConfigChanged?.call(config);
                            },
                          ),
                          // B 通道滑块（对应原项目 dsbB Line 40, 59-62）
                          _buildSlider(
                            label: 'B',
                            value: config.b.toDouble(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() {
                                config.b = value.toInt();
                              });
                              widget.onConfigChanged?.call(config);
                            },
                          ),
                          // A 通道滑块（对应原项目 dsbA Line 41, 63-66）
                          _buildSlider(
                            label: 'A',
                            value: config.a.toDouble(),
                            textColor: textColor,
                            onChanged: (value) {
                              setState(() {
                                config.a = value.toInt();
                              });
                              widget.onConfigChanged?.call(config);
                            },
                          ),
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

  /// 构建标题栏（对应原项目 AccentTextView 标题）
  Widget _buildTitleBar(Color textColor, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          // 对齐原项目 AccentTextView：使用 accentColor
          Text(
            'manga_color_filter'.getString(context),
            style: TextStyle(
              color: accentColor,
              fontSize: 18,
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

  /// 构建滑块组件（对应原项目 DetailSeekBar）
  Widget _buildSlider({
    required String label,
    required double value,
    required Color textColor,
    required ValueChanged<double> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          // 标题（对应原项目 DetailSeekBar.title，固定宽 60dp）
          SizedBox(
            width: 60,
            child: Text(
              label,
              style: TextStyle(color: textColor),
            ),
          ),
          // SeekBar（对应原项目 DetailSeekBar SeekBar，flex=4）
          Expanded(
            flex: 4,
            child: Slider(
              value: value,
              min: 0,
              max: 255,
              divisions: 255,
              label: value.toInt().toString(),
              onChanged: onChanged,
            ),
          ),
          // 当前值（对应原项目 DetailSeekBar 当前值，固定宽 60dp 右对齐）
          SizedBox(
            width: 60,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(
                value.toInt().toString(),
                style: TextStyle(color: textColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
