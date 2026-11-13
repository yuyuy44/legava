import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/view_models/read_aloud.dart';
import 'package:legava/view_models/read_book.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/utils/color_utils.dart';

import 'read_aloud_config_dialog.dart';
import 'sleep_timer_dialog.dart';
import 'speak_engine_dialog.dart'; // SpeakEngineDialog / speakEngineSummary

import 'package:legava/ui/login/source_login_v2_dialog.dart';

/// 朗读对话框回调（对应原项目 ReadAloudDialog.CallBack）
class ReadAloudDialogCallBack {
  final VoidCallback? showMenuBar;
  final VoidCallback? openChapterList;
  final VoidCallback? onClickReadAloud;
  final VoidCallback? finish;

  const ReadAloudDialogCallBack({
    this.showMenuBar,
    this.openChapterList,
    this.onClickReadAloud,
    this.finish,
  });
}

/// 朗读对话框 - 对应原 Android 项目的 ReadAloudDialog.kt
///
/// 布局对应 dialog_read_aloud.xml：
/// 1. Row1: 上一章 | spacer | 上一句 | 播放 | 停止 | 下一句 | spacer | 下一章
/// 2. Row2: 定时icon(保存) | seekbar(max=180) | "X 分钟"text(选择器)
/// 3. Row3: 朗读语速 + 值 + spacer + 跟随系统Switch
///    Row3b: 语速减icon | seekbar(max=45) | 语速加icon
/// 4. Row4: 目录(60dp) | spacer(2) | 主菜单(60dp) | spacer(2) | 后台(60dp) | spacer(2) | 设置(60dp)
///
/// A#32/A#24: 支持可拖动悬浮窗、位置持久化、背景透明度、拖动开关等设置。
class ReadAloudDialog extends ConsumerStatefulWidget {
  final ReadAloudDialogCallBack? callBack;
  final VoidCallback? onDismiss;

  const ReadAloudDialog({super.key, this.callBack, this.onDismiss});

  /// 以可拖动悬浮窗形式显示（对应原项目 showReadAloudDialog）
  static void show(
    BuildContext context, {
    required ReadAloudDialogCallBack callBack,
  }) {
    final overlayState = Overlay.of(context);
    OverlayEntry? entry;
    entry = OverlayEntry(
      builder: (context) =>
          ReadAloudDialog(callBack: callBack, onDismiss: () => entry?.remove()),
    );
    overlayState.insert(entry);
  }

  @override
  ConsumerState<ReadAloudDialog> createState() => _ReadAloudDialogState();
}

class _ReadAloudDialogState extends ConsumerState<ReadAloudDialog> {
  late int _ttsSpeechRate;
  late int _ttsTimer;
  late bool _ttsFlowSys;

  /// 按章节定时的剩余章节数（对应原项目 BaseReadAloudService.chapterToStop）
  ///
  /// 与 [_ttsTimer] 互斥：>0 时定时行展示「还剩 N 章」且分钟滑块归零。
  int _chapterToStop = 0;

  /// 拖动状态（A#32）
  bool _dragging = false;
  Offset _position = Offset.zero;

  /// 浮动窗在屏幕上的位置（用于初始定位，单位：逻辑像素）
  /// 初始化时从 AppConfig 读取保存的位置（A#32 位置持久化）
  late Offset _savedPosition;

  late final List<void Function()> _disposeListeners;

