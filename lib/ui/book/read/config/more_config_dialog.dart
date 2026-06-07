/// 更多配置对话框 - 对应原 Android 项目的 MoreConfigDialog.kt
///
/// 对齐原项目 pref_config_read.xml 中的所有设置项：
/// - 下拉选择：屏幕方向、屏幕超时、横屏双页、进度条行为
/// - 开关设置：隐藏状态栏、隐藏导航栏、全屏布局、中文排版等
/// - 点击项：点击区域配置、自定义翻页键
/// - 保留原有入口：边距配置、提示信息、背景与文本、自动滚动、朗读控制、朗读引擎
///
/// 使用底部弹出样式（与 ReadStyleDialog 一致）
library;

import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/event_bus.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/ui/book/read/page/provider/chapter_provider.dart';
import 'package:legado_flutter/utils/color_utils.dart';

import 'padding_config_dialog.dart';
import 'tip_config_dialog.dart';
import 'bg_text_config_dialog.dart';
import 'click_action_config_dialog.dart';
import 'page_key_dialog.dart';
import 'auto_read_dialog.dart';
import 'read_aloud_dialog.dart';
import 'read_aloud_config_dialog.dart';
import 'speak_engine_dialog.dart';

class MoreConfigDialog extends StatefulWidget {
  final ReadAloudDialogCallBack? readAloudCallBack;
  final AutoReadDialogCallBack? autoReadCallBack;
  final VoidCallback? onAutoPageStart;

  const MoreConfigDialog({
    super.key,
    this.readAloudCallBack,
    this.autoReadCallBack,
    this.onAutoPageStart,
  });

  @override
  State<MoreConfigDialog> createState() => _MoreConfigDialogState();
}

class _MoreConfigDialogState extends State<MoreConfigDialog> {
  // ==================== 下拉选择项定义 ====================

  /// 屏幕方向选项
  static const _screenOrientationOptions = [
    _Option(key: '0', label: '跟随系统'),
    _Option(key: '1', label: '竖屏'),
    _Option(key: '2', label: '横屏'),
    _Option(key: '3', label: '传感器'),
  ];

  /// 屏幕超时选项
  static const _keepLightOptions = [
    _Option(key: '0', label: '默认'),
    _Option(key: '1', label: '常亮'),
    _Option(key: '2', label: '阅读时常亮'),
  ];

  /// 横屏双页选项
  static const _doubleHorizontalPageOptions = [
    _Option(key: '0', label: '关闭'),
    _Option(key: '1', label: '仅横屏'),
    _Option(key: '2', label: '始终'),
  ];

  /// 进度条行为选项
  static const _progressBarBehaviorOptions = [
    _Option(key: 'page', label: '按页'),
    _Option(key: 'chapter', label: '按章节'),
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
      textColor = ColorUtils.getContrastColor(bgColor);
    }

    final dividerColor = textColor.withValues(alpha: 0.12);
    // 获取主题强调色
    final accentColor = _getAccentColor();

