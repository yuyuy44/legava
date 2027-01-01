import 'dart:async';
import 'dart:math' as math;
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:go_router/go_router.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/models/reader_menu_config.dart';
import 'package:legava/helpers/ui/display_safety.dart'; // DisplaySafety（异形屏安全区）
import 'package:legava/helpers/config/read_book_config.dart';

import 'config/reader_menu_config_dialog.dart'; // 阅读器全部功能配置

import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/ui/widget/popup_action.dart';
import 'package:legava/utils/color_utils.dart';
import 'package:screen_brightness/screen_brightness.dart';

/// 阅读菜单 - 的 ReadMenu.kt
///
/// 包括：顶部工具栏、亮度调节、底部控制栏（字体调节、章节导航、功能按钮）
class ReadMenu extends StatefulWidget {
  final String? bookName;
  final String? chapterName;
  final String? chapterUrl;
  final String? sourceName;
  final bool isLocalBook;
  final VoidCallback? onClose;
  final VoidCallback? onDismiss;
  final VoidCallback? onSourceAction;
  final VoidCallback? onSourceLogin;
  final VoidCallback? onSourceEdit;
  final VoidCallback? onSourceDisable;
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;

  /// 按页模式：跳转到指定页（ReadBook.skipToPage）
  final ValueChanged<int>? onSkipToPage;

  /// 按章节模式：跳转到指定章节（callBack.skipToChapter）
  final ValueChanged<int>? onSkipToChapter;

  /// 当前章节内的总页数（按页模式使用）
  final int pageSize;

  /// 当前章节内的页码索引（按页模式使用，从0开始）
  final int currentPageIndex;

  /// 模拟章节总数（ReadBook.simulatedChapterSize）
  final int simulatedChapterSize;

  /// 当前章节索引（从0开始）
  final int currentChapterIndex;
  final VoidCallback? onCatalog;
  final VoidCallback? onReadAloud;
  final VoidCallback? onInterfaceSettings;
  final VoidCallback? onMoreSettings;
  final VoidCallback? onSearchContent;
  final VoidCallback? onAutoPage;
  final VoidCallback? onReplaceRule;
  final VoidCallback? onReplaceRuleToggle;
  final bool isReplaceRuleEnabled;
  final VoidCallback? onNightMode;
  final VoidCallback? onBookInfo;
  final bool isAutoPaging;
  final VoidCallback? onReadAloudLongPress;
  final bool hasVipChapter;

  /// 书源是否有loginUrl（!ReadBook.bookSource?.loginUrl.isNullOrEmpty()）
  final bool hasLoginUrl;
  final VoidCallback? onChapterPay;
  final VoidCallback? onChapterNameTap;

  /// 换源回调 - ReadBookActivity.onCompatOptionsItemSelected menu_change_source
  final VoidCallback? onChangeSource;

  /// 章节换源回调 - ReadBookActivity.onCompatOptionsItemSelected menu_chapter_change_source
  final VoidCallback? onChangeChapterSource;

  /// 重新导入本书书源 - 对应menu_reimport_source
  final VoidCallback? onReimportSource;

  // ========== OptionsMenu 回调 - book_read.xml 菜单项 ==========
  /// 刷新当前章节 - menu_refresh / menu_refresh_dur
  final VoidCallback? onRefreshCurrent;

  /// 刷新后续章节 - menu_refresh_after
  final VoidCallback? onRefreshAfter;

  /// 刷新全部 - menu_refresh_all
  final VoidCallback? onRefreshAll;

  /// 刷新全部数据（重取前后预加载章节的正文与图片资源）
  /// - menu_refresh_resources / showRefreshMenu 的 "resources" 项
  final VoidCallback? onRefreshResources;

  /// 添加书签 - menu_add_bookmark
  final VoidCallback? onAddBookmark;

  /// 编辑内容 - menu_edit_content
  final VoidCallback? onEditContent;

  /// 翻页动画 - menu_page_anim
  final VoidCallback? onPageAnim;

  /// 替换规则开关 - menu_enable_replace
  final VoidCallback? onToggleReplaceRule;

  /// 重新分段 - menu_re_segment
  final VoidCallback? onReSegment;

  /// 更新目录 - menu_update_toc
  final VoidCallback? onUpdateToc;

  /// 生效替换 - menu_effective_replaces
  final VoidCallback? onEffectiveReplaces;

  /// 按书籍手动选择替换规则 - menu_manual_replace_rule
  final VoidCallback? onManualReplaceRules;

  /// 浏览器打开 - ReadMenu 章节名点击
  final VoidCallback? onOpenInBrowser;

  /// 繁简转换 - ChineseConverter
  final VoidCallback? onChineseConvert;

  /// 复制URL - ReadMenu 章节URL长按
  final VoidCallback? onCopyUrl;

  /// 下载 - menu_download
  final VoidCallback? onDownload;

  /// 模拟阅读 - menu_simulated_reading
  final VoidCallback? onSimulatedReading;

  /// 编码设置 - menu_set_charset（本地书籍）
  final VoidCallback? onSetCharset;

  /// 倒序内容 - menu_reverse_content
  final VoidCallback? onReverseContent;

  /// 删除ruby标签 - menu_del_ruby_tag
  final VoidCallback? onDelRubyTag;

  /// 删除h标签 - menu_del_h_tag
  final VoidCallback? onDelHTag;

  /// 获取进度 - menu_get_progress
  final VoidCallback? onGetProgress;

  /// 覆盖进度 - menu_cover_progress
  final VoidCallback? onCoverProgress;

  /// 移除重复标题 - menu_same_title_removed
  final VoidCallback? onSameTitleRemoved;

  /// 图片样式 - menu_image_style
  final VoidCallback? onImageStyle;

  /// 目录正则 - menu_toc_regex（本地TXT书籍）
  final VoidCallback? onTocRegex;

  /// 日志 - menu_log
  final VoidCallback? onLog;

  /// 帮助 - menu_help
  final VoidCallback? onHelp;

  /// 打开书籍备忘录（ll_memo → callBack.showBookMemo）
  ///
  /// 仅在「显示备忘入口」开关打开时渲染该按钮（
  /// `binding.llMemo.isVisible = getPrefBoolean(showBookMemo, false)`）。
  final VoidCallback? onBookMemo;

  /// 书源自定义按钮（对应ReadMenu.tvCustomBtn：仅在
  /// BookSource.customButton 为 true 时显示，点击/长按都交给书源回调）
  final bool hasCustomButton;
  final VoidCallback? onCustomButton;
  final VoidCallback? onCustomButtonLongPress;

  /// 是否为本地TXT书籍（menu_group_text 可见性）
  final bool isLocalTxt;

  /// 是否为EPUB书籍（menu_group_epub 可见性）
  final bool isEpub;

  /// 是否启用替换规则（menu_enable_replace checked 状态）
  final bool isReplaceRuleChecked;

  /// 是否启用重新分段（menu_re_segment checked 状态）
  final bool isReSegmentChecked;

  /// 是否删除ruby标签（menu_del_ruby_tag checked 状态）
  final bool isDelRubyTagChecked;

  /// 是否删除h标签（menu_del_h_tag checked 状态）
  final bool isDelHTagChecked;

  /// 是否移除重复标题（menu_same_title_removed checked 状态）
  final bool isSameTitleRemovedChecked;

  /// 是否在书架中且WebDAV可用（menu_get_progress/cover_progress 可见性）
  final bool canSyncProgress;