  @override
  void initState() {
    super.initState();
    _ttsSpeechRate = AppConfig.instance.ttsSpeechRate;
    _ttsTimer = AppConfig.instance.ttsTimer;
    _ttsFlowSys = AppConfig.instance.ttsFlowSys;

    // A#32: 从 AppConfig 读取保存的拖动位置
    final x = AppConfig.instance.readAloudControlsX;
    final y = AppConfig.instance.readAloudControlsY;
    _savedPosition = Offset(x, y);
    _position = _savedPosition;

    _disposeListeners = [
      observeEvent(EventBus.aloudState, (_) {
        if (mounted) setState(() {});
      }),
      observeEvent(EventBus.readAloudDs, (minute) {
        if (mounted && minute is int) {
          setState(() => _ttsTimer = minute);
        }
      }),
      // 章节定时剩余数变化（对应原项目 observeEvent READ_ALOUD_CHAPTER_STOP）
      observeEvent(EventBus.readAloudChapterStop, (count) {
        if (mounted && count is int) {
          setState(() {
            _chapterToStop = count;
            // 章节定时生效时分钟滑块归零（对应原项目 upSeekTimer 的排序）
            if (count > 0) _ttsTimer = 0;
          });
        }
      }),
      // A#33: 登录过期自动重开登录页
      observeEvent(EventBus.readAloudLoginExpired, (ttsId) {
        if (mounted && ttsId is int) {
          _showLoginDialog(ttsId);
        }
      }),
    ];
  }

