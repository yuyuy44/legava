import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/theme_config.dart'; // ThemeConfig
import 'package:legava/constants/event_bus.dart'
    as event_bus; // EventBus, postEvent
import 'package:legava/utils/color_utils.dart'; // ColorUtils

import 'dart:convert'; // jsonDecode, jsonEncode

import '../../read/config/draggable_sheet.dart'; // DraggableSheet
import 'manga_footer_config.dart';

/// 漫画底部设置对话框 - 对应原项目 MangaFooterSettingDialog.kt / dialog_manga_footer_setting.xml
///
/// 实现功能：
/// - 章节标签/章节号/章节名称显示开关（水平排列）
/// - 页码标签/页码显示开关（水平排列）
/// - 进度比例标签/进度比例显示开关（水平排列）
/// - 底部栏显示/隐藏（单选）
/// - 底部对齐方式（居左/居中，单选）
/// - 关闭时保存配置到 AppConfig（对应原项目 onDismiss Line 108-111）
class MangaFooterSettingDialog extends ConsumerStatefulWidget {
  const MangaFooterSettingDialog({super.key});

  @override
  ConsumerState<MangaFooterSettingDialog> createState() =>
      _MangaFooterSettingDialogState();
}

class _MangaFooterSettingDialogState
    extends ConsumerState<MangaFooterSettingDialog> {
  late MangaFooterConfig config;

  @override
  void initState() {
    super.initState();
    // 从 AppConfig 加载配置（对应原项目 Line 20-21）
    final configJson = AppConfig.instance.mangaFooterConfig;
    if (configJson.isNotEmpty) {
      try {
        final Map<String, dynamic> data = jsonDecode(configJson);
        config = MangaFooterConfig.fromJson(data);
      } catch (e) {
        config = MangaFooterConfig();
      }
    } else {
      config = MangaFooterConfig();
    }
  }

  /// 关闭时保存配置到 AppConfig（对应原项目 onDismiss Line 108-111）
  @override
  void deactivate() {
    AppConfig.instance.mangaFooterConfig = jsonEncode(config.toJson());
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

  /// 更新配置并通知阅读器（对应原项目 postEvent(EventBus.UP_MANGA_CONFIG, config)）
  void _updateConfig() {
    event_bus.postEvent(event_bus.EventBus.upMangaConfig, config);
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
                  // 标题栏（对应原项目 AccentTextView 文案 manga_footer_config, 18sp）
                  _buildTitleBar(textColor, accentColor),
                  // 内容区域（对应原项目 NestedScrollView + LinearLayout）
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 章节和文案（对应原项目 manga_header_chapter）
                          _buildSectionLabel(
                            'manga_header_chapter'.getString(context),
                            textColor,
                          ),
                          _buildCheckboxRow(
                            [
                              _CheckboxItem(
                                label: 'manga_check_chapter_label'.getString(
                                  context,
                                ),
                                value: config.hideChapterLabel,
                                onChanged: (value) {
                                  setState(() {
                                    config.hideChapterLabel = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                              _CheckboxItem(
                                label: 'manga_check_chapter'.getString(context),
                                value: config.hideChapter,
                                onChanged: (value) {
                                  setState(() {
                                    config.hideChapter = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                              _CheckboxItem(
                                label: 'manga_check_chapter_name'.getString(
                                  context,
                                ),
                                value: config.hideChapterName,
                                onChanged: (value) {
                                  setState(() {
                                    config.hideChapterName = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                            ],
                            textColor,
                            accentColor,
                          ),
                          // 页数和文案（对应原项目 manga_header_page）
                          _buildSectionLabel(
                            'manga_header_page'.getString(context),
                            textColor,
                          ),
                          _buildCheckboxRow(
                            [
                              _CheckboxItem(
                                label: 'manga_check_page_label'.getString(
                                  context,
                                ),
                                value: config.hidePageNumberLabel,
                                onChanged: (value) {
                                  setState(() {
                                    config.hidePageNumberLabel = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                              _CheckboxItem(
                                label: 'manga_check_page_number'.getString(
                                  context,
                                ),
                                value: config.hidePageNumber,
                                onChanged: (value) {
                                  setState(() {
                                    config.hidePageNumber = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                            ],
                            textColor,
                            accentColor,
                          ),
                          // 总进度和文案（对应原项目 manga_header_progress）
                          _buildSectionLabel(
                            'manga_header_progress'.getString(context),
                            textColor,
                          ),
                          _buildCheckboxRow(
                            [
                              _CheckboxItem(
                                label: 'manga_check_progress_label'.getString(
                                  context,
                                ),
                                value: config.hideProgressRatioLabel,
                                onChanged: (value) {
                                  setState(() {
                                    config.hideProgressRatioLabel = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                              _CheckboxItem(
                                label: 'manga_check_progress'.getString(
                                  context,
                                ),
                                value: config.hideProgressRatio,
                                onChanged: (value) {
                                  setState(() {
                                    config.hideProgressRatio = value;
                                  });
                                  _updateConfig();
                                },
                              ),
                            ],
                            textColor,
                            accentColor,
                          ),
                          // 页脚（对应原项目 manga_header_footer）
                          _buildSectionLabel(
                            'manga_header_footer'.getString(context),
                            textColor,
                          ),
                          _buildRadioRow<bool>(
                            groupValue: config.hideFooter,
                            textColor: textColor,
                            accentColor: accentColor,
                            onChanged: (value) {
                              setState(() {
                                config.hideFooter = value;
                              });
                              _updateConfig();
                            },
                            items: [
                              _RadioItem(
                                label: 'show'.getString(context),
                                value: false,
                              ),
                              _RadioItem(
                                label: 'hide'.getString(context),
                                value: true,
                              ),
                            ],
                          ),
                          // 对齐方式（对应原项目 rg_footer_orientation）
                          _buildRadioRow<int>(
                            groupValue: config.footerOrientation,
                            textColor: textColor,
                            accentColor: accentColor,
                            onChanged: (value) {
                              setState(() {
                                config.footerOrientation = value;
                              });
                              _updateConfig();
                            },
                            items: [
                              _RadioItem(
                                label: 'manga_radio_left'.getString(context),
                                value: 0,
                              ), // ALIGN_LEFT
                              _RadioItem(
                                label: 'manga_radio_center'.getString(context),
                                value: 1,
                              ), // ALIGN_CENTER
                            ],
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
            'manga_footer_config'.getString(context),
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

  /// 构建分区标签（对应原项目 TextView manga_header_xxx, 14sp primaryText）
  Widget _buildSectionLabel(String label, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Text(label, style: TextStyle(color: textColor, fontSize: 14)),
    );
  }

  /// 构建水平排列的复选框行（对应原项目 LinearLayout + ThemeCheckBox）
  Widget _buildCheckboxRow(
    List<_CheckboxItem> items,
    Color textColor,
    Color accentColor,
  ) {
    return Padding(
      padding: const EdgeInsets.only(left: 16),
      child: Wrap(
        spacing: 10,
        runSpacing: 4,
        children: items
            .map(
              (item) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: item.value,
                    onChanged: (value) => item.onChanged(value ?? false),
                    activeColor: accentColor,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  Text(item.label, style: TextStyle(color: textColor)),
                ],
              ),
            )
            .toList(),
      ),
    );
  }

  /// 构建水平排列的单选按钮行（对应原项目 RadioGroup + ThemeRadioButton）
  Widget _buildRadioRow<T>({
    required T groupValue,
    required List<_RadioItem<T>> items,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<T> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, top: 8),
      child: RadioGroup<T>(
        groupValue: groupValue,
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
        child: Wrap(
          spacing: 10,
          runSpacing: 4,
          children: items
              .map(
                (item) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Radio<T>(
                      value: item.value,
                      activeColor: accentColor,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    Text(item.label, style: TextStyle(color: textColor)),
                  ],
                ),
              )
              .toList(),
        ),
      ),
    );
  }
}

/// 复选框项数据
class _CheckboxItem {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  _CheckboxItem({
    required this.label,
    required this.value,
    required this.onChanged,
  });
}

/// 单选按钮项数据
class _RadioItem<T> {
  final String label;
  final T value;

  _RadioItem({required this.label, required this.value});
}