  const ReadMenu({
    super.key,
    this.bookName,
    this.chapterName,
    this.chapterUrl,
    this.sourceName,
    this.isLocalBook = false,
    this.onClose,
    this.onDismiss,
    this.onSourceAction,
    this.onSourceLogin,
    this.onSourceEdit,
    this.onSourceDisable,
    this.onPreviousChapter,
    this.onNextChapter,
    this.onSkipToPage,
    this.onSkipToChapter,
    this.pageSize = 1,
    this.currentPageIndex = 0,
    this.simulatedChapterSize = 1,
    this.currentChapterIndex = 0,
    this.onCatalog,
    this.onReadAloud,
    this.onInterfaceSettings,
    this.onMoreSettings,
    this.onSearchContent,
    this.onAutoPage,
    this.onReplaceRule,
    this.onReplaceRuleToggle,
    this.isReplaceRuleEnabled = false,
    this.onNightMode,
    this.onBookInfo,
    this.isAutoPaging = false,
    this.onReadAloudLongPress,
    this.hasVipChapter = false,
    this.hasLoginUrl = false,
    this.onChapterPay,
    this.onChapterNameTap,
    this.onChangeSource,
    this.onReimportSource,
    this.onChangeChapterSource,
    this.onRefreshCurrent,
    this.onRefreshAfter,
    this.onRefreshAll,
    this.onRefreshResources,
    this.onAddBookmark,
    this.onEditContent,
    this.onPageAnim,
    this.onToggleReplaceRule,
    this.onReSegment,
    this.onUpdateToc,
    this.onEffectiveReplaces,
    this.onManualReplaceRules,
    this.onOpenInBrowser,
    this.onChineseConvert,
    this.onCopyUrl,
    this.onDownload,
    this.onSimulatedReading,
    this.onSetCharset,
    this.onReverseContent,
    this.onDelRubyTag,
    this.onDelHTag,
    this.onGetProgress,
    this.onCoverProgress,
    this.onSameTitleRemoved,
    this.onImageStyle,
    this.onTocRegex,
    this.onLog,
    this.onHelp,
    this.onBookMemo,
    this.hasCustomButton = false,
    this.onCustomButton,
    this.onCustomButtonLongPress,
    this.isLocalTxt = false,
    this.isEpub = false,
    this.isReplaceRuleChecked = true,
    this.isReSegmentChecked = false,
    this.isDelRubyTagChecked = false,
    this.isDelHTagChecked = false,
    this.isSameTitleRemovedChecked = false,
    this.canSyncProgress = false,
  });

  @override
  State<ReadMenu> createState() => _ReadMenuState();
}