  /// 打开 HTTP TTS 登录对话框（A#33 登录过期自动重开登录页）
  ///
  /// 两个要点：
  /// 1. `sourceKey` 传 TTS 的数字 ID 字符串——登录 VM 对 httpTTS 类型执行
  ///    `int.tryParse(key)`，带前缀（'httpTTS:5'）会解析失败进入错误态；
  /// 2. `_closeDialog()` 会移除承载本对话框的 OverlayEntry，其 context 随即
  ///    失效。先捕获 Navigator 再用 `navigator.context` 弹窗，避免
  ///    "looking up a deactivated widget's ancestor"。
  void _showLoginDialog(int ttsId) {
    final navigator = Navigator.of(context);
    _closeDialog();
    unawaited(
      showDialog<void>(
        context: navigator.context,
        builder: (_) => SourceLoginV2Dialog(
          sourceKey: ttsId.toString(),
          sourceType: 'httpTTS',
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 首次构建时，根据保存的比例位置计算实际像素位置（A#32）
    if (_position == _savedPosition) {
      _applySavedPosition();
    }
  }

  /// 根据保存的比例位置计算实际像素偏移（A#32）
  void _applySavedPosition() {
    final x = _savedPosition.dx;
    final y = _savedPosition.dy;
    if (y >= 0) {
      // 已保存具体位置：按比例定位
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final size = MediaQuery.of(context).size;
        setState(() {
          _position = Offset(x * size.width, y * size.height);
        });
      });
    } else {
      // y < 0 表示底部默认位置，不做特殊处理（由 build 中的 alignment 决定）
    }
  }

  @override
  void dispose() {
    for (final cancel in _disposeListeners) {
      cancel();
    }
    super.dispose();
  }

  void _closeDialog() {
    widget.onDismiss?.call();
  }

  void _runCallback(VoidCallback? action) {
    if (action == null) return;
    _closeDialog();
    action();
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

  /// 应用透明度到背景色（A#24 背景透明度）
  Color _getBackgroundColorWithOpacity() {
    final bgColor = _getBottomBackgroundColor();
    final opacity = AppConfig.instance.readAloudControlsOpacity / 100.0;
    return ColorUtils.withAlpha(bgColor, opacity);
  }

  @override
  Widget build(BuildContext context) {
    // 仅订阅 isSpeaking 字段，避免 paragraphIndex 等高频字段变化导致整对话框重建
    final isPlaying = ref.watch(readAloudProvider.select((s) => s.isSpeaking));
    final speechRateEnabled = !_ttsFlowSys;
    // 对应原项目 upTtsSpeechRateText: ((value + 5) / 10f).toString()
    // Kotlin Float.toString() 在整数值时输出 "1.0" "2.0"，与 toStringAsFixed(1) 等价
    final speechRateValueText = ((_ttsSpeechRate + 5) / 10).toStringAsFixed(1);

    final bgColor = _getBackgroundColorWithOpacity();
    final isLight = !ColorUtils.isDarkColor(bgColor);
    // 对应原项目 getPrimaryTextColor(isLight): 浅色背景用 #DE000000 (87%黑)，深色背景用 #FFFFFFFF (纯白)
    // 注意: 不使用 Colors.white70，原项目 md_dark_primary_text 为纯白
    final textColor = ColorUtils.getPrimaryTextColor(isLight);
    // 对应原项目 Kotlin: 所有图标 setColorFilter(textColor) 使用全不透明 textColor，无 alpha 衰减
    final iconColor = textColor;

    final isDragEnabled = AppConfig.instance.readAloudControlsDrag;

    // A#24: 读 aloud 浮动控件尺寸设置
    final controlsSize = AppConfig.instance.readAloudControlsSize.toDouble();
    final controlsWidth = AppConfig.instance.readAloudControlsWidth.toDouble();
    final barHeight = (controlsSize / 6).roundToDouble().clamp(
      8.0,
      double.infinity,
    );
    final barRadius = barHeight / 2;
    final mediaIconSize = (controlsSize * 0.625).clamp(
      24.0,
      45.0,
    ); // 30@48 ~ 45@72

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // 点击弹窗外部区域关闭弹窗（对应原项目 BaseDialogFragment 的外部点击关闭）
          Positioned.fill(
            child: GestureDetector(
              onTap: _closeDialog,
              behavior: HitTestBehavior.translucent,
              child: const SizedBox.expand(),
            ),
          ),
          // 浮动控件悬浮窗（A#32 可拖动、位置持久化）
          Positioned(
            left: _position.dx,
            top: _position.dy,
            child: GestureDetector(
              onPanStart: isDragEnabled
                  ? (details) {
                      setState(() {
                        _dragging = true;
                      });
                    }
                  : null,
              onPanUpdate: isDragEnabled
                  ? (details) {
                      setState(() {
                        // 钳制在屏幕内：越界后浮动条会部分/完全脱离屏幕，
                        // 用户点不到就无法拖回（A#32 修复）
                        final size = MediaQuery.of(context).size;
                        final barSize = Size(
                          controlsWidth,
                          barHeight + 32, // 含内边距的近似高度
                        );
                        final next = _position + details.delta;
                        _position = Offset(
                          next.dx.clamp(
                            0.0,
                            (size.width - barSize.width).clamp(0.0, size.width),
                          ),
                          next.dy.clamp(
                            0.0,
                            (size.height - barSize.height).clamp(
                              0.0,
                              size.height,
                            ),
                          ),
                        );
                      });
                    }
                  : null,
              onPanEnd: isDragEnabled
                  ? (details) {
                      final wasDragging = _dragging;
                      setState(() {
                        _dragging = false;
                      });
                      // A#32: 仅在真正拖动过后保存位置（按屏幕比例）
                      if (wasDragging) {
                        final size = MediaQuery.of(context).size;
                        if (size.width > 0 && size.height > 0) {
                          // 保存前再次钳制比例到 [0,1]，防止异常值把控件
                          // 永久放到屏幕外
                          final ratioX = (_position.dx / size.width).clamp(
                            0.0,
                            1.0,
                          );
                          final ratioY = (_position.dy / size.height).clamp(
                            0.0,
                            1.0,
                          );
                          AppConfig.instance.readAloudControlsX = ratioX;
                          AppConfig.instance.readAloudControlsY = ratioY;
                        }
                      }
                    }
                  : null,
              child: _buildFloatingBar(
                context,
                textColor,
                iconColor,
                isPlaying,
                speechRateEnabled,
                speechRateValueText,
                isDragEnabled,
                barHeight: barHeight,
                barRadius: barRadius,
                mediaIconSize: mediaIconSize,
                controlsWidth: controlsWidth,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建浮动控件条（原 Dialog 内容，现作为可拖动的卡片）
  Widget _buildFloatingBar(
    BuildContext context,
    Color textColor,
    Color iconColor,
    bool isPlaying,
    bool speechRateEnabled,
    String speechRateValueText,
    bool isDragEnabled, {
    required double barHeight,
    required double barRadius,
    required double mediaIconSize,
    required double controlsWidth,
  }) {
    final bgColor = _getBackgroundColorWithOpacity();
    return Material(
      elevation: 8,
      color: bgColor,
      borderRadius: BorderRadius.circular(barRadius),
      child: SafeArea(
        top: false,
        child: Padding(
          // 对应原项目 paddingLeft/Right=16dp, paddingTop/Bottom=6dp
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ========== Row 0: 引擎行（A#29：面板内查看并快捷切换引擎）==========
              _buildEngineRow(textColor, iconColor),
              // ========== Row 1: 章节导航 + 媒体控制（单行） ==========
              _buildChapterAndMediaRow(
                textColor,
                isPlaying,
                mediaIconSize: mediaIconSize,
                barHeight: barHeight,
              ),
              // ========== Row 2: 定时器行 ==========
              _buildTimerRow(textColor, iconColor),
              // ========== Row 3: 语速区域（标签行 + 滑块行） ==========
              _buildSpeechRateSection(
                textColor,
                iconColor,
                speechRateEnabled,
                speechRateValueText,
              ),
              // ========== Row 4: 底部按钮 60dp + weight-2 spacer ==========
              _buildBottomButtons(
                iconColor,
                textColor,
                buttonWidth: controlsWidth / 6,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Row 0: 引擎行（对应上游朗读面板顶部引擎行）
  ///
  /// 显示当前 TTS 引擎摘要，点击直接打开引擎选择对话框；
  /// 此前切换引擎只能先进「设置」再进配置页，朗读中改引擎要多步操作。
  Widget _buildEngineRow(Color textColor, Color iconColor) {
    final summary = speakEngineSummary();
    return InkWell(
      onTap: () {
        unawaited(
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
            builder: (_) => const SpeakEngineDialog(),
          ).then((_) {
            // 返回后刷新摘要（引擎可能已切换）
            if (mounted) setState(() {});
          }),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.record_voice_over, size: 16, color: iconColor),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                summary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: textColor),
              ),
            ),
            Icon(Icons.unfold_more, size: 14, color: iconColor),
          ],
        ),
      ),
    );
  }

  /// Row 1: 章节导航 + 媒体控制（单行）
  /// 对应原项目 LinearLayout(horizontal, gravity=center)
  Widget _buildChapterAndMediaRow(
    Color textColor,
    bool isPlaying, {
    required double mediaIconSize,
    required double barHeight,
  }) {
    // barHeight 参与实际高度（A#24 修复：此前仅用于圆角，
    // 「尺寸」设置不改变浮动条高度）
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: barHeight),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 上一章（对应 tv_pre，14sp，padding 10/10，margin 10/10）
          TextButton(
            onPressed: () async {
              await ref
                  .read(readBookProvider.notifier)
                  .moveToPrevChapter(true, toLast: false);
            },
            style: TextButton.styleFrom(
              foregroundColor: textColor,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              minimumSize: const Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'previous_chapter'.getString(context),
              style: const TextStyle(fontSize: 14),
            ),
          ),
          // spacer weight=1（对应 View weight=1）
          const Expanded(child: SizedBox(height: 1)),
          // 上一句（对应 iv_play_prev 30x30）
          _buildMediaIconButton(
            icon: Icons.skip_previous,
            tooltip: 'prev_sentence'.getString(context),
            textColor: textColor,
            iconSize: mediaIconSize,
            onPressed: () =>
                ref.read(readAloudProvider.notifier).prevParagraph(),
          ),
          // 播放/暂停（对应 iv_play_pause 30x30）
          _buildMediaIconButton(
            icon: isPlaying ? Icons.pause : Icons.play_arrow,
            tooltip: isPlaying
                ? 'pause'.getString(context)
                : 'audio_play'.getString(context),
            textColor: textColor,
            iconSize: mediaIconSize,
            onPressed: () {
              final cb = widget.callBack?.onClickReadAloud;
              if (cb != null) {
                cb();
                if (mounted) setState(() {});
              } else if (isPlaying) {
                unawaited(ref.read(readAloudProvider.notifier).pause());
              } else {
                unawaited(ref.read(readAloudProvider.notifier).resume());
              }
            },
          ),
          // 停止（对应 iv_stop 30x30）
          _buildMediaIconButton(
            icon: Icons.stop,
            tooltip: 'stop'.getString(context),
            textColor: textColor,
            iconSize: mediaIconSize,
            onPressed: () async {
              final navigator = Navigator.of(context);
              await ref.read(readAloudProvider.notifier).stop();
              navigator.pop();
            },
          ),
          // 下一句（对应 iv_play_next 30x30）
          _buildMediaIconButton(
            icon: Icons.skip_next,
            tooltip: 'next_sentence'.getString(context),
            textColor: textColor,
            iconSize: mediaIconSize,
            onPressed: () =>
                ref.read(readAloudProvider.notifier).nextParagraph(),
          ),
          // spacer weight=1
          const Expanded(child: SizedBox(height: 1)),
          // 下一章（对应 tv_next）
          TextButton(
            onPressed: () async {
              await ref.read(readBookProvider.notifier).moveToNextChapter(true);
            },
            style: TextButton.styleFrom(
              foregroundColor: textColor,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              minimumSize: const Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'next_chapter'.getString(context),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  /// 媒体图标按钮（对应原项目 ImageView 30dp + marginLeft/Right 8dp）
  Widget _buildMediaIconButton({
    required IconData icon,
    required String tooltip,
    required Color textColor,
    required double iconSize,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        icon: Icon(icon, color: textColor),
        iconSize: iconSize,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        constraints: BoxConstraints(minWidth: iconSize, minHeight: iconSize),
        onPressed: onPressed,
      ),
    );
  }

  /// Row 2: 定时器行
  /// 对应原项目 LinearLayout(horizontal, gravity=center, padding=6dp)
  /// - iv_timer (30x30, ic_time_add_24dp, tooltip=定时): 保存当前 seekbar 值为定时（toast 提示）
  /// - seek_timer (weight=1, max=180): 拖动改变定时值
  /// - tv_timer ("%d 分钟"): 点击弹出预设时间选择器
  Widget _buildTimerRow(Color textColor, Color iconColor) {
    return Padding(
      // 对应原项目 padding=6dp
      padding: const EdgeInsets.all(6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // iv_timer 30x30 (ic_time_add_24dp) - 保存设定时间（对应原项目 ivTimer.setOnClickListener）
          IconButton(
            // 对应原项目 ic_time_add_24dp（时钟+加号）
            icon: Icon(Icons.add_alarm, color: iconColor),
            iconSize: 30,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            tooltip: 'set_timer'.getString(context),
            onPressed: () {
              AppConfig.instance.ttsTimer = _ttsTimer;
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('save_timer_success'.getString(context)),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
          // seek_timer weight=1, max=180（原项目 SeekBar 连续，无 divisions）
          Expanded(
            child: Slider(
              // 章节定时生效时滑块归零（对应原项目 upSeekTimer：
              // chapterToStop > 0 -> 0，两者互斥）
              value: (_chapterToStop > 0 ? 0 : _ttsTimer).toDouble().clamp(
                0,
                180,
              ),
              max: 180,
              // 对应原项目 SeekBar 连续滑动，无 divisions
              onChanged: (value) {
                final minute = value.toInt();
                setState(() => _ttsTimer = minute);
              },
              onChangeEnd: (value) {
                final minute = value.toInt();
                AppConfig.instance.ttsTimer = minute;
                ref.read(readAloudProvider.notifier).setTimer(minute);
                postEvent(EventBus.readAloudDs, minute);
              },
            ),
          ),
          // tv_timer "X 分钟" / "还剩 N 章" - 点击弹出定时选择器
          GestureDetector(
            onTap: _showTimerSelector,
            child: Text(_timerText(), style: TextStyle(color: textColor)),
          ),
        ],
      ),
    );
  }

  /// 定时行文本（对应原项目 upStopText）
  ///
  /// 优先级：章节定时 > 分钟定时 > 未设置。
  String _timerText() {
    if (_chapterToStop > 0) {
      return AppI18n.tFormat('sleep_timer_chapters', [_chapterToStop]);
    }
    if (_ttsTimer > 0) {
      return AppI18n.tFormat('timer_m', [_ttsTimer]);
    }
    return 'set_timer'.getString(context);
  }

  /// Row 3: 语速区域
  /// 对应原项目 LinearLayout(vertical)
  ///   - LinearLayout(horizontal, padding=8): 朗读语速 | 值 | spacer(weight=1) | Switch跟随系统
  ///   - LinearLayout(horizontal, center, paddingLeft/Right=6): 减icon(30x30) | seekbar(max=45) | 加icon(30x30)
  Widget _buildSpeechRateSection(
    Color textColor,
    Color iconColor,
    bool speechRateEnabled,
    String speechRateValueText,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Sub-row 3a: 朗读语速 + 值 + spacer + Switch跟随系统
        Padding(
          // 对应原项目 padding=8dp
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Text(
                'read_aloud_speed'.getString(context),
                style: TextStyle(color: textColor, fontSize: 14),
              ),
              // 对应原项目 tvTtsSpeedValue.visible(enabled)
              // 跟随系统开启时隐藏语速值（原项目 upTtsSpeechRateEnabled）
              if (speechRateEnabled) ...[
                // 对应原项目 paddingHorizontal=3dp
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Text(
                    speechRateValueText,
                    style: TextStyle(color: textColor, fontSize: 14),
                  ),
                ),
              ],
              const Spacer(),
              // 对应原项目 ThemeSwitch "跟随系统"
              Text(
                'flow_sys'.getString(context),
                style: TextStyle(color: textColor, fontSize: 14),
              ),
              Switch(
                value: _ttsFlowSys,
                onChanged: (value) {
                  setState(() {
                    _ttsFlowSys = value;
                    AppConfig.instance.ttsFlowSys = value;
                  });
                  unawaited(
                    ref.read(readAloudProvider.notifier).upTtsSpeechRate(),
                  );
                },
              ),
            ],
          ),
        ),
        // Sub-row 3b: 减icon | seekbar(max=45) | 加icon
        Padding(
          // 对应原项目 paddingLeft/Right=6dp
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // iv_tts_speech_reduce 30x30 - tooltip "语速减"
              IconButton(
                icon: Icon(Icons.remove, color: iconColor),
                iconSize: 30,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                tooltip: 'tts_speech_reduce'.getString(context),
                onPressed: speechRateEnabled && _ttsSpeechRate > 0
                    ? () => _changeSpeechRate(_ttsSpeechRate - 1, save: true)
                    : null,
              ),
              // seek_tts_speechRate weight=1, max=45（原项目 SeekBar 连续，无 divisions）
              Expanded(
                child: Slider(
                  value: _ttsSpeechRate.toDouble().clamp(0, 45),
                  max: 45,
                  // 对应原项目 SeekBar 连续滑动，无 divisions
                  // 对应原项目 onStopTrackingTouch 保存：onChanged 仅更新文本，onChangeEnd 保存
                  onChanged: speechRateEnabled
                      ? (v) => _changeSpeechRate(v.toInt(), save: false)
                      : null,
                  onChangeEnd: speechRateEnabled
                      ? (v) => _changeSpeechRate(v.toInt(), save: true)
                      : null,
                ),
              ),
              // iv_tts_speech_add 30x30 - tooltip "语速加"
              IconButton(
                icon: Icon(Icons.add, color: iconColor),
                iconSize: 30,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                tooltip: 'tts_speech_add'.getString(context),
                onPressed: speechRateEnabled && _ttsSpeechRate < 45
                    ? () => _changeSpeechRate(_ttsSpeechRate + 1, save: true)
                    : null,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Row 4: 底部按钮行
  /// 对应原项目 LinearLayout(horizontal, marginTop=8dp)
  /// - 目录(60dp) | spacer(weight=2) | 主菜单(60dp) | spacer(weight=2) | 后台(60dp) | spacer(weight=2) | 设置(60dp)
  Widget _buildBottomButtons(
    Color iconColor,
    Color textColor, {
    required double buttonWidth,
  }) {
    return Padding(
      // 对应原项目 marginTop=8dp
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          SizedBox(
            width: buttonWidth,
            child: _BottomButton(
              icon: Icons.toc,
              label: 'chapter_list'.getString(context),
              iconColor: iconColor,
              textColor: textColor,
              onPressed: widget.callBack?.openChapterList == null
                  ? null
                  : () => _runCallback(widget.callBack!.openChapterList),
            ),
          ),
          const Spacer(flex: 2),
          SizedBox(
            width: buttonWidth,
            child: _BottomButton(
              icon: Icons.menu,
              label: 'main_menu'.getString(context),
              iconColor: iconColor,
              textColor: textColor,
              onPressed: widget.callBack?.showMenuBar == null
                  ? null
                  : () => _runCallback(widget.callBack!.showMenuBar),
            ),
          ),
          const Spacer(flex: 2),
          SizedBox(
            width: buttonWidth,
            child: _BottomButton(
              icon: Icons.visibility_off,
              label: 'to_backstage'.getString(context),
              iconColor: iconColor,
              textColor: textColor,
              onPressed: widget.callBack?.finish == null
                  ? _closeDialog
                  : () => _runCallback(widget.callBack!.finish),
            ),
          ),
          const Spacer(flex: 2),
          SizedBox(
            width: buttonWidth,
            child: _BottomButton(
              icon: Icons.settings,
              label: 'setting'.getString(context),
              iconColor: iconColor,
              textColor: textColor,
              onPressed: () {
                // 对应原项目 Kotlin llSetting.setOnClickListener:
                // ReadAloudConfigDialog().show(childFragmentManager, "readAloudConfigDialog")
                // 原项目使用 childFragmentManager，父对话框保持打开
                unawaited(
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    backgroundColor: Colors.transparent,
                    builder: (_) => const ReadAloudConfigDialog(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// 修改语速
  /// [save] 为 true 时保存到 AppConfig（对应原项目 onStopTrackingTouch 保存）
  /// [save] 为 false 时仅更新 UI（对应原项目 onProgressChanged 仅更新文本）
  void _changeSpeechRate(int value, {required bool save}) {
    setState(() => _ttsSpeechRate = value);
    if (save) {
      AppConfig.instance.ttsSpeechRate = value;
      unawaited(ref.read(readAloudProvider.notifier).upTtsSpeechRate());
    }
  }

  Future<void> _showTimerSelector() async {
    // 对应原项目 tvTimer 点击 -> SleepTimerDialog.newInstance(timeMinute, chapterToStop)
    // 分钟与章节定时互斥，两者当前只有一个非零。
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => SleepTimerDialog(
        minute: _ttsTimer,
        chapter: _chapterToStop,
        onMinute: (minute) {
          AppConfig.instance.ttsTimer = minute;
          ref.read(readAloudProvider.notifier).setTimer(minute);
          postEvent(EventBus.readAloudDs, minute);
        },
        onChapter: (chapter) {
          ref.read(readAloudProvider.notifier).setChapterStop(chapter);
        },
      ),
    );
    if (!mounted) return;
    // 定时运行中会通过 readAloudDs / readAloudChapterStop 事件回传最新值；
    // 未运行（不会产生事件）时读回服务当前值，保证状态一致。
    setState(() {});
  }
}

/// 底部垂直图标+文字按钮，固定 60dp 宽，对应原项目 LinearLayout(vertical, width=60dp)
class _BottomButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;
  final Color textColor;
  final VoidCallback? onPressed;

  const _BottomButton({
    required this.icon,
    required this.label,
    required this.iconColor,
    required this.textColor,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: Icon(icon, color: iconColor),
          iconSize: 24,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          onPressed: onPressed,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(color: textColor, fontSize: 12),
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}
