/// 更多配置对话框 - 对应原 Android 项目的 MoreConfigDialog.kt
///
/// 对齐原项目 pref_config_read.xml 中的所有设置项：
/// - 下拉选择：屏幕方向、屏幕超时、横屏双页、进度条行为
/// - 开关设置：隐藏状态栏、隐藏导航栏、全屏布局、中文排版等
/// - 点击项：点击区域配置、自定义翻页键
///
/// 使用底部弹出样式（与 ReadStyleDialog 一致）
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/ui/book/read/page/provider/chapter_provider.dart';
import 'package:legado_flutter/utils/color_utils.dart';

import 'click_action_config_dialog.dart';
import 'draggable_sheet.dart';
import 'page_key_dialog.dart';

class MoreConfigDialog extends StatefulWidget {
  const MoreConfigDialog({
    super.key,
  });

  @override
  State<MoreConfigDialog> createState() => _MoreConfigDialogState();
}

class _MoreConfigDialogState extends State<MoreConfigDialog> {
  // ==================== 下拉选择项定义 ====================

  /// 屏幕方向选项（对应原项目 screen_direction_title / screen_direction_value）
  static const _screenOrientationOptions = [
    _Option(key: '0', label: '跟随系统'),
    _Option(key: '1', label: '竖向'),
    _Option(key: '2', label: '横向'),
    _Option(key: '3', label: '跟随传感器'),
    _Option(key: '4', label: '反向竖屏'),
  ];

  /// 屏幕超时选项（对应原项目 screen_time_out / screen_time_out_value）
  static const _keepLightOptions = [
    _Option(key: '0', label: '默认'),
    _Option(key: '60', label: '1分钟'),
    _Option(key: '300', label: '5分钟'),
    _Option(key: '600', label: '10分钟'),
    _Option(key: '-1', label: '常亮'),
  ];

  /// 横屏双页选项（对应原项目 double_page_title / double_page_value）
  static const _doubleHorizontalPageOptions = [
    _Option(key: '0', label: '全局单页'),
    _Option(key: '1', label: '全局双页'),
    _Option(key: '2', label: '横屏双页'),
    _Option(key: '3', label: '平板/横屏双页'),
  ];

  /// 进度条行为选项（对应原项目 progress_bar_behavior_title / progress_bar_behavior_value）
  static const _progressBarBehaviorOptions = [
    _Option(key: 'page', label: '调整本章页数'),
    _Option(key: 'chapter', label: '调整章节位置'),
  ];