class _ReadMenuState extends State<ReadMenu>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  // 亮度值用 ValueNotifier，拖动亮度滑块时仅局部重建 Slider，避免整页 setState
  // （SeekBar.onProgressChanged 仅更新 SeekBar 自身，不 recreate 菜单）
  final ValueNotifier<double> _brightnessNotifier = ValueNotifier<double>(0.5);
  bool _isBrightnessAuto = false;
  StreamSubscription<double>? _systemBrightnessSubscription;

  // 章节跳转确认状态（ReadMenu.kt Line 65）
  bool _confirmSkipToChapter = false;

  // 拖动进度用 ValueNotifier，拖动进度条时仅局部重建 Slider，避免整页 setState
  // （SeekBar.onProgressChanged 仅更新 SeekBar 自身，不 recreate 菜单）
  final ValueNotifier<double?> _draggingProgressNotifier =
      ValueNotifier<double?>(null);

  // 菜单动画状态防护（ReadMenu.kt Line 62, 66, 98）
  // canShowMenu: 防止菜单动画期间重复触发
  bool canShowMenu = false;
  // isMenuOutAnimating: 防止退出动画期间重复触发
  bool isMenuOutAnimating = false;
  // onMenuOutEnd: 菜单退出动画完成后的回调
  VoidCallback? onMenuOutEnd;

  // 顶部栏动画控制器（入场200ms，出场200ms，anim_readbook_top_in.xml）
  late AnimationController _topAnimController;
  late Animation<double> _topBarAnim;

  // 底部栏动画控制器（入场150ms，出场200ms，anim_readbook_bottom_in.xml / anim_readbook_bottom_out.xml）
  late AnimationController _bottomAnimController;
  late Animation<double> _bottomBarAnim;

  // 背景遮罩透明度动画
  late AnimationController _bgAnimController;
  late Animation<double> _bgOpacityAnim;

  // 沉浸式菜单颜色
  Color _bgColor = const Color(0xFF2C2C2C);
  Color _textColor = Colors.white;

  // 进度条模式: true=按页, false=按章节
  bool get _isPageMode => AppConfig.instance.progressBarBehavior == 'page';

  /// 自动亮度判断（brightnessAuto()）
  /// 当 brightnessView 不显示时，视为自动亮度开启（短路逻辑）
  bool get _brightnessAuto =>
      AppConfig.instance.brightnessAuto ||
      !AppConfig.instance.showBrightnessView;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadBrightness());
    _loadBrightnessAuto();
    _initAnimations();
    _updateImmersiveColors();

    if (_brightnessAuto) {
      _startSystemBrightnessListener();
    }

    // 菜单入场动画（E-Ink模式禁用动画，直接显示）
    if (AppConfig.instance.isEInkMode) {
      _topAnimController.value = 1.0;
      _bottomAnimController.value = 1.0;
      _bgAnimController.value = 1.0;
    } else {
      _topAnimController.forward();
      _bottomAnimController.forward();
      _bgAnimController.forward();
    }
  }

  @override
  void didChangePlatformBrightness() {
    // 跟随系统夜间模式时，重算沉浸式菜单配色（原只在 initState 算一次）
    if (mounted) {
      setState(() => _updateImmersiveColors());
    }
    super.didChangePlatformBrightness();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_systemBrightnessSubscription?.cancel());
    _brightnessNotifier.dispose();
    _draggingProgressNotifier.dispose();
    _topAnimController.dispose();
    _bottomAnimController.dispose();
    _bgAnimController.dispose();
    super.dispose();
  }

  void _initAnimations() {
    // 顶部栏动画：入场200ms，出场200ms（anim_readbook_top_in.xml / anim_readbook_top_out.xml）
    _topAnimController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _topBarAnim = Tween<double>(begin: -1.0, end: 0.0).animate(
      CurvedAnimation(parent: _topAnimController, curve: Curves.easeOut),
    );

    // 底部栏动画：入场150ms，出场200ms（anim_readbook_bottom_in.xml / anim_readbook_bottom_out.xml）
    _bottomAnimController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );

    _bottomBarAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _bottomAnimController, curve: Curves.easeOut),
    );

    // 背景遮罩透明度动画
    _bgAnimController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _bgOpacityAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _bgAnimController, curve: Curves.easeOut),
    );

    // 菜单入场动画监听（menuInListener）
    _bottomAnimController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        // 入场动画完成，允许交互（menuInListener.onAnimationEnd）
        canShowMenu = true;
      }
    });

    // 菜单退出动画监听（menuOutListener）
    _topAnimController.addStatusListener((status) {
      if (status == AnimationStatus.reverse ||
          status == AnimationStatus.dismissed) {
        // 退出动画开始（menuOutListener.onAnimationStart）
        if (status == AnimationStatus.reverse) {
          isMenuOutAnimating = true;
        }
        // 退出动画完成（menuOutListener.onAnimationEnd）
        if (status == AnimationStatus.dismissed) {
          canShowMenu = false;
          isMenuOutAnimating = false;
          onMenuOutEnd?.call();
          onMenuOutEnd = null;
        }
      }
    });
  }

  /// 更新沉浸式菜单颜色（ReadMenu.kt Line 79-92）
  void _updateImmersiveColors() {
    final immersiveMenu =
        AppConfig.instance.readBarStyleFollowPage &&
        ReadBookConfig.durConfig.curBgType() == 0;

    if (immersiveMenu) {
      try {
        final bgStr = ReadBookConfig.durConfig.curBgStr();
        final hex = bgStr.startsWith('#') ? bgStr.substring(1) : bgStr;
        _bgColor = Color(0xFF000000 | int.parse(hex, radix: 16));
      } catch (e) {
        // 沉浸模式解析失败时使用 bottomBackground
        _bgColor = _getBottomBackgroundColor();
      }
      _textColor = Color(ReadBookConfig.durConfig.curTextColor());
    } else {
      // 非沉浸模式：使用主题的 bottomBackground（context.bottomBackground）
      _bgColor = _getBottomBackgroundColor();
      // 文字色根据背景明暗选择（context.getPrimaryTextColor(isColorLight(bgColor))）
      // 使用 getPrimaryTextColor 而非 getContrastColor：浅色背景返回 87% 黑而非纯黑
      _textColor = ColorUtils.getPrimaryTextColor(
        !ColorUtils.isDarkColor(_bgColor),
      );
    }
  }

  /// 获取底部背景色（context.bottomBackground）
  Color _getBottomBackgroundColor() =>
      Color(AppConfig.instance.curBottomBackgroundColor);

  /// 加载当前亮度
  Future<void> _loadBrightness() async {
    // 桌面平台不支持 ScreenBrightness
    if (Platform.isWindows || Platform.isMacOS) {
      final readBrightness = AppConfig.instance.readBrightness;
      if (mounted) {
        _brightnessNotifier.value = readBrightness / 255.0;
      }
      return;
    }
    try {
      final brightness = await ScreenBrightness().application;
      if (mounted) {
        _brightnessNotifier.value = brightness;
      }
    } catch (e) {
      // 使用配置中的亮度值
      final readBrightness = AppConfig.instance.readBrightness;
      if (mounted) {
        _brightnessNotifier.value = readBrightness / 255.0;
      }
    }
  }

  /// 加载自动亮度设置
  void _loadBrightnessAuto() {
    setState(() {
      _isBrightnessAuto = AppConfig.instance.brightnessAuto;
    });
  }

  /// 启动系统亮度监听
  void _startSystemBrightnessListener() {
    // 桌面平台不支持 ScreenBrightness
    if (Platform.isWindows || Platform.isMacOS) return;
    unawaited(_systemBrightnessSubscription?.cancel());
    _systemBrightnessSubscription = ScreenBrightness()
        .onSystemScreenBrightnessChanged
        .listen((double systemBrightness) {
          if (!mounted) return;
          if (_brightnessAuto) {
            _brightnessNotifier.value = systemBrightness;
            unawaited(
              ScreenBrightness().setApplicationScreenBrightness(
                systemBrightness,
              ),
            );
          }
        });
  }

  void _stopSystemBrightnessListener() {
    unawaited(_systemBrightnessSubscription?.cancel());
    _systemBrightnessSubscription = null;
  }

  /// 设置亮度（ReadMenu.kt Line 275-287）
  Future<void> _setBrightness(double value) async {
    // 保存亮度值 0-255
    AppConfig.instance.readBrightness = (value * 255).round().clamp(0, 255);
    // 仅更新 ValueNotifier 触发 Slider 局部重建，避免整页 setState
    _brightnessNotifier.value = value;
    // 桌面平台不支持 ScreenBrightness
    if (Platform.isWindows || Platform.isMacOS) return;
    try {
      await ScreenBrightness().setApplicationScreenBrightness(value);
    } catch (e) {
      // 亮度设置失败
    }
  }

  /// 切换自动亮度（ReadMenu.kt Line 379-382）
  void _toggleBrightnessAuto() {
    final newValue = !_isBrightnessAuto;
    AppConfig.instance.brightnessAuto = newValue;
    setState(() {
      _isBrightnessAuto = newValue;
    });
    if (newValue) {
      _startSystemBrightnessListener();
    } else {
      _stopSystemBrightnessListener();
    }
  }

  /// 切换亮度条位置（ReadMenu.kt Line 397-400）
  void _toggleBrightnessPosition() {
    final currentValue = AppConfig.instance.brightnessVwPos;
    AppConfig.instance.brightnessVwPos = !currentValue;
    setState(() {});
  }

  /// 显示书源操作弹出菜单（ReadMenu.kt Line 104-117, 369-377）
  void _showSourceMenu() {
    final overlay = Overlay.of(context);
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (context) => _SourcePopupMenu(
        onLogin: () {
          entry.remove();
          widget.onSourceLogin?.call();
        },
        onEditSource: () {
          entry.remove();
          widget.onSourceEdit?.call();
        },
        onDisableSource: () {
          entry.remove();
          widget.onSourceDisable?.call();
        },
        onChapterPay: () {
          entry.remove();
          widget.onChapterPay?.call();
        },
        onDismiss: () => entry.remove(),
        sourceName: widget.sourceName,
        hasVipChapter: widget.hasVipChapter,
        hasLoginUrl: widget.hasLoginUrl,
      ),
    );
    overlay.insert(entry);
  }

  /// 显示换源子菜单（book_read_change_source.xml）
  /// 长按换源按钮触发，包含：换源、换章节源
  void _showChangeSourceSubMenu(BuildContext context) {
    unawaited(
      showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          MediaQuery.sizeOf(context).width,
          MediaQuery.paddingOf(context).top + 48,
          0,
          0,
        ),
        items: [
          PopupMenuItem(
            value: 'change_source',
            child: Text('change_origin'.getString(context)),
          ),
          PopupMenuItem(
            value: 'chapter_change_source',
            child: Text('change_chapter_source'.getString(context)),
          ),
        ],
      ).then((value) {
        if (value != null) {
          _handleOptionMenuSelected(value);
        }
      }),
    );
  }

  /// 显示刷新子菜单（showRefreshMenu Line 739-756）
  /// 长按刷新按钮触发，包含：刷新当前、刷新后面、刷新全部、刷新全部数据
  void _showRefreshSubMenu(BuildContext context) {
    unawaited(
      showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          MediaQuery.sizeOf(context).width,
          MediaQuery.paddingOf(context).top + 48,
          0,
          0,
        ),
        items: [
          PopupMenuItem(
            value: 'refresh_current',
            child: Text('refresh_current'.getString(context)),
          ),
          PopupMenuItem(
            value: 'refresh_after',
            child: Text('refresh_after'.getString(context)),
          ),
          PopupMenuItem(
            value: 'refresh_all',
            child: Text('refresh_all'.getString(context)),
          ),
          // 刷新全部数据：重取前后预加载章节的正文与图片资源
          // （showRefreshMenu 的 menu_refresh_resources）
          PopupMenuItem(
            value: 'refresh_resources',
            child: Text('refresh_all_data'.getString(context)),
          ),
        ],
      ).then((value) {
        if (value != null) {
          _handleOptionMenuSelected(value);
        }
      }),
    );
  }

  /// 获取 SeekBar 的当前值（upSeekBar 中的 progress）
  int get _seekBarProgress {
    if (_isPageMode) {
      return widget.currentPageIndex;
    } else {
      return widget.currentChapterIndex;
    }
  }

  /// 获取 SeekBar 的最大值（upSeekBar 中的 max）
  int get _seekBarMax {
    if (_isPageMode) {
      return (widget.pageSize - 1).clamp(0, 999999);
    } else {
      return (widget.simulatedChapterSize - 1).clamp(0, 999999);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEInkMode = AppConfig.instance.isEInkMode;
    return AnimatedBuilder(
      animation: Listenable.merge([
        _topAnimController,
        _bottomAnimController,
        _bgAnimController,
      ]),
      builder: (context, child) {
        return GestureDetector(
          onTap: widget.onDismiss,
          child: ColoredBox(
            color: Colors.black54.withValues(
              alpha: _bgOpacityAnim.value * 0.54,
            ),
            child: Column(
              children: [
                // 顶部工具栏 - 从顶部滑入
                _buildAnimatedTopBar(isEInkMode),
                // 中间区域 - 亮度面板
                Expanded(child: _buildMiddleArea()),
                // 底部控制栏 - 从底部滑入
                _buildAnimatedBottomBar(isEInkMode),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建带动画的顶部工具栏（Line 18-71, 289-301）
  Widget _buildAnimatedTopBar(bool isEInkMode) {
    // E-Ink模式禁用动画，直接显示
    if (isEInkMode) {
      return _buildTopBar(context, isEInkMode);
    }
    return FractionalTranslation(
      translation: Offset(0.0, _topBarAnim.value),
      child: _buildTopBar(context, isEInkMode),
    );
  }

  /// 构建带动画的底部控制栏
  Widget _buildAnimatedBottomBar(bool isEInkMode) {
    // E-Ink模式禁用动画，直接显示
    if (isEInkMode) {
      return _buildBottomBar(context, isEInkMode);
    }
    return FractionalTranslation(
      translation: Offset(0.0, _bottomBarAnim.value),
      child: _buildBottomBar(context, isEInkMode),
    );
  }

  /// 构建中间区域（亮度面板 + 空白区域）
  Widget _buildMiddleArea() {
    final showBrightness = AppConfig.instance.showBrightnessView;
    if (!showBrightness) {
      return const SizedBox.shrink();
    }
    final brightnessOnLeft = AppConfig.instance.brightnessVwPos;
    return Stack(
      children: [
        if (brightnessOnLeft)
          Positioned(left: 16, top: 16, child: _buildBrightnessPanel()),
        if (!brightnessOnLeft)
          Positioned(right: 16, top: 16, child: _buildBrightnessPanel()),
      ],
    );
  }

  /// 构建顶部工具栏（Line 18-71）
  Widget _buildTopBar(BuildContext context, bool isEInkMode) {
    final showAddition = AppConfig.instance.showReadTitleBarAddition;
    // 获取accentColor用于书源按钮背景
    final accentColor = Color(ThemeConfig.getAccentColor());
    // 书源按钮文字色根据accentColor明暗自动选择
    final sourceBtnTextColor = ColorUtils.getContrastColor(accentColor);

    return DecoratedBox(
      decoration: isEInkMode
          ? const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(width: 1)),
            )
          : BoxDecoration(color: _bgColor),
      child: SafeArea(
        bottom: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 主标题栏
            Row(
              children: [
                // 返回按钮
                IconButton(
                  icon: Icon(
                    Icons.arrow_back,
                    color: isEInkMode ? Colors.black : _textColor,
                  ),
                  onPressed: widget.onClose,
                  tooltip: 'back'.getString(context),
                ),
                // 书名 - 点击打开书籍信息（Line 326-328）
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onBookInfo,
                    child: Text(
                      widget.bookName ?? '',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: isEInkMode ? Colors.black : _textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 书源按钮（Line 369-377, AccentBgTextView 圆角2dp padding6dp accentColor背景）
                if (!widget.isLocalBook)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _showSourceMenu,
                        borderRadius: BorderRadius.circular(2),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: accentColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            widget.sourceName ??
                                'book_source'.getString(context),
                            style: TextStyle(
                              fontSize: 12,
                              color: sourceBtnTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                // 换源按钮 - menu_change_source (showAsAction="always")
                // 长按子菜单book_read_change_source.xml：换源、换章节源
                if (!widget.isLocalBook)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.swap_horiz,
                      color: isEInkMode ? Colors.black : _textColor,
                    ),
                    onPressed: widget.onChangeSource,
                    onLongPress: () => _showChangeSourceSubMenu(context),
                    tooltip: 'change_origin'.getString(context),
                  ),
                // 刷新按钮 - menu_refresh (showAsAction="always")
                // 长按子菜单book_read_refresh.xml：刷新当前、刷新后面、刷新全部
                if (!widget.isLocalBook)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.refresh,
                      color: isEInkMode ? Colors.black : _textColor,
                    ),
                    onPressed: widget.onRefreshCurrent,
                    onLongPress: () => _showRefreshSubMenu(context),
                    tooltip: 'refresh'.getString(context),
                  ),
                // 下载按钮 - menu_download (showAsAction="always", menu_group_on_line)
                if (!widget.isLocalBook)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.download,
                      color: isEInkMode ? Colors.black : _textColor,
                    ),
                    onPressed: widget.onDownload,
                    tooltip: 'action_download'.getString(context),
                  ),
                // 目录正则按钮 - menu_toc_regex (showAsAction="always", menu_group_text)
                if (widget.isLocalTxt)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.swap_horiz,
                      color: isEInkMode ? Colors.black : _textColor,
                    ),
                    onPressed: widget.onTocRegex,
                    tooltip: 'toc_regex'.getString(context),
                  ),
                // 编码设置按钮 - menu_set_charset (showAsAction="always", menu_group_local)
                if (widget.isLocalBook)
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.text_fields,
                      color: isEInkMode ? Colors.black : _textColor,
                    ),
                    onPressed: widget.onSetCharset,
                    tooltip: 'charset_setting'.getString(context),
                  ),
                // 更多选项菜单 - onCompatOptionsMenu/book_read.xml
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.more_vert,
                    color: isEInkMode ? Colors.black : _textColor,
                  ),
                  tooltip: 'more_options'.getString(context),
                  onSelected: (value) => _handleOptionMenuSelected(value),
                  itemBuilder: (context) => _buildOptionMenuItems(),
                ),
              ],
            ),
            // 章节名称和URL（Line 219-223, 502-519）
            if (showAddition) _buildTitleBarAddition(isEInkMode),
          ],
        ),
      ),
    );
  }

  /// 构建标题栏附加信息（titleBarAddition）
  Widget _buildTitleBarAddition(bool isEInkMode) {
    // 章节名文字色：textColor变亮10%后75%不透明度（ColorUtils.lightenColor + withAlpha 0.75）
    final baseTextColor = isEInkMode ? Colors.black : _textColor;
    final lightTextColor = ColorUtils.withAlpha(
      ColorUtils.lighten(baseTextColor),
      0.75,
    );
    // 「附加区域仅显示章节名」：隐藏章节 URL、章节名字号 +2、整体垂直居中
    // （对应ReadMenu.updateTitleAdditionLayout）。
    //
    // 把 URL 保留为 alpha 0 占位再用 translationY 把章节名挪到中间；
    // 这里直接不渲染 URL 并让 Column 居中，视觉效果一致且少一次布局计算。
    final chapterNameOnly = AppConfig.instance.showReadTitleChapterNameOnly;
    final hasChapterUrl = widget.chapterUrl != null && !widget.isLocalBook;
    return Padding(
      padding: const EdgeInsets.only(left: 10, right: 10, bottom: 8),
      child: Column(
        crossAxisAlignment: chapterNameOnly
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        mainAxisAlignment: chapterNameOnly
            ? MainAxisAlignment.center
            : MainAxisAlignment.start,
        children: [
          if (widget.chapterName != null)
            GestureDetector(
              onTap: widget.onChapterNameTap,
              // 长按章节名弹出对话框选择浏览器打开方式（ReadMenu.kt Line 349-363）
              onLongPress: widget.isLocalBook
                  ? null
                  : _showChapterViewLongPressDialog,
              child: Text(
                widget.chapterName!,
                style: TextStyle(
                  fontSize: chapterNameOnly ? 15 : 13,
                  color: lightTextColor,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (hasChapterUrl && !chapterNameOnly)
            GestureDetector(
              onTap: widget.onChapterNameTap,
              // 长按URL弹出对话框选择浏览器打开方式（ReadMenu.kt Line 349-363）
              onLongPress: _showChapterViewLongPressDialog,
              child: Text(
                widget.chapterUrl!,
                style: TextStyle(fontSize: 11, color: lightTextColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
      ),
    );
  }

  /// 显示章节名/URL长按对话框（ReadMenu.kt Line 349-363: chapterViewLongClickListener）
  ///
  /// 弹出对话框让用户选择"始终使用浏览器打开"或"使用应用内打开"
  /// 保存选择到 AppConfig.readUrlInBrowser
  void _showChapterViewLongPressDialog() {
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('open_fun'.getString(context)),
          content: Text('use_browser_open_label'.getString(context)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                // 选择"始终使用浏览器打开"（AppConfig.readUrlInBrowser = true）
                AppConfig.instance.readUrlInBrowser = true;
              },
              child: Text('always_open_in_browser'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                // 选择"使用应用内打开"（AppConfig.readUrlInBrowser = false）
                AppConfig.instance.readUrlInBrowser = false;
              },
              child: Text('open_in_app'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建亮度调节面板（Line 73-119）
  Widget _buildBrightnessPanel() {
    final accentColor = Color(ThemeConfig.getAccentColor());
    return Container(
      width: 60,
      constraints: BoxConstraints(
        // 高度约束在顶部栏和底部栏之间
        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      decoration: BoxDecoration(
        color: _bgColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(5), // cornerRadius=5dp
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 自动亮度按钮（Line 379-382，图标24dp margin 8dp）
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton(
              icon: Icon(
                _isBrightnessAuto
                    ? Icons.brightness_auto
                    : Icons.brightness_low,
                size: 24,
                color: _isBrightnessAuto
                    ? accentColor
                    : _textColor.withValues(alpha: 0.5),
              ),
              padding: const EdgeInsets.all(8),
              onPressed: _toggleBrightnessAuto,
              tooltip: 'auto_brightness'.getString(context),
            ),
          ),

          // 垂直亮度滑块（seekBrightness Line 384-396，着色accentColor）
          Expanded(
            child: Opacity(
              opacity: _isBrightnessAuto ? 0.4 : 1.0,
              child: RotatedBox(
                quarterTurns: 3,
                child: SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: accentColor,
                    thumbColor: accentColor,
                    inactiveTrackColor: accentColor.withValues(alpha: 0.3),
                  ),
                  // ValueListenableBuilder 仅在亮度值变化时重建 Slider，
                  // 避免拖动亮度滑块时整页 setState（SeekBar 局部更新）
                  child: ValueListenableBuilder<double>(
                    valueListenable: _brightnessNotifier,
                    builder: (context, brightness, _) {
                      return Slider(
                        value: brightness.clamp(0.0, 1.0),
                        divisions: 255,
                        onChanged: _isBrightnessAuto ? null : _setBrightness,
                      );
                    },
                  ),
                ),
              ),
            ),
          ),

          // 亮度位置调整按钮（vwBrightnessPosAdjust Line 397-400，图标24dp margin 8dp）
          SizedBox(
            width: 40,
            height: 40,
            child: IconButton(
              icon: Icon(Icons.swap_horiz, size: 24, color: _textColor),
              padding: const EdgeInsets.all(8),
              onPressed: _toggleBrightnessPosition,
              tooltip: 'adjust_pos'.getString(context),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建底部控制栏（Line 121-465）
  Widget _buildBottomBar(BuildContext context, bool isEInkMode) {
    // view_read_menu.xml 结构：
    // bottom_menu(无背景) > [ll_floating_button(无背景, FAB浮动), ll_bottom_bg(有背景)]
    // 浮动按钮在背景区域外，仅底部设置栏有背景色。
    //
    // 注意：ll_bottom_bg 的背景必须一直铺到屏幕底部（含 home indicator 区域）。
    // 之前直接把 SafeArea 当根节点，SafeArea 让出的底部安全区是**透明**的，
    // iOS 上就透出下方正文背景，看起来像「菜单栏悬空」。
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 浮动按钮栏（Line 128-212，无背景，FAB 浮动）
        _buildFloatingButtons(isEInkMode),

        // 底部背景区域（Line 215-465，ll_bottom_bg 有背景色）
        // 外层补一层与 ll_bottom_bg 同色的背景，覆盖安全区那条留白。
        ColoredBox(
          color: isEInkMode ? Colors.white : _bgColor,
          // 与主页底栏一致：只让出部分安全区，避免底部空白过高。
          // 背景由 ColoredBox 铺满到屏幕底，内容下移填充空白。
          child: Padding(
            padding: EdgeInsets.only(
              bottom: DisplaySafety.bottomContentInsetOf(context),
            ),
            child: _buildBottomSettings(context, isEInkMode),
          ),
        ),
      ],
    );
  }

  /// 构建浮动按钮栏（Line 128-212，FAB mini尺寸 margin 16dp elevation 2dp）
  Widget _buildFloatingButtons(bool isEInkMode) {
    final fabColor = isEInkMode ? Colors.white : _bgColor;
    final fabIconColor = isEInkMode ? Colors.black : _textColor;
    // ll_floating_button：paddingStart/End=16dp
    // 按钮间用 Space(weight=1) 均匀分布，按钮本身 margin=16dp
    // 异形屏：这一行在 SafeArea 之外，横屏侧边挖孔/灵动岛要自己避让
    final sideInsets = DisplaySafety.insetsOf(context);
    return Padding(
      padding: EdgeInsets.only(
        left: 16 + sideInsets.left,
        right: 16 + sideInsets.right,
      ),
      child: Row(
        children: [
          _buildMiniFab(
            icon: Icons.search,
            tooltip: 'search_content'.getString(context),
            onPressed: widget.onSearchContent,
            fabColor: fabColor,
            iconColor: fabIconColor,
          ),
          const Expanded(child: SizedBox()),
          _buildMiniFab(
            icon: widget.isAutoPaging ? Icons.stop_circle : Icons.play_arrow,
            tooltip: widget.isAutoPaging
                ? 'auto_next_page_stop'.getString(context)
                : 'auto_next_page'.getString(context),
            onPressed: widget.onAutoPage,
            fabColor: fabColor,
            iconColor: fabIconColor,
          ),
          const Expanded(child: SizedBox()),
          // 替换规则按钮（fabReplaceRule，点击打开替换规则页面）
          _buildMiniFab(
            icon: Icons.find_replace,
            tooltip: 'replace_purify'.getString(context),
            onPressed: widget.onReplaceRule,
            fabColor: fabColor,
            iconColor: fabIconColor,
          ),
          const Expanded(child: SizedBox()),
          // 夜间模式按钮（fabNightMode）
          // ：夜间模式用 ic_daytime（太阳图标），日间模式用 ic_brightness（月亮图标）
          _buildMiniFab(
            icon: AppConfig.instance.isNightTheme
                ? Icons
                      .light_mode // 夜间模式时显示太阳图标（ic_daytime）
                : Icons.dark_mode, // 日间模式时显示月亮图标（ic_brightness）
            tooltip: 'dark_theme'.getString(context),
            onPressed: widget.onNightMode,
            fabColor: fabColor,
            iconColor: fabIconColor,
          ),
        ],
      ),
    );
  }

  /// 构建迷你浮动按钮（fabSize="mini"，margin 16dp，elevation 2dp）
  Widget _buildMiniFab({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    required Color fabColor,
    required Color iconColor,
  }) {
    // 浮动行与底部设置栏、与正文之间的留白都随之收放：
    // 自动模式下 iOS 取 49 高，vertical 从 16 收到 12.5，避免整块显得过高。
    final heightDelta = AppConfig.instance.bottomBarHeight - 56;
    return Container(
      margin: EdgeInsets.symmetric(
        horizontal: 16,
        vertical: math.max(4.0, 16 + heightDelta / 2),
      ),
      child: FloatingActionButton.small(
        heroTag: icon.toString(),
        tooltip: tooltip,
        backgroundColor: fabColor,
        foregroundColor: iconColor,
        elevation: 2,
        shape: const CircleBorder(),
        onPressed: onPressed,
        child: Icon(icon, size: 20),
      ),
    );
  }

  /// 构建底部设置区域（ll_bottom_bg）
  Widget _buildBottomSettings(BuildContext context, bool isEInkMode) {
    // ll_bottom_bg，仅此区域有背景色，无 padding（ll_bottom_bg 无垂直 padding）
    return DecoratedBox(
      decoration: isEInkMode
          ? const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(width: 1)),
            )
          : BoxDecoration(color: _bgColor),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 章节导航（Line 223-273, 402-433）
          // 章节导航 marginTop=5dp/marginBottom=5dp，功能按钮紧跟其后无额外间距
          _buildChapterNavigation(context, isEInkMode),

          // 功能按钮栏（Line 275-464）
          _buildFunctionButtons(context, isEInkMode),
        ],
      ),
    );
  }

  /// 构建章节导航（Line 223-273, 402-433）
  /// margin top/bottom 5dp、按钮 padding 10dp；实测 iOS 上整块偏高，
  /// 这里压到 2dp/7dp（视觉更紧凑，仍保留足够点击区域）。
  /// SeekBar：高度25dp，gravity center_vertical
  /// 上一章 enabled: durChapterIndex != 0
  /// 下一章 enabled: durChapterIndex != simulatedChapterSize - 1
  Widget _buildChapterNavigation(BuildContext context, bool isEInkMode) {
    final hasPrev = widget.currentChapterIndex > 0;
    final hasNext =
        widget.currentChapterIndex < widget.simulatedChapterSize - 1;
    final textColor = isEInkMode ? Colors.black : _textColor;
    final accentColor = Color(ThemeConfig.getAccentColor());
    return Padding(
      padding: const EdgeInsets.only(left: 20, top: 2, right: 20, bottom: 2),
      child: Row(
        children: [
          // 上一章按钮
          GestureDetector(
            onTap: hasPrev ? widget.onPreviousChapter : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Text(
                'previous_chapter'.getString(context),
                style: TextStyle(
                  fontSize: 14,
                  color: hasPrev ? textColor : textColor.withValues(alpha: 0.4),
                ),
              ),
            ),
          ),

          // 进度滑块（高度25dp，center_vertical）
          // upSeekBar: page模式 max=pageSize-1 progress=durPageIndex
          //                        chapter模式 max=simulatedChapterSize-1 progress=durChapterIndex
          // 注意：进度文本在 PageView 内部显示，不在进度条旁边
          Expanded(
            child: SizedBox(
              height: 25,
              child: SliderTheme(
                data: SliderThemeData(
                  activeTrackColor: accentColor,
                  thumbColor: accentColor,
                  inactiveTrackColor: textColor.withValues(alpha: 0.3),
                  overlayColor: accentColor.withValues(alpha: 0.12),
                ),
                // ValueListenableBuilder 仅在拖动进度变化时重建 Slider，
                // 避免拖动进度条时每帧整页 setState（SeekBar 局部更新）
                child: ValueListenableBuilder<double?>(
                  valueListenable: _draggingProgressNotifier,
                  builder: (context, draggingProgress, _) {
                    return Slider(
                      // SeekBar 的 max 和 progress
                      value:
                          draggingProgress ??
                          (_seekBarMax > 0
                              ? _seekBarProgress
                                    .clamp(0, _seekBarMax)
                                    .toDouble()
                              : 0.0),
                      max: _seekBarMax > 0 ? _seekBarMax.toDouble() : 1.0,
                      divisions: _seekBarMax > 0 ? _seekBarMax : null,
                      // ：拖动过程中不实时跳转（onProgressChanged未覆写）
                      onChanged: (value) {
                        // 更新视觉位置，使滑块跟随手指（仅更新 ValueNotifier，不 setState）
                        _draggingProgressNotifier.value = value;
                      },
                      // onStopTrackingTouch：松手后才执行跳转
                      onChangeEnd: (value) {
                        _draggingProgressNotifier.value = null;
                        _onSeekBarChangeEnd(value);
                      },
                    );
                  },
                ),
              ),
            ),
          ),

          // 下一章按钮
          GestureDetector(
            onTap: hasNext ? widget.onNextChapter : null,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Text(
                'next_chapter'.getString(context),
                style: TextStyle(
                  fontSize: 14,
                  color: hasNext ? textColor : textColor.withValues(alpha: 0.4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 进度条拖动结束处理（onStopTrackingTouch Line 402-433）
  /// 按页模式：ReadBook.skipToPage(seekBar.progress)
  /// 按章节模式：首次弹出确认对话框，确认后 callBack.skipToChapter(seekBar.progress)
  void _onSeekBarChangeEnd(double value) {
    final progress = value.round();
    if (_isPageMode) {
      // 按页模式直接跳转
      widget.onSkipToPage?.call(progress);
    } else {
      // 按章节模式：首次需要弹出确认对话框
      if (_confirmSkipToChapter) {
        widget.onSkipToChapter?.call(progress);
      } else {
        _showSkipToChapterConfirm(progress);
      }
    }
  }

  /// 显示章节跳转确认对话框（ReadMenu.kt Line 416-428）
  void _showSkipToChapterConfirm(int progress) {
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('skip_to_chapter_confirm_title'.getString(context)),
          content: Text('skip_to_chapter_confirm_msg'.getString(context)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                // 取消跳转，恢复进度条位置
              },
              child: Text('cancel'.getString(context)),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _confirmSkipToChapter = true;
                widget.onSkipToChapter?.call(progress);
              },
              child: Text('confirm'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建功能按钮栏（Line 275-464）
  /// 4个按钮等间距分布：目录/朗读/界面/设置
  /// 底部4按钮（换源在顶部工具栏作为直接图标按钮）
  Widget _buildFunctionButtons(BuildContext context, bool isEInkMode) {
    final textColor = isEInkMode ? Colors.black : _textColor;
    final showMemo = AppConfig.instance.showBookMemo;
    final showCustom = widget.hasCustomButton;
    final buttonCount = 4 + (showMemo ? 1 : 0) + (showCustom ? 1 : 0);

    // 固定 60dp 时 6 个按钮在 iPhone SE / 横屏必然溢出；这里按可用宽度
    // 动态分配，每个按钮至少留出 44dp 的可点击区域。
    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = buttonCount > 4 ? 2.0 : 8.0;
        // 必须先扣掉按钮间距，否则 6 按钮在 375dp 上 62.5*6+10=385 仍溢出
        final buttonWidth =
            ((constraints.maxWidth - gap * (buttonCount - 1)) / buttonCount)
                .clamp(40.0, 80.0)
                .toDouble();

        Widget button({
          required IconData icon,
          required String label,
          required VoidCallback? onPressed,
          VoidCallback? onLongPress,
        }) {
          return SizedBox(
            width: buttonWidth,
            child: _buildMenuButton(
              icon: icon,
              label: label,
              onPressed: onPressed,
              onLongPress: onLongPress,
              textColor: textColor,
            ),
          );
        }

        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            button(
              icon: Icons.list,
              label: 'chapter_list'.getString(context),
              onPressed: widget.onCatalog,
            ),
            SizedBox(width: gap),
            button(
              icon: Icons.volume_up,
              label: 'read_aloud'.getString(context),
              onPressed: widget.onReadAloud,
              onLongPress: widget.onReadAloudLongPress,
            ),
            SizedBox(width: gap),
            button(
              icon: Icons.text_fields,
              label: 'interface_setting'.getString(context),
              onPressed: widget.onInterfaceSettings,
            ),
            SizedBox(width: gap),
            button(
              icon: Icons.settings,
              label: 'setting'.getString(context),
              onPressed: widget.onMoreSettings,
            ),
            if (showMemo) ...[
              SizedBox(width: gap),
              button(
                icon: Icons.sticky_note_2_outlined,
                label: 'book_memo'.getString(context),
                onPressed: widget.onBookMemo,
              ),
            ],
            if (showCustom) ...[
              SizedBox(width: gap),
              button(
                icon: Icons.extension,
                label: 'custom_button'.getString(context),
                onPressed: widget.onCustomButton,
                onLongPress: widget.onCustomButtonLongPress,
              ),
            ],
          ],
        );
      },
    );
  }

  /// 构建菜单按钮（ll_catalog/ll_read_aloud/ll_font/ll_setting）
  /// 宽度60dp，paddingBottom 7dp，图标 maxHeight 20dp，文字 marginTop 3dp，文字大小12sp
  Widget _buildMenuButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    required Color textColor,
  }) {
    return SizedBox(
      width: double.infinity,
      child: InkWell(
        onTap: onPressed,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          // 7dp；iOS 实测偏高，压到 4dp
          padding: const EdgeInsets.only(bottom: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 20),
                child: Icon(icon, color: textColor, size: 20),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(color: textColor, fontSize: 12),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========== OptionsMenu 菜单 - book_read.xml ==========

  /// 构建 OptionsMenu 菜单项 - onCompatCreateOptionsMenu / book_read.xml
  /// upMenu() 中的可见性和勾选状态逻辑
  /// 所有可能出现的溢出菜单项（含可见性判断后的结果）
  ///
  /// 保留原实现不动：配置化只负责**重排与分区**，具体条目构造、
  /// 勾选状态与可见性仍由这里决定，避免两处状态不一致。
  List<PopupMenuEntry<String>> _buildOptionMenuItemsLegacy() {
    final items = <PopupMenuEntry<String>>[];

    // 在线书籍菜单组 - menu_group_on_line
    // 换源、刷新、下载已移至顶部工具栏直接图标按钮（showAsAction="always"），此处不再重复
    // 本地TXT菜单组 - menu_group_text
    // 目录正则已移至顶部工具栏直接图标按钮（showAsAction="always"），此处不再重复
    // 本地书籍菜单组 - menu_group_local
    // 编码设置已移至顶部工具栏直接图标按钮（showAsAction="always"），此处不再重复

    // 通用菜单项 - book_read.xml 中的非分组菜单项
    items.addAll([
      PopupMenuItem(
        value: 'add_bookmark',
        child: Text('bookmark_add'.getString(context)),
      ),
      PopupMenuItem(
        value: 'edit_content',
        child: Text('edit_content'.getString(context)),
      ),
      PopupMenuItem(
        value: 'page_anim',
        child: Text('page_anim'.getString(context)),
      ),
    ]);

    // 获取进度/覆盖进度 - menu_get_progress/cover_progress（仅书架中且WebDAV可用时可见）
    if (widget.canSyncProgress) {
      items.addAll([
        PopupMenuItem(
          value: 'get_progress',
          child: Text('get_progress'.getString(context)),
        ),
        PopupMenuItem(
          value: 'cover_progress',
          child: Text('cover_progress'.getString(context)),
        ),
      ]);
    }

    // 倒序内容 - menu_reverse_content（仅在线书籍可见）
    if (!widget.isLocalBook) {
      items.add(
        PopupMenuItem(
          value: 'reverse_content',
          child: Text('reverse_content'.getString(context)),
        ),
      );
    }

    items.addAll([
      PopupMenuItem(
        value: 'simulated_reading',
        child: Text('simulated_reading_label'.getString(context)),
      ),
      // 替换规则 - menu_enable_replace（checkable，显示复选框方框）
      AccentCheckedPopupMenuItem(
        value: 'toggle_replace',
        checked: widget.isReplaceRuleChecked,
        label: 'replace_rule'.getString(context),
      ),
      // 移除重复标题 - menu_same_title_removed（checkable）
      AccentCheckedPopupMenuItem(
        value: 'same_title_removed',
        checked: widget.isSameTitleRemovedChecked,
        label: 'same_title_removed'.getString(context),
      ),
      // 重新分段 - menu_re_segment（checkable）
      AccentCheckedPopupMenuItem(
        value: 're_segment',
        checked: widget.isReSegmentChecked,
        label: 're_segment'.getString(context),
      ),
    ]);

    // EPUB 菜单组 - menu_group_epub（仅EPUB可见）
    if (widget.isEpub) {
      items.addAll([
        const PopupMenuDivider(),
        // 删除ruby标签 - menu_del_ruby_tag（checkable）
        AccentCheckedPopupMenuItem(
          value: 'del_ruby_tag',
          checked: widget.isDelRubyTagChecked,
          label: 'del_ruby_tag'.getString(context),
        ),
        // 删除h标签 - menu_del_h_tag（checkable）
        AccentCheckedPopupMenuItem(
          value: 'del_h_tag',
          checked: widget.isDelHTagChecked,
          label: 'del_h_tag'.getString(context),
        ),
      ]);
    }

    items.addAll([
      const PopupMenuDivider(),
      PopupMenuItem(
        value: 'image_style',
        child: Text('image_style'.getString(context)),
      ),
      PopupMenuItem(
        value: 'update_toc',
        child: Text('update_toc'.getString(context)),
      ),
      PopupMenuItem(
        value: 'effective_replaces',
        child: Text('effective_replaces'.getString(context)),
      ),
      // 按书籍手动选择替换规则（menu_manual_replace_rule）
      PopupMenuItem(
        value: 'manual_replace_rule',
        child: Text('manual_replace_rule'.getString(context)),
      ),
      // 高亮规则（menu_highlight_rule Line 847）
      PopupMenuItem(
        value: 'highlight_rule',
        child: Text('highlight_rule'.getString(context)),
      ),
      PopupMenuItem(value: 'log', child: Text('log'.getString(context))),
      PopupMenuItem(value: 'help', child: Text('help'.getString(context))),
    ]);

    // 在线书籍特有菜单
    // 刷新后续、刷新全部已移至顶部刷新按钮长按子菜单，此处不再重复
    if (!widget.isLocalBook) {
      items.addAll([
        const PopupMenuDivider(),
        PopupMenuItem(
          value: 'open_in_browser',
          child: Text('open_in_browser'.getString(context)),
        ),
        PopupMenuItem(
          value: 'copy_url',
          child: Text('copy_url_label'.getString(context)),
        ),
        // 重新导入本书书源 - 对应menu_reimport_source
        PopupMenuItem(
          value: 'reimport_source',
          child: Text('reimport_source'.getString(context)),
        ),
        // 阅读器全部功能（对应menu_reader_all_features）
        PopupMenuItem(
          value: 'reader_all_features',
          child: Text('reader_menu_config'.getString(context)),
        ),
      ]);
    }

    return items;
  }

  /// 「更多」子菜单哨兵值（不会与真实动作冲突）
  static const String _moreMenuValue = '__reader_more__';

  /// 配置驱动的一级菜单
  ///
  /// 对应`ReadBookActivity` 的 primary/more 分区：
  /// 一级按用户配置的顺序渲染，「更多」里的动作收进子菜单。
  /// 当前书籍用不到的动作由 [_isMenuItemVisible] 过滤，但仍保留在配置里。
  List<PopupMenuEntry<String>> _buildOptionMenuItems() {
    final byValue = <String, PopupMenuEntry<String>>{};
    for (final entry in _buildOptionMenuItemsLegacy()) {
      if (entry is! PopupMenuItem<String>) continue;
      final value = entry.value;
      if (value != null) byValue[value] = entry;
    }

    final resolved = AppConfig.instance.readerMenuConfig.resolve(
      _isMenuItemVisible,
    );

    final items = <PopupMenuEntry<String>>[];
    for (final item in resolved.primary) {
      for (final value in item.values) {
        final entry = byValue[value];
        if (entry != null) items.add(entry);
      }
    }

    // 本端把「浏览器打开 / 复制 URL」放在溢出菜单（在章节名长按里），
    // 它们不是可配置动作，固定追加在配置项之后。
    for (final value in const ['open_in_browser', 'copy_url']) {
      final entry = byValue[value];
      if (entry != null) items.add(entry);
    }

    if (resolved.more.isNotEmpty) {
      items.add(const PopupMenuDivider());
      items.add(
        PopupMenuItem(
          value: _moreMenuValue,
          child: Text('more_options'.getString(context)),
        ),
      );
    }

    return items;
  }

  /// 动作在当前书籍下是否可见（对齐menu_group_* 的可见性）
  bool _isMenuItemVisible(ReaderMenuItemDef item) {
    switch (item.visibility) {
      case ReaderMenuVisibility.always:
        return true;
      case ReaderMenuVisibility.onlineOnly:
        return !widget.isLocalBook;
      case ReaderMenuVisibility.syncProgress:
        return widget.canSyncProgress;
      case ReaderMenuVisibility.epubOnly:
        return widget.isEpub;
    }
  }

  /// 「更多」子菜单：列出被收起的动作
  Future<void> _showMoreMenuSheet() async {
    final byValue = <String, PopupMenuEntry<String>>{};
    for (final entry in _buildOptionMenuItemsLegacy()) {
      if (entry is! PopupMenuItem<String>) continue;
      final actionValue = entry.value;
      if (actionValue != null) byValue[actionValue] = entry;
    }
    final resolved = AppConfig.instance.readerMenuConfig.resolve(
      _isMenuItemVisible,
    );
    final tiles = <Widget>[];
    for (final item in resolved.more) {
      for (final actionValue in item.values) {
        final entry = byValue[actionValue];
        if (entry is! PopupMenuItem<String>) continue;
        final checked =
            entry is AccentCheckedPopupMenuItem<String> && entry.checked;
        tiles.add(
          ListTile(
            title: Text(_labelOfEntry(entry, item, actionValue)),
            trailing: checked ? const Icon(Icons.check) : null,
            onTap: () => Navigator.pop(context, actionValue),
          ),
        );
      }
    }
    if (tiles.isEmpty) return;
    final value = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) =>
          SafeArea(child: ListView(shrinkWrap: true, children: tiles)),
    );
    if (value != null && mounted) _handleOptionMenuSelected(value);
  }

  /// 取菜单项文案：`manual_replace_rule` 与 `replace` 共用 checkable 组，
  /// 但文案不同，需要单独取。
  String _labelOfEntry(
    PopupMenuItem<String> entry,
    ReaderMenuItemDef item,
    String value,
  ) {
    if (entry is AccentCheckedPopupMenuItem<String>) return entry.label;
    if (value == 'manual_replace_rule') {
      return 'manual_replace_rule'.getString(context);
    }
    return item.labelKey.getString(context);
  }

  /// 处理 OptionsMenu 选中 - onCompatOptionsItemSelected
  void _handleOptionMenuSelected(String value) {
    if (value == _moreMenuValue) {
      unawaited(_showMoreMenuSheet());
      return;
    }
    switch (value) {
      case 'change_source':
        widget.onChangeSource?.call();
        break;
      case 'chapter_change_source':
        widget.onChangeChapterSource?.call();
        break;
      case 'refresh_current':
        widget.onRefreshCurrent?.call();
        break;
      case 'refresh_after':
        widget.onRefreshAfter?.call();
        break;
      case 'refresh_all':
        widget.onRefreshAll?.call();
        break;
      case 'refresh_resources':
        widget.onRefreshResources?.call();
        break;
      case 'add_bookmark':
        widget.onAddBookmark?.call();
        break;
      case 'edit_content':
        widget.onEditContent?.call();
        break;
      case 'page_anim':
        widget.onPageAnim?.call();
        break;
      case 'toggle_replace':
        widget.onToggleReplaceRule?.call();
        break;
      case 're_segment':
        widget.onReSegment?.call();
        break;
      case 'update_toc':
        widget.onUpdateToc?.call();
        break;
      case 'effective_replaces':
        widget.onEffectiveReplaces?.call();
        break;
      case 'manual_replace_rule':
        widget.onManualReplaceRules?.call();
        break;
      case 'open_in_browser':
        widget.onOpenInBrowser?.call();
        break;
      case 'copy_url':
        widget.onCopyUrl?.call();
        break;
      case 'reimport_source':
        widget.onReimportSource?.call();
        break;
      // 阅读器全部功能（对应menu_reader_all_features）
      case 'reader_all_features':
        if (mounted) {
          unawaited(showReaderMenuConfigDialog(context));
        }
        break;
      case 'download':
        widget.onDownload?.call();
        break;
      case 'simulated_reading':
        widget.onSimulatedReading?.call();
        break;
      case 'set_charset':
        widget.onSetCharset?.call();
        break;
      case 'reverse_content':
        widget.onReverseContent?.call();
        break;
      case 'del_ruby_tag':
        widget.onDelRubyTag?.call();
        break;
      case 'del_h_tag':
        widget.onDelHTag?.call();
        break;
      case 'get_progress':
        widget.onGetProgress?.call();
        break;
      case 'cover_progress':
        widget.onCoverProgress?.call();
        break;
      case 'same_title_removed':
        widget.onSameTitleRemoved?.call();
        break;
      case 'image_style':
        widget.onImageStyle?.call();
        break;
      case 'toc_regex':
        widget.onTocRegex?.call();
        break;
      case 'log':
        widget.onLog?.call();
        break;
      case 'help':
        widget.onHelp?.call();
        break;
      case 'highlight_rule':
        // 高亮规则是独立页面，直接走路由跳转（startActivity<HighlightRuleActivity>()）
        unawaited(context.push('/highlightRule'));
        break;
    }
  }
}

/// 书源操作弹出菜单（book_read_source.xml）
class _SourcePopupMenu extends StatelessWidget {
  final VoidCallback onLogin;
  final VoidCallback onEditSource;
  final VoidCallback onDisableSource;
  final VoidCallback onChapterPay;
  final VoidCallback onDismiss;
  final String? sourceName;
  final bool hasVipChapter;

  /// 书源是否有loginUrl（!ReadBook.bookSource?.loginUrl.isNullOrEmpty()）
  final bool hasLoginUrl;

  const _SourcePopupMenu({
    required this.onLogin,
    required this.onEditSource,
    required this.onDisableSource,
    required this.onChapterPay,
    required this.onDismiss,
    this.sourceName,
    this.hasVipChapter = false,
    this.hasLoginUrl = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 背景遮罩
        Positioned.fill(
          child: GestureDetector(
            onTap: onDismiss,
            child: Container(color: Colors.transparent),
          ),
        ),
        // 弹出菜单
        Positioned(
          top: MediaQuery.paddingOf(context).top + 48,
          right: 48,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 160,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.curBottomBackgroundColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 登录 - 仅当书源有loginUrl时显示（menu_login isVisible = !loginUrl.isNullOrEmpty()）
                  if (hasLoginUrl) ...[
                    _buildMenuItem(
                      context: context,
                      icon: Icons.login,
                      label: 'login'.getString(context),
                      onTap: onLogin,
                    ),
                    const Divider(height: 1),
                  ],
                  // 编辑书源
                  _buildMenuItem(
                    context: context,
                    icon: Icons.edit,
                    label: 'edit_book_source'.getString(context),
                    onTap: onEditSource,
                  ),
                  const Divider(height: 1),
                  // 禁用书源
                  _buildMenuItem(
                    context: context,
                    icon: Icons.block,
                    label: 'disable_book_source'.getString(context),
                    onTap: onDisableSource,
                  ),
                  // 章节付费 - 仅当有loginUrl且当前章节为VIP且未付费时显示
                  // menu_chapter_pay isVisible = !loginUrl.isNullOrEmpty() && isVip && !isPay
                  if (hasLoginUrl && hasVipChapter) ...[
                    const Divider(height: 1),
                    _buildMenuItem(
                      context: context,
                      icon: Icons.payment,
                      label: 'chapter_pay_label'.getString(context),
                      onTap: onChapterPay,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              size: 18,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
