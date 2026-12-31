/// 更多配置对话框 - 对应原 Android 项目的 MoreConfigDialog.kt
///
/// 对齐原项目 pref_config_read.xml 中的所有设置项：
/// - 下拉选择：屏幕方向、屏幕超时、横屏双页、进度条行为
/// - 开关设置：隐藏状态栏、隐藏导航栏、全屏布局、中文排版等
/// - 点击项：点击区域配置、自定义翻页键
///
/// 使用底部弹出样式（与 ReadStyleDialog 一致）
library;

import 'dart:io';

import 'package:legava/generated/i18n_keys.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/read/pull_bookmark.dart'; // 下拉书签默认距离
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/read/punctuation_compress_rule.dart'; // PunctuationCompressMode
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:legava/utils/color_utils.dart';

import 'click_action_config_dialog.dart';
import 'draggable_sheet.dart';
import 'page_key_dialog.dart';
import 'reader_menu_config_dialog.dart';
import 'read_style_preview.dart';
import 'text_select_menu_config_dialog.dart';
import '../../../dict/color_dict_protocol.dart';
import '../../../../utils/app_i18n.dart';

import 'dart:async';

class MoreConfigDialog extends StatefulWidget {
  const MoreConfigDialog({super.key});

  @override
  State<MoreConfigDialog> createState() => _MoreConfigDialogState();
}

class _MoreConfigDialogState extends State<MoreConfigDialog> {
  // ==================== 下拉选择项定义 ====================

  /// 屏幕方向选项（对应原项目 arrays.xml screen_direction_title）
  ///
  /// 原数组依次为：screen_unspecified / screen_portrait / screen_landscape /
  /// screen_sensor / screen_portrait_reversed。
  /// 此前 3、4 项用了自造的 follow_sensor / reverse_portrait，i18n 中并不存在，
  /// 下拉会直接显示原始 key 字符串；改回原项目同名 key 即可复用既有译文。
  static const _screenOrientationOptions = [
    _Option(key: '0', label: 'screen_unspecified'),
    _Option(key: '1', label: 'screen_portrait'),
    _Option(key: '2', label: 'screen_landscape'),
    _Option(key: '3', label: 'screen_sensor'),
    _Option(key: '4', label: 'screen_portrait_reversed'),
  ];

  /// 屏幕超时选项（对应原项目 screen_time_out / screen_time_out_value）
  static const _keepLightOptions = [
    _Option(key: '0', label: 'text_default'),
    _Option(key: '60', label: 'one_minute'),
    _Option(key: '300', label: 'five_minutes'),
    _Option(key: '600', label: 'ten_minutes'),
    _Option(key: '-1', label: 'always_on'),
  ];

  /// 横屏双页选项（对应原项目 double_page_title / double_page_value）
  static const _doubleHorizontalPageOptions = [
    _Option(key: '0', label: 'global_single_page'),
    _Option(key: '1', label: 'global_double_page'),
    _Option(key: '2', label: 'landscape_double_page'),
    _Option(key: '3', label: 'double_page_horizontal'),
  ];

  /// 进度条行为选项（对应原项目 progress_bar_behavior_title / progress_bar_behavior_value）
  static const _progressBarBehaviorOptions = [
    _Option(key: 'page', label: 'adjust_chapter_page'),
    _Option(key: 'chapter', label: 'adjust_chapter_index'),
  ];