    return Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部标题栏
              _buildHeader(textColor, accentColor),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // ===== 屏幕设置区域 =====
                      _buildSectionTitle('屏幕设置', accentColor),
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
                      _buildSwitchTile(
                        title: '全屏布局',
                        value: AppConfig.instance.readBodyToLh,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.readBodyToLh = value;
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '刘海屏适配',
                        value: AppConfig.instance.paddingDisplayCutouts,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.paddingDisplayCutouts = value;
                          postEvent(EventBus.upConfig, [2]);
                          setState(() {});
                        },
                      ),
                      _buildDivider(dividerColor),

                      // ===== 排版设置区域 =====
                      _buildSectionTitle('排版设置', accentColor),
                      _buildListPreference(
                        title: '横屏双页',
                        options: _doubleHorizontalPageOptions,
                        currentValue: AppConfig.instance.doublePageHorizontal,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.doublePageHorizontal = value;
                          ChapterProvider.upStyle();
                          postEvent(EventBus.upConfig, [2, 5]);
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '中文排版',
                        value: AppConfig.instance.useZhLayout,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.useZhLayout = value;
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '两端对齐',
                        value: AppConfig.instance.textFullJustify,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.textFullJustify = value;
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '底部对齐',
                        value: AppConfig.instance.textBottomJustify,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.textBottomJustify = value;
                          setState(() {});
                        },
                      ),
                      _buildDivider(dividerColor),

                      // ===== 翻页设置区域 =====
                      _buildSectionTitle('翻页设置', accentColor),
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
                      _buildSwitchTile(
                        title: '播放时音量键翻页',
                        value: AppConfig.instance.volumeKeyPageOnPlay,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.volumeKeyPageOnPlay = value;
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '长按翻页',
                        value: AppConfig.instance.keyPageOnLongPress,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.keyPageOnLongPress = value;
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '滚动翻页无动画',
                        value: AppConfig.instance.noAnimScrollPage,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.noAnimScrollPage = value;
                          setState(() {});
                        },
                      ),
                      _buildTapTile(
                        title: '翻页触摸灵敏度',
                        subtitle: '当前: ${AppConfig.instance.pageTouchSlop}',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () => _showPageTouchSlopDialog(),
                      ),
                      _buildDivider(dividerColor),

                      // ===== 阅读行为区域 =====
                      _buildSectionTitle('阅读行为', accentColor),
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
                      _buildSwitchTile(
                        title: '文字可选择',
                        value: AppConfig.instance.textSelectAble,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.textSelectAble = value;
                          postEvent(EventBus.upConfig, [7]);
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '显示亮度视图',
                        value: AppConfig.instance.showBrightnessView,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.showBrightnessView = value;
                          setState(() {});
                        },
                      ),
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
                      _buildSwitchTile(
                        title: '展开文字菜单',
                        value: AppConfig.instance.expandTextMenu,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.expandTextMenu = value;
                          setState(() {});
                        },
                      ),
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
                      _buildSwitchTile(
                        title: '显示标题栏附加信息',
                        value: AppConfig.instance.showReadTitleBarAddition,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.showReadTitleBarAddition = value;
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '菜单栏跟随页面风格',
                        value: AppConfig.instance.readBarStyleFollowPage,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.readBarStyleFollowPage = value;
                          postEvent(EventBus.updateReadActionBar, true);
                          setState(() {});
                        },
                      ),
                      _buildSwitchTile(
                        title: '优化渲染',
                        value: AppConfig.instance.optimizeRender,
                        textColor: textColor,
                        accentColor: accentColor,
                        onChanged: (value) {
                          AppConfig.instance.optimizeRender = value;
                          ChapterProvider.upStyle();
                          postEvent(EventBus.upConfig, [2, 5]);
                          setState(() {});
                        },
                      ),
                      _buildDivider(dividerColor),

                      // ===== 点击区域与按键 =====
                      _buildSectionTitle('点击与按键', accentColor),
                      _buildTapTile(
                        title: '点击区域配置',
                        subtitle: '9宫格点击动作配置',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) =>
                                const ClickActionConfigDialog(),
                          );
                        },
                      ),
                      _buildTapTile(
                        title: '自定义翻页键',
                        subtitle: '音量键、返回键配置',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => const PageKeyDialog(),
                          );
                        },
                      ),
                      _buildDivider(dividerColor),

                      // ===== 外观配置入口 =====
                      _buildSectionTitle('外观配置', accentColor),
                      _buildTapTile(
                        title: '边距配置',
                        subtitle: '上下左右页边距',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          Navigator.pop(context);
                          showDialog(
                            context: context,
                            builder: (context) =>
                                const PaddingConfigDialog(),
                          );
                        },
                      ),
                      _buildTapTile(
                        title: '提示信息',
                        subtitle: '显示章节名、时间等',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          Navigator.pop(context);
                          showDialog(
                            context: context,
                            builder: (context) => const TipConfigDialog(),
                          );
                        },
                      ),
                      _buildTapTile(
                        title: '背景与文本',
                        subtitle: '背景颜色、文本颜色',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          Navigator.pop(context);
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (_) => BgTextConfigDialog(
                              configIndex: ReadBookConfig.styleSelect,
                            ),
                          );
                        },
                      ),
                      _buildDivider(dividerColor),

                      // ===== 自动与朗读 =====
                      _buildSectionTitle('自动与朗读', accentColor),
                      _buildTapTile(
                        title: '朗读配置',
                        subtitle: '来电暂停、唤醒锁、流式音频等',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (context) =>
                                const ReadAloudConfigDialog(),
                          );
                        },
                      ),
                      _buildTapTile(
                        title: '自动滚动',
                        subtitle: '定时自动翻页',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          widget.onAutoPageStart?.call();
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => AutoReadDialog(
                                callBack: widget.autoReadCallBack),
                          );
                        },
                      ),
                      _buildTapTile(
                        title: '朗读控制',
                        subtitle: '开始/暂停朗读',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) => ReadAloudDialog(
                              callBack: widget.readAloudCallBack,
                            ),
                          );
                        },
                      ),
                      _buildTapTile(
                        title: '朗读引擎',
                        subtitle: 'TTS引擎选择与配置',
                        textColor: textColor,
                        accentColor: accentColor,
                        onTap: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (context) =>
                                const SpeakEngineDialog(),
                          );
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
            '更多配置',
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

  /// 构建区域标题
  Widget _buildSectionTitle(String title, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: TextStyle(
            color: accentColor,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  /// 构建分隔线
  Widget _buildDivider(Color dividerColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Divider(height: 0.5, thickness: 0.5, color: dividerColor),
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
      trailing: Text(
        currentLabel,
        style: TextStyle(color: textColor.withValues(alpha: 0.6), fontSize: 13),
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
        title: const Text('翻页触摸灵敏度'),
        content: StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('当前值: $selectedValue (0=默认)'),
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
                SizedBox(
                  width: 24,
                  child: isSelected
                      ? Icon(Icons.check, size: 16, color: accentColor)
                      : null,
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