  @override
  Widget build(BuildContext context) {
    // 跟随阅读配置的背景色和文字色（与 read_menu 沉浸式颜色一致）
    final immersiveMenu = AppConfig.instance.readBarStyleFollowPage &&
        ReadBookConfig.durConfig.curBgType() == 0;

    Color bgColor;
    Color textColor;
    if (immersiveMenu) {
      // 沉浸模式：使用阅读配置的背景色和文字色
      try {
        final bgStr = ReadBookConfig.durConfig.curBgStr();
        final hex = bgStr.startsWith('#') ? bgStr.substring(1) : bgStr;
        bgColor = Color(0xFF000000 | int.parse(hex, radix: 16));
      } catch (e) {
        bgColor = _getBottomBackgroundColor();
      }
      textColor = Color(ReadBookConfig.durConfig.curTextColor());
    } else {
      // 非沉浸模式：使用主题背景色
      bgColor = _getBottomBackgroundColor();
      // 对应原项目 getPrimaryTextColor(isLight): 浅色背景用 #DE000000 (87%黑)，深色背景用 #FFFFFFFF (纯白)
      // 注意: 不使用 getContrastColor，原项目 preference 文本使用 @color/primaryText
      textColor = ColorUtils.getPrimaryTextColor(
        !ColorUtils.isDarkColor(bgColor),
      );
    }

    // 获取主题强调色
    final accentColor = _getAccentColor();

    return GestureDetector(
      // 点击弹窗外部区域关闭弹窗
      onTap: () => Navigator.of(context).pop(),
      behavior: HitTestBehavior.opaque,
      child: Align(
        alignment: Alignment.bottomCenter,
        // 对应原项目 MoreConfigDialog.onStart: setLayout(MATCH_PARENT, WRAP_CONTENT)
        // SizedBox(width: double.infinity) 使对话框全屏宽，对齐原项目行为
        child: SizedBox(
          width: double.infinity,
          child: Material(
        color: bgColor,
        // 对应原项目 MoreConfigDialog.onStart: setBackgroundDrawableResource(R.color.background)
        // 原项目为平面矩形，无圆角
        child: SafeArea(
          top: false,
          child: DraggableSheet(
            handleColor: textColor,
            // 对应原项目 MoreConfigDialog.onStart: setLayout(MATCH_PARENT, 360.dpToPx())
            initialHeight: 360,
            child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部标题栏
              _buildHeader(textColor, accentColor),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    // 顺序对应原项目 pref_config_read.xml（扁平列表，无分类分组）
                    children: [
                      // 1. screenOrientation
                      _buildListPreference(
                        title: '屏幕方向',
                        options: _screenOrientationOptions,
                        currentValue: AppConfig.instance.screenOrientation ?? '0',
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.screenOrientation = value;
                          setState(() {});
                        },
                      ),
                      // 2. keep_light
                      _buildListPreference(
                        title: '屏幕超时',
                        options: _keepLightOptions,
                        currentValue: AppConfig.instance.keepLight,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.keepLight = value;
                          postEvent(EventBus.upConfig, [0, 2]);
                          setState(() {});
                        },
                      ),
                      // 3. hideStatusBar
                      _buildSwitchTile(
                        title: '隐藏状态栏',
                        value: AppConfig.instance.hideStatusBar,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.hideStatusBar = value;
                          postEvent(EventBus.upConfig, [0, 2]);
                          setState(() {});
                        },
                      ),
                      // 4. hideNavigationBar
                      _buildSwitchTile(
                        title: '隐藏导航栏',
                        value: AppConfig.instance.hideNavigationBar,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.hideNavigationBar = value;
                          postEvent(EventBus.upConfig, [0, 2]);
                          setState(() {});
                        },
                      ),
                      // 5. readBodyToLh
                      _buildSwitchTile(
                        // 对应原项目 R.string.read_body_to_lh = "扩展到刘海"
                        title: '扩展到刘海',
                        value: AppConfig.instance.readBodyToLh,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.readBodyToLh = value;
                          // 对应原项目 PreferKey.readBodyToLh -> activity?.recreate()
                          postEvent(EventBus.upConfig, [0, 2]);
                          setState(() {});
                        },
                      ),
                      // 6. paddingDisplayCutouts
                      _buildSwitchTile(
                        title: '填充刘海区域',
                        value: AppConfig.instance.paddingDisplayCutouts,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.paddingDisplayCutouts = value;
                          postEvent(EventBus.upConfig, [2]);
                          setState(() {});
                        },
                      ),
                      // 7. doubleHorizontalPage
                      _buildListPreference(
                        title: '平板/横屏双页',
                        options: _doubleHorizontalPageOptions,
                        currentValue: AppConfig.instance.doublePageHorizontal,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.doublePageHorizontal = value;
                          ChapterProvider.upStyle();
                          postEvent(EventBus.upConfig, [2, 10]);
                          setState(() {});
                        },
                      ),
                      // 8. progressBarBehavior
                      _buildListPreference(
                        title: '进度条行为',
                        options: _progressBarBehaviorOptions,
                        currentValue: AppConfig.instance.progressBarBehavior,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.progressBarBehavior = value;
                          postEvent(EventBus.upSeekBar, true);
                          setState(() {});
                        },
                      ),
                      // 9. useZhLayout
                      _buildSwitchTile(
                        title: '使用自定义中文分行',
                        value: AppConfig.instance.useZhLayout,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.useZhLayout = value;
                          setState(() {});
                        },
                      ),
                      // 10. textFullJustify
                      _buildSwitchTile(
                        title: '文字两端对齐',
                        value: AppConfig.instance.textFullJustify,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.textFullJustify = value;
                          setState(() {});
                        },
                      ),
                      // 11. textBottomJustify
                      _buildSwitchTile(
                        // 对应原项目 R.string.text_bottom_justify = "文字底部对齐"
                        title: '文字底部对齐',
                        value: AppConfig.instance.textBottomJustify,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.textBottomJustify = value;
                          setState(() {});
                        },
                      ),
                      // 12. mouseWheelPage
                      _buildSwitchTile(
                        title: '鼠标滚轮翻页',
                        value: AppConfig.instance.mouseWheelPage,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.mouseWheelPage = value;
                          setState(() {});
                        },
                      ),
                      // 13. volumeKeyPage
                      _buildSwitchTile(
                        title: '音量键翻页',
                        value: AppConfig.instance.volumeKeyPage,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.volumeKeyPage = value;
                          setState(() {});
                        },
                      ),
                      // 14. volumeKeyPageOnPlay
                      _buildSwitchTile(
                        title: '朗读时音量键翻页',
                        value: AppConfig.instance.volumeKeyPageOnPlay,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.volumeKeyPageOnPlay = value;
                          setState(() {});
                        },
                      ),
                      // 15. keyPageOnLongPress
                      _buildSwitchTile(
                        // 对应原项目 R.string.key_page_on_long_press = "按键长按翻页"
                        title: '按键长按翻页',
                        value: AppConfig.instance.keyPageOnLongPress,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.keyPageOnLongPress = value;
                          setState(() {});
                        },
                      ),
                      // 16. pageTouchSlop
                      _buildTapTile(
                        title: '滑动翻页阈值',
                        subtitle: '滑动多长距离才会触发滑动翻页（系统默认值 ${AppConfig.instance.pageTouchSlop} px）',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () => _showPageTouchSlopDialog(),
                      ),
                      // 17. autoChangeSource
                      _buildSwitchTile(
                        title: '自动换源',
                        value: AppConfig.instance.autoChangeSource,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.autoChangeSource = value;
                          setState(() {});
                        },
                      ),
                      // 18. selectText
                      _buildSwitchTile(
                        title: '长按选择文本',
                        value: AppConfig.instance.textSelectAble,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.textSelectAble = value;
                          postEvent(EventBus.upConfig, [7]);
                          setState(() {});
                        },
                      ),
                      // 19. showBrightnessView
                      _buildSwitchTile(
                        title: '显示亮度调节控件',
                        value: AppConfig.instance.showBrightnessView,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.showBrightnessView = value;
                          setState(() {});
                        },
                      ),
                      // 20. noAnimScrollPage
                      _buildSwitchTile(
                        title: '禁用滚动点击动画',
                        value: AppConfig.instance.noAnimScrollPage,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.noAnimScrollPage = value;
                          setState(() {});
                        },
                      ),
                      // 21. previewImageByClick
                      _buildSwitchTile(
                        title: '点击预览图片',
                        value: AppConfig.instance.previewImageByClick,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.previewImageByClick = value;
                          setState(() {});
                        },
                      ),
                      // 22. optimizeRender
                      _buildSwitchTile(
                        title: '启用绘制优化',
                        value: AppConfig.instance.optimizeRender,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.optimizeRender = value;
                          ChapterProvider.upStyle();
                          postEvent(EventBus.upConfig, [2, 10]);
                          setState(() {});
                        },
                      ),
                      // 23. clickRegionalConfig
                      _buildTapTile(
                        title: '点击区域设置',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            constraints: const BoxConstraints(
                                maxWidth: double.infinity),
                            builder: (context) =>
                                const ClickActionConfigDialog(),
                          );
                        },
                      ),
                      // 24. disableReturnKey
                      _buildSwitchTile(
                        title: '禁用返回键',
                        value: AppConfig.instance.disableReturnKey,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.disableReturnKey = value;
                          setState(() {});
                        },
                      ),
                      // 25. customPageKey
                      _buildTapTile(
                        title: '自定义翻页按键',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            constraints: const BoxConstraints(
                                maxWidth: double.infinity),
                            builder: (context) => const PageKeyDialog(),
                          );
                        },
                      ),
                      // 26. expandTextMenu
                      _buildSwitchTile(
                        title: '展开文本选择菜单',
                        value: AppConfig.instance.expandTextMenu,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.expandTextMenu = value;
                          setState(() {});
                        },
                      ),
                      // 27. showReadTitleAddition
                      _buildSwitchTile(
                        title: '展示顶部工具栏附加区域',
                        value: AppConfig.instance.showReadTitleBarAddition,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.showReadTitleBarAddition = value;
                          setState(() {});
                        },
                      ),
                      // 28. readBarStyleFollowPage
                      _buildSwitchTile(
                        title: '工具栏样式跟随页面',
                        value: AppConfig.instance.readBarStyleFollowPage,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.readBarStyleFollowPage = value;
                          postEvent(EventBus.updateReadActionBar, true);
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 8),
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
      ),
    );
  }

  // ==================== 构建方法 ====================

  /// 获取主题强调色（与 read_menu 一致）
  Color _getAccentColor() {
    final isNight = AppConfig.instance.isNightTheme;
    if (isNight) {
      return Color(AppConfig.instance.colorAccentNight);
    } else {
      return Color(AppConfig.instance.colorAccent);
    }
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

  /// 构建顶部标题栏
  Widget _buildHeader(Color textColor, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Text(
            '其它设置',
            style: TextStyle(
              color: accentColor,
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

  /// 构建开关设置项（对应原项目 SwitchPreference）
  Widget _buildSwitchTile({
    required String title,
    required bool value,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<bool> onChanged,
  }) {
    return SwitchListTile(
      title: Text(title, style: TextStyle(color: textColor, fontSize: 14)),
      value: value,
      onChanged: onChanged,
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      activeThumbColor: accentColor,
      activeTrackColor: accentColor.withValues(alpha: 0.5),
    );
  }

  /// 构建下拉选择设置项（对应原项目 ListPreference）
  Widget _buildListPreference({
    required String title,
    required List<_Option> options,
    required String currentValue,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<String> onChanged,
  }) {
    final currentLabel = options
            .where((o) => o.key == currentValue)
            .map((o) => o.label)
            .firstOrNull ??
        currentValue;

    return ListTile(
      title: Text(title, style: TextStyle(color: textColor, fontSize: 14)),
      // 对应原项目 item_fillet_text:
      //   margin=3dp, padding top/bottom=4dp left/right=12dp
      //   text color=@color/primaryText (全不透明), textSize=14sp
      //   background=selector_fillet_btn_bg (圆角选择器)
      trailing: Container(
        // 对应原项目 margin=3dp
        margin: const EdgeInsets.all(3),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: textColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          currentLabel,
          // 对应原项目 @color/primaryText 全不透明，fontSize 14sp
          style: TextStyle(color: textColor, fontSize: 14),
        ),
      ),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      onTap: () => _showListPreferenceDialog(
        title: title,
        options: options,
        currentValue: currentValue,
        textColor: textColor,
        accentColor: accentColor,
        onChanged: onChanged,
      ),
    );
  }

  /// 构建点击项（对应原项目 Preference）
  Widget _buildTapTile({
    required String title,
    String? subtitle,
    required Color textColor,
    required Color accentColor,
    required VoidCallback onTap,
  }) {
    return ListTile(
      title: Text(title, style: TextStyle(color: textColor, fontSize: 14)),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                  color: textColor.withValues(alpha: 0.5), fontSize: 12),
            )
          : null,
      trailing: Icon(Icons.chevron_right, color: accentColor),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      onTap: onTap,
    );
  }

  /// 显示翻页触摸灵敏度对话框（对应原项目 pageTouchSlop Preference）
  void _showPageTouchSlopDialog() {
    int selectedValue = AppConfig.instance.pageTouchSlop;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('滑动翻页阈值（0 = 系统默认值）'),
        content: StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('当前值: $selectedValue（0 = 系统默认值）'),
                const SizedBox(height: 8),
                Slider(
                  value: selectedValue.toDouble(),
                  min: 0,
                  max: 100,
                  divisions: 100,
                  label: '$selectedValue',
                  onChanged: (value) {
                    setDialogState(() => selectedValue = value.toInt());
                  },
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              AppConfig.instance.pageTouchSlop = selectedValue;
              Navigator.pop(ctx);
              setState(() {});
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 显示下拉选择对话框
  void _showListPreferenceDialog({
    required String title,
    required List<_Option> options,
    required String currentValue,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<String> onChanged,
  }) {
    showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(title),
        children: options.map((option) {
          final isSelected = option.key == currentValue;
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(ctx);
              if (!isSelected) {
                onChanged(option.key);
              }
            },
            child: Row(
              children: [
                Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: isSelected ? accentColor : textColor.withValues(alpha: 0.4),
                ),
                const SizedBox(width: 8),
                Text(option.label),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// 下拉选项数据类
class _Option {
  final String key;
  final String label;
  const _Option({required this.key, required this.label});
}