  @override
  Widget build(BuildContext context) {
    // 跟随阅读配置的背景色和文字色（与 read_menu 沉浸式颜色一致）
    final immersiveMenu =
        AppConfig.instance.readBarStyleFollowPage &&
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

    // 获取主题强调色（对齐铁律：使用 ThemeConfig.getAccentColor() 而非 AppConfig.colorAccent）
    final accentColor = Color(ThemeConfig.getAccentColor());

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
                // 对齐铁律：所有设置弹窗高度为屏幕一半
                initialHeight: MediaQuery.of(context).size.height / 2,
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
                            // 0.1 paragraphReadMode / paragraphReadControls /
                            // paragraphReadProgress（上游 2026/10/30 新增，位于 XML 顶部）
                            _buildSwitchTile(
                              title: 'paragraph_read_mode'.getString(context),
                              subtitle: 'paragraph_read_mode_summary'.getString(
                                context,
                              ),
                              value: AppConfig.instance.paragraphReadMode,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.paragraphReadMode = value;
                                postEvent(EventBus.paragraphReadMode);
                                setState(() {});
                              },
                            ),
                            // 上游 android:dependency="paragraphReadMode"：
                            // 主开关关闭时子开关置灰，但保留其值。
                            _buildSwitchTile(
                              title: 'paragraph_read_controls'.getString(
                                context,
                              ),
                              value: AppConfig.instance.paragraphReadControls,
                              enabled: AppConfig.instance.paragraphReadMode,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.paragraphReadControls =
                                    value;
                                postEvent(EventBus.paragraphReadMode);
                                setState(() {});
                              },
                            ),
                            _buildSwitchTile(
                              title: 'paragraph_read_progress'.getString(
                                context,
                              ),
                              value: AppConfig.instance.paragraphReadProgress,
                              enabled: AppConfig.instance.paragraphReadMode,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.paragraphReadProgress =
                                    value;
                                postEvent(EventBus.paragraphReadMode);
                                setState(() {});
                              },
                            ),
                            // 1. screenOrientation
                            _buildListPreference(
                              title: 'screen_direction'.getString(context),
                              options: _screenOrientationOptions,
                              currentValue:
                                  AppConfig.instance.screenOrientation ?? '0',
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.screenOrientation = value;
                                setState(() {});
                              },
                            ),
                            // 2. keep_light
                            _buildListPreference(
                              title: 'keep_light'.getString(context),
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
                              title: 'hide_status_bar_title'.getString(context),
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
                              title: 'hide_navigation_bar_title'.getString(
                                context,
                              ),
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
                              title: 'extend_to_cutout'.getString(context),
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
                              title: 'padding_display_cutouts'.getString(
                                context,
                              ),
                              value: AppConfig.instance.paddingDisplayCutouts,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.paddingDisplayCutouts =
                                    value;
                                postEvent(EventBus.upConfig, [2]);
                                setState(() {});
                              },
                            ),
                            // 7. doubleHorizontalPage
                            _buildListPreference(
                              title: 'double_page_horizontal'.getString(
                                context,
                              ),
                              options: _doubleHorizontalPageOptions,
                              currentValue:
                                  AppConfig.instance.doublePageHorizontal,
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
                              title: 'progress_bar_behavior'.getString(context),
                              options: _progressBarBehaviorOptions,
                              currentValue:
                                  AppConfig.instance.progressBarBehavior,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.progressBarBehavior = value;
                                postEvent(EventBus.upSeekBar, true);
                                setState(() {});
                              },
                            ),
                            // 下拉切换书签（对应原项目 PreferKey.pullToToggleBookmark）
                            _buildSwitchTile(
                              title: 'pull_to_toggle_bookmark'.getString(
                                context,
                              ),
                              subtitle: 'pull_to_toggle_bookmark_summary'
                                  .getString(context),
                              value: AppConfig.instance.pullToToggleBookmark,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.pullToToggleBookmark = value;
                                // 开关变化要刷新书签标志的显示
                                postEvent(EventBus.upConfig, [0, 2]);
                                setState(() {});
                              },
                            ),
                            // 下拉书签阈值（对应原项目 PreferKey.pullBookmarkDistance）
                            _buildTapTile(
                              title: 'pull_bookmark_distance_title'.getString(
                                context,
                              ),
                              subtitle: I18nFmt.pullBookmarkDistanceSummary(
                                resolvePullBookmarkDistance(
                                  0,
                                  defaultPullBookmarkTouchSlop,
                                ).round().toString(),
                              ),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () =>
                                  unawaited(_showPullDistanceDialog(context)),
                            ),
                            // 9. useZhLayout
                            _buildSwitchTile(
                              title: 'use_zh_layout'.getString(context),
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
                              title: 'text_full_justify'.getString(context),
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
                              title: 'text_bottom_justify'.getString(context),
                              value: AppConfig.instance.textBottomJustify,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.textBottomJustify = value;
                                setState(() {});
                              },
                            ),
                            // 标点挤压（对应原项目 PreferKey.punctuationCompress）
                            _buildTapTile(
                              title: 'punctuation_compress'.getString(context),
                              subtitle: _punctuationCompressLabel(),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () => _showListPreferenceDialog(
                                title: 'punctuation_compress'.getString(
                                  context,
                                ),
                                options: const [
                                  _Option(
                                    key: 'none',
                                    label: 'punctuation_compress_none',
                                  ),
                                  _Option(
                                    key: 'lineEnd',
                                    label: 'punctuation_compress_line_end',
                                  ),
                                  _Option(
                                    key: 'adjacent',
                                    label: 'punctuation_compress_adjacent',
                                  ),
                                  _Option(
                                    key: 'adjacentLineEnd',
                                    label: 'punctuation_compress_adjacent_line_end',
                                  ),
                                  _Option(
                                    key: 'all',
                                    label: 'punctuation_compress_all',
                                  ),
                                ],
                                currentValue:
                                    ReadBookConfig().punctuationCompress.key,
                                textColor: textColor,
                                accentColor: accentColor,
                                onChanged: (key) {
                                  ReadBookConfig().punctuationCompress =
                                      PunctuationCompressMode.fromKey(key);
                                  // 必须触发重排：这两项只改设置不会重新排版，
                                  // 当前页就看不到任何变化（上游对这些 key
                                  // 统一发 UP_CONFIG，见 MoreConfigDialog）。
                                  ChapterProvider.upStyle();
                                  postEvent(EventBus.upConfig, [2, 10]);
                                  setState(() {});
                                },
                              ),
                            ),
                            // 段首标点悬挂（对应原项目 PreferKey.hangingPunctuation）
                            _buildSwitchTile(
                              title: 'hanging_punctuation'.getString(context),
                              value: ReadBookConfig().hangingPunctuation,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                ReadBookConfig().hangingPunctuation = value;
                                ChapterProvider.upStyle();
                                postEvent(EventBus.upConfig, [2, 10]);
                                setState(() {});
                              },
                            ),
                            // 适配特殊样式（对应上游 PreferKey.adaptSpecialStyle）
                            // 上游 MoreConfigDialog.kt:146 对该 key 发 UP_CONFIG[5]
                            // 触发重排，这里保持一致。
                            _buildSwitchTile(
                              title: 'adapt_special_style'.getString(context),
                              value: AppConfig.instance.adaptSpecialStyle,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.adaptSpecialStyle = value;
                                postEvent(EventBus.upConfig, [5]);
                                setState(() {});
                              },
                            ),
                            // 显示备忘入口（对应上游 PreferKey.showBookMemo）
                            _buildSwitchTile(
                              title: 'show_book_memo'.getString(context),
                              subtitle: 'show_book_memo_summary'.getString(
                                context,
                              ),
                              value: AppConfig.instance.showBookMemo,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.showBookMemo = value;
                                setState(() {});
                              },
                            ),
                            // 12. mouseWheelPage
                            _buildSwitchTile(
                              title: 'mouse_wheel_page'.getString(context),
                              value: AppConfig.instance.mouseWheelPage,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.mouseWheelPage = value;
                                setState(() {});
                              },
                            ),
                            // 13. volumeKeyPage（iOS 不支持，保留入口并说明）
                            _buildSwitchTile(
                              title: 'volume_key_page'.getString(context),
                              subtitle: Platform.isIOS
                                  ? 'volume_key_android_only'.getString(context)
                                  : null,
                              value: AppConfig.instance.volumeKeyPage,
                              textColor: textColor,
                              accentColor: accentColor,
                              enabled: !Platform.isIOS,
                              onChanged: (value) {
                                AppConfig.instance.volumeKeyPage = value;
                                setState(() {});
                              },
                            ),
                            // 14. volumeKeyPageOnPlay
                            _buildSwitchTile(
                              title: 'volume_key_page_on_play'.getString(
                                context,
                              ),
                              value: AppConfig.instance.volumeKeyPageOnPlay,
                              textColor: textColor,
                              accentColor: accentColor,
                              enabled: !Platform.isIOS,
                              onChanged: (value) {
                                AppConfig.instance.volumeKeyPageOnPlay = value;
                                setState(() {});
                              },
                            ),
                            // 15. keyPageOnLongPress
                            _buildSwitchTile(
                              // 对应原项目 R.string.key_page_on_long_press = "按键长按翻页"
                              title: 'key_page_on_long_press'.getString(
                                context,
                              ),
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
                              title: 'page_touch_slop_title'.getString(context),
                              subtitle: I18nFmt.pageTouchSlopSummary(
                                AppConfig.instance.pageTouchSlop,
                              ),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () => _showPageTouchSlopDialog(),
                            ),
                            // 16.1 pageTouchClick（边缘点击阈值）
                            _buildTapTile(
                              title: 'page_touch_click_title'.getString(
                                context,
                              ),
                              subtitle: I18nFmt.pageTouchClickSummary(
                                AppConfig.instance.pageTouchClick,
                              ),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () => _showPageTouchClickDialog(),
                            ),
                            // 17. autoChangeSource
                            _buildSwitchTile(
                              title: 'auto_change_source'.getString(context),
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
                              title: 'selectText'.getString(context),
                              value: AppConfig.instance.textSelectAble,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.textSelectAble = value;
                                postEvent(EventBus.upConfig, [7]);
                                setState(() {});
                              },
                            ),
                            // 18.1 longPressSelectParagraph
                            _buildSwitchTile(
                              title: 'long_press_select_paragraph'.getString(
                                context,
                              ),
                              value:
                                  AppConfig.instance.longPressSelectParagraph,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.longPressSelectParagraph =
                                    value;
                                setState(() {});
                              },
                            ),
                            // 19. showBrightnessView
                            _buildSwitchTile(
                              title: 'show_brightness_view'.getString(context),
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
                              title: 'no_anim_scroll_page'.getString(context),
                              value: AppConfig.instance.noAnimScrollPage,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.noAnimScrollPage = value;
                                setState(() {});
                              },
                            ),
                            // 20.1 clickImgWay（点击图片的处理方式）
                            _buildListPreference(
                              title: 'click_image_way'.getString(context),
                              options: const [
                                _Option(
                                  key: '',
                                  label: 'click_image_way_default',
                                ),
                                _Option(
                                  key: '1',
                                  label: 'click_image_way_preview',
                                ),
                                _Option(
                                  key: '2',
                                  label: 'click_image_way_compat',
                                ),
                                _Option(key: '3', label: 'click_image_way_off'),
                                _Option(
                                  key: '4',
                                  label: 'click_image_way_double',
                                ),
                              ],
                              currentValue:
                                  AppConfig.instance.clickImgWay ?? '',
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.clickImgWay = value;
                                setState(() {});
                              },
                            ),
                            // 21. previewImageByClick
                            _buildSwitchTile(
                              title: 'preview_image_by_click'.getString(
                                context,
                              ),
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
                              title: 'enable_optimize_render'.getString(
                                context,
                              ),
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
                              title: 'click_regional_config'.getString(context),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () {
                                unawaited(
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    constraints: const BoxConstraints(),
                                    builder: (context) =>
                                        const ClickActionConfigDialog(),
                                  ),
                                );
                              },
                            ),
                            // 24. disableReturnKey
                            _buildSwitchTile(
                              title: 'disable_return_key'.getString(context),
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
                              title: 'custom_page_key'.getString(context),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () {
                                unawaited(
                                  showModalBottomSheet(
                                    context: context,
                                    isScrollControlled: true,
                                    backgroundColor: Colors.transparent,
                                    constraints: const BoxConstraints(),
                                    builder: (context) => const PageKeyDialog(),
                                  ),
                                );
                              },
                            ),
                            // 26. expandTextMenu
                            _buildSwitchTile(
                              title: 'expand_text_menu'.getString(context),
                              value: AppConfig.instance.expandTextMenu,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.expandTextMenu = value;
                                setState(() {});
                              },
                            ),
                            // 质感视效与封面旋转（上游 12/25、12/31，默认开启，随备份恢复）
                            _buildSwitchTile(
                              title: 'quality_visual'.getString(context),
                              value: AppConfig.instance.qualityVisual,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.qualityVisual = value;
                                setState(() {});
                              },
                            ),
                            _buildSwitchTile(
                              title: 'cover_rotation'.getString(context),
                              value: AppConfig.instance.coverRotation,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.coverRotation = value;
                                setState(() {});
                              },
                            ),
                            _buildSwitchTile(
                              title: 'simulation_cancel_on_reverse'.getString(
                                context,
                              ),
                              value:
                                  AppConfig.instance.simulationCancelOnReverse,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.simulationCancelOnReverse =
                                    value;
                                setState(() {});
                              },
                            ),
                            // 应用辞典：直连开关与默认应用（对应上游 OtherConfigFragment）
                            _buildSwitchTile(
                              title: 'external_dict_direct_launch'.getString(
                                context,
                              ),
                              subtitle: 'external_dict_direct_launch_desc'
                                  .getString(context),
                              value:
                                  AppConfig.instance.externalDictDirectLaunch,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.externalDictDirectLaunch =
                                    value;
                                setState(() {});
                              },
                            ),
                            _buildTapTile(
                              title: 'external_dict_default_app'.getString(
                                context,
                              ),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () => _showExternalDictAppPicker(context),
                            ),
                            // 27. 文本选择菜单配置（浮动条分组/顺序）
                            _buildTapTile(
                              title: 'text_select_menu_config'.getString(
                                context,
                              ),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () {
                                unawaited(
                                  // 该面板自身是 Dialog（居中 + 固定 560 上限），
                                  // 用底部弹窗打开会让 sheet 铺满全屏、点外部关不掉
                                  showDialog<void>(
                                    context: context,
                                    builder: (context) =>
                                        const TextSelectMenuConfigDialog(),
                                  ),
                                );
                              },
                            ),
                            // 自定义阅读菜单（对应上游 MoreConfigDialog.kt:201
                            // → ReadBookActivity.showReaderMenuConfig()）
                            _buildTapTile(
                              title: 'reader_menu_config'.getString(context),
                              textColor: textColor,
                              accentColor: accentColor,
                              onTap: () {
                                unawaited(showReaderMenuConfigDialog(context));
                              },
                            ),
                            // 27. showReadTitleAddition
                            _buildSwitchTile(
                              title: 'show_read_title_addition'.getString(
                                context,
                              ),
                              value:
                                  AppConfig.instance.showReadTitleBarAddition,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.showReadTitleBarAddition =
                                    value;
                                setState(() {});
                              },
                            ),
                            // 28. showReadTitleChapterNameOnly
                            _buildSwitchTile(
                              title: 'show_read_title_chapter_name_only'
                                  .getString(context),
                              value: AppConfig
                                  .instance
                                  .showReadTitleChapterNameOnly,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig
                                        .instance
                                        .showReadTitleChapterNameOnly =
                                    value;
                                postEvent(EventBus.updateReadActionBar, true);
                                setState(() {});
                              },
                            ),
                            // 29. readBarStyleFollowPage
                            _buildSwitchTile(
                              title: 'read_bar_style_follow_page'.getString(
                                context,
                              ),
                              value: AppConfig.instance.readBarStyleFollowPage,
                              textColor: textColor,
                              accentColor: accentColor,
                              onChanged: (value) {
                                AppConfig.instance.readBarStyleFollowPage =
                                    value;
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

  /// 获取底部背景色（对应原项目 context.bottomBackground）
  Color _getBottomBackgroundColor() {
    return Color(AppConfig.instance.curBottomBackgroundColor);
  }

  /// 构建顶部标题栏
  Widget _buildHeader(Color textColor, Color accentColor) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
      child: Row(
        children: [
          Text(
            'other_settings_title'.getString(context),
            style: TextStyle(
              color: accentColor,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          IconButton(
            icon: Icon(Icons.visibility_outlined, color: textColor, size: 20),
            tooltip: 'read_style_preview'.getString(context),
            onPressed: () => showReadStylePreview(context),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.close, size: 16, color: accentColor),
            ),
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
    String? subtitle,
    required bool value,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<bool> onChanged,
    bool enabled = true,
  }) {
    return SwitchListTile(
      title: Text(
        title,
        style: TextStyle(
          color: enabled ? textColor : textColor.withValues(alpha: 0.4),
          fontSize: 14,
        ),
      ),
      subtitle: subtitle == null
          ? null
          : Text(
              subtitle,
              style: TextStyle(
                color: enabled ? textColor : textColor.withValues(alpha: 0.4),
                fontSize: 12,
              ),
            ),
      value: value,
      onChanged: enabled ? onChanged : null,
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
    final currentLabel =
        options
            .where((o) => o.key == currentValue)
            .map((o) => o.label.getString(context))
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
                color: textColor.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            )
          : null,
      trailing: Icon(Icons.chevron_right, color: accentColor),
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      onTap: onTap,
    );
  }

  /// 显示翻页触摸灵敏度对话框（对应原项目 pageTouchSlop Preference）
  /// 下拉书签阈值（对应原项目 PreferKey.pullBookmarkDistance 的输入对话框）
  ///
  /// 0 表示用默认值（touchSlop * 6），这一点必须在标题里写清，否则用户填 0
  /// 会以为阈值是 0 像素。
  Future<void> _showPullDistanceDialog(BuildContext context) async {
    var selectedValue = AppConfig.instance.pullBookmarkDistance;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('pull_bookmark_distance_dialog_title'.getString(context)),
        content: StatefulBuilder(
          builder: (ctx, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('$selectedValue'),
                Slider(
                  value: selectedValue.toDouble(),
                  max: 300,
                  divisions: 60,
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
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    AppConfig.instance.pullBookmarkDistance = selectedValue;
    if (mounted) setState(() {});
  }

  void _showPageTouchSlopDialog() {
    int selectedValue = AppConfig.instance.pageTouchSlop;
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('page_touch_slop_dialog_title'.getString(context)),
          content: StatefulBuilder(
            builder: (ctx, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(I18nFmt.currentValueWithDefault(selectedValue)),
                  const SizedBox(height: 8),
                  Slider(
                    value: selectedValue.toDouble(),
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
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                AppConfig.instance.pageTouchSlop = selectedValue;
                Navigator.pop(ctx);
                setState(() {});
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示正文边缘点击阈值对话框（对应上游 upPageTouchClick / PreferKey.n）
  ///
  /// 0 表示不收缩；范围 0-399 px。
  void _showPageTouchClickDialog() {
    int selectedValue = AppConfig.instance.pageTouchClick;
    unawaited(
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('page_touch_click_title'.getString(context)),
          content: StatefulBuilder(
            builder: (ctx, setDialogState) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('$selectedValue'),
                  const SizedBox(height: 8),
                  Slider(
                    value: selectedValue.toDouble(),
                    max: 399,
                    divisions: 399,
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
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                AppConfig.instance.pageTouchClick = selectedValue;
                Navigator.pop(ctx);
                setState(() {});
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示下拉选择对话框
  /// 当前标点挤压模式的显示名
  String _punctuationCompressLabel() {
    final key = switch (ReadBookConfig().punctuationCompress) {
      PunctuationCompressMode.none => 'punctuation_compress_none',
      PunctuationCompressMode.lineEnd => 'punctuation_compress_line_end',
      PunctuationCompressMode.adjacent => 'punctuation_compress_adjacent',
      PunctuationCompressMode.adjacentLineEnd =>
        'punctuation_compress_adjacent_line_end',
      PunctuationCompressMode.all => 'punctuation_compress_all',
    };
    return key.getString(context);
  }

  void _showListPreferenceDialog({
    required String title,
    required List<_Option> options,
    required String currentValue,
    required Color textColor,
    required Color accentColor,
    required ValueChanged<String> onChanged,
  }) {
    unawaited(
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
                    color: isSelected
                        ? accentColor
                        : textColor.withValues(alpha: 0.4),
                  ),
                  const SizedBox(width: 8),
                  Text(option.label.getString(context)),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Future<void> _showExternalDictAppPicker(BuildContext context) async {
    final apps = await ColorDictProtocol.availableApps();
    if (!mounted) return;
    final current = AppConfig.instance.externalDictApp;
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('external_dict_default_app')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioGroup<String>(
              groupValue: current,
              onChanged: (value) {
                if (value == null) return;
                AppConfig.instance.externalDictApp = value;
                Navigator.of(ctx).pop();
                setState(() {});
              },
              child: Column(
                children: [
                  RadioListTile<String>(
                    title: Text(AppI18n.t('external_dict_auto_default')),
                    value: '',
                  ),
                  for (final app in apps)
                    RadioListTile<String>(
                      title: Text(ColorDictProtocol.labelOf(app)),
                      value: ColorDictProtocol.settingFor(app),
                    ),
                ],
              ),
            ),
          ],
        ),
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
