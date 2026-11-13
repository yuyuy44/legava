import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/view_models/read_aloud.dart';
import 'package:legava/utils/color_utils.dart';

import 'draggable_sheet.dart';
import 'read_style_dialog.dart';

/// 自动阅读对话框回调（对应原项目 AutoReadDialog.CallBack）
class AutoReadDialogCallBack {
  final VoidCallback? showMenuBar;
  final VoidCallback? openChapterList;
  final VoidCallback? autoPageStop;

  const AutoReadDialogCallBack({
    this.showMenuBar,
    this.openChapterList,
    this.autoPageStop,
  });
}

/// 自动阅读对话框 - 对应原 Android 项目的 AutoReadDialog.kt / dialog_auto_read.xml
///
/// 布局结构:
/// - 速度行: "自动翻页速度" + "{speed}s"
/// - SeekBar: min=1, max=120
/// - 4 个底部按钮 (50dp×50dp, 水平排列): 目录 / 主菜单 / 停止 / 设置
class AutoReadDialog extends ConsumerStatefulWidget {
  final AutoReadDialogCallBack? callBack;

  const AutoReadDialog({super.key, this.callBack});

  @override
  ConsumerState<AutoReadDialog> createState() => _AutoReadDialogState();
}

class _AutoReadDialogState extends ConsumerState<AutoReadDialog> {
  late int _autoReadSpeed;

  @override
  void initState() {
    super.initState();
    // 对应原项目 initData(): val speed = if (ReadBookConfig.autoReadSpeed < 1) 1 else ReadBookConfig.autoReadSpeed
    final speed = ReadBookConfig.instance.autoReadSpeed;
    _autoReadSpeed = speed < 1 ? 1 : speed;
  }

  @override
  Widget build(BuildContext context) {
    // 对齐原项目 onFragmentCreated:
    //   val bg = requireContext().bottomBackground
    //   val isLight = ColorUtils.isColorLight(bg)
    //   val textColor = requireContext().getPrimaryTextColor(isLight)
    final bgColor = _getBottomBackgroundColor();
    final isLight = !ColorUtils.isDarkColor(bgColor);
    final textColor = ColorUtils.getPrimaryTextColor(isLight);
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
              // 下限需容纳「速度行 + 滑块 + 50px 按钮行」（约 170px），
              // 否则向下拖到底时内容被压爆，报 overflow。
              minHeight: 200,
              child: Padding(
                // 对应原项目 dialog_auto_read.xml: paddingLeft/Right=16dp, paddingTop/Bottom=6dp
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                child: Column(
                  children: [
                    // ==================== 顶部: 速度行 + SeekBar ====================
                    // 对应原项目 ll_tts_SpeechRate (vertical LinearLayout)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // 速度行 (对应原项目 ll_tts_SpeechRate, padding=8dp)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              // 对应原项目 tv_read_speed_title: text="自动翻页速度" textSize=14sp
                              Text(
                                'auto_page_speed'.getString(context),
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 14,
                                ),
                              ),
                              const Spacer(),
                              // 对应原项目 tv_read_speed: text=String.format("%ds", speed)
                              Text(
                                '${_autoReadSpeed}s',
                                style: TextStyle(
                                  color: textColor,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // SeekBar (对应原项目 seek_auto_read, marginStart/End=15dp, min=1, max=120)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          child: Slider(
                            value: _autoReadSpeed.toDouble().clamp(1, 120),
                            min: 1,
                            max: 120,
                            divisions: 119,
                            label: '$_autoReadSpeed',
                            activeColor: accentColor,
                            onChanged: (value) {
                              // 对应原项目 onProgressChanged:
                              //   val speed = if (progress < 1) 1 else progress
                              //   binding.tvReadSpeed.text = String.format("%ds", speed)
                              setState(() {
                                _autoReadSpeed = value.toInt() < 1
                                    ? 1
                                    : value.toInt();
                              });
                            },
                            onChangeEnd: (value) {
                              // 对应原项目 onStopTrackingTouch:
                              //   ReadBookConfig.autoReadSpeed = ...
                              //   upTtsSpeechRate()
                              ReadBookConfig.instance.autoReadSpeed =
                                  _autoReadSpeed;
                              _upTtsSpeechRate();
                            },
                          ),
                        ),
                      ],
                    ),
                    // ==================== 底部: 4 个按钮 (对应原项目 LinearLayout height=50dp marginTop=8dp) ====================
                    const Spacer(),
                    SizedBox(
                      height: 50,
                      child: Row(
                        children: [
                          // 目录按钮 (对应原项目 ll_catalog)
                          _buildActionButton(
                            icon: Icons.toc,
                            label: 'chapter_list'.getString(context),
                            textColor: textColor,
                            onTap: () {
                              // 对应原项目: callBack?.openChapterList() (无 dismiss)
                              widget.callBack?.openChapterList?.call();
                            },
                          ),
                          const Spacer(flex: 2),
                          // 主菜单按钮 (对应原项目 ll_main_menu)
                          _buildActionButton(
                            icon: Icons.menu,
                            label: 'main_menu'.getString(context),
                            textColor: textColor,
                            onTap: () {
                              // 对应原项目: callBack?.showMenuBar(); dismissAllowingStateLoss()
                              widget.callBack?.showMenuBar?.call();
                              Navigator.pop(context);
                            },
                          ),
                          const Spacer(flex: 2),
                          // 停止按钮 (对应原项目 ll_auto_page_stop)
                          _buildActionButton(
                            icon: Icons.stop,
                            label: 'stop'.getString(context),
                            textColor: textColor,
                            onTap: () {
                              // 对应原项目: callBack?.autoPageStop(); post { dismissAllowingStateLoss() }
                              widget.callBack?.autoPageStop?.call();
                              Navigator.pop(context);
                            },
                          ),
                          const Spacer(flex: 2),
                          // 设置按钮 (对应原项目 ll_setting)
                          _buildActionButton(
                            icon: Icons.settings,
                            label: 'setting'.getString(context),
                            textColor: textColor,
                            onTap: _openReadStyleDialog,
                          ),
                        ],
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

  /// 获取底部背景色（对应原项目 requireContext().bottomBackground）
  Color _getBottomBackgroundColor() {
    final isNight = AppConfig.instance.isNightTheme;
    if (isNight) {
      return Color(AppConfig.instance.colorBottomBackgroundNight);
    } else {
      return Color(AppConfig.instance.colorBottomBackground);
    }
  }

  /// 构建底部按钮 (对应原项目 ll_catalog/ll_main_menu/ll_auto_page_stop/ll_setting)
  /// 每个按钮 50dp×50dp, 垂直布局: icon + label
  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: 50,
        height: 50,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: textColor, size: 24),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(color: textColor, fontSize: 12),
              maxLines: 1,
            ),
          ],
        ),
      ),
    );
  }

  /// 同步 TTS 语速（对应原项目 upTtsSpeechRate）
  ///
  /// 原项目逻辑：ReadAloud.upTtsSpeechRate(context)
  /// 如果正在朗读则暂停再恢复
  void _upTtsSpeechRate() {
    unawaited(ref.read(readAloudProvider.notifier).upTtsSpeechRate());
  }

  /// 打开翻页动画配置（对应原项目 llSetting -> showPageAnimConfig）
  void _openReadStyleDialog() {
    unawaited(
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => const ReadStyleDialog(),
      ),
    );
  }
}
