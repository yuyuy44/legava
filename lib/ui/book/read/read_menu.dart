import 'package:flutter/material.dart';
import 'dart:async';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/read_book_config.dart';
import 'package:legado_flutter/constants/page_anim.dart';

/// 阅读菜单 - 对应原 Android 项目的 ReadMenu.kt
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
  final ValueChanged<double>? onPageProgressChanged;
  final double pageProgress;
  final int? pageSize;
  final int? currentPageIndex;
  final int? totalChapters;
  final int? currentChapterIndex;
  final VoidCallback? onCatalog;
  final VoidCallback? onReadAloud;
  final VoidCallback? onInterfaceSettings;
  final VoidCallback? onMoreSettings;
  final VoidCallback? onSearchContent;
  final VoidCallback? onAutoPage;
  final VoidCallback? onReplaceRule;
  final VoidCallback? onNightMode;
  final VoidCallback? onBookInfo;
  final ValueChanged<int>? onFontSizeChanged;
  final ValueChanged<double>? onLineSpacingChanged;
  final ValueChanged<int>? onPageAnimChanged;
  final VoidCallback? onSkipToChapter;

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
    this.onPageProgressChanged,
    this.pageProgress = 0.0,
    this.pageSize,
    this.currentPageIndex,
    this.totalChapters,
    this.currentChapterIndex,
    this.onCatalog,
    this.onReadAloud,
    this.onInterfaceSettings,
    this.onMoreSettings,
    this.onSearchContent,
    this.onAutoPage,
    this.onReplaceRule,
    this.onNightMode,
    this.onBookInfo,
    this.onFontSizeChanged,
    this.onLineSpacingChanged,
    this.onPageAnimChanged,
    this.onSkipToChapter,
  });

  @override
  State<ReadMenu> createState() => _ReadMenuState();
}

class _ReadMenuState extends State<ReadMenu>
    with SingleTickerProviderStateMixin {
  double _brightness = 0.5;
  bool _isBrightnessAuto = false;
  StreamSubscription<double>? _systemBrightnessSubscription;

  // 动画控制器
  late AnimationController _animController;
  late Animation<double> _topBarAnim;
  late Animation<double> _bottomBarAnim;
  late Animation<double> _bgOpacityAnim;

  // 沉浸式菜单颜色
  Color _bgColor = const Color(0xFF2C2C2C);
  Color _textColor = Colors.white;

  // 进度条模式: true=按页, false=按章节
  bool get _isPageMode =>
      AppConfig.instance.progressBarBehavior == 'page';

  @override
  void initState() {
    super.initState();
    _loadBrightness();
    _loadBrightnessAuto();
    _initAnimations();
    _updateImmersiveColors();

    if (_isBrightnessAuto) {
      _startSystemBrightnessListener();
    }

    // 菜单入场动画
    _animController.forward();
  }

  @override
  void dispose() {
    _systemBrightnessSubscription?.cancel();
    _animController.dispose();
    super.dispose();
  }

  void _initAnimations() {
    _animController = AnimationController(
      duration: const Duration(milliseconds: 250),
      vsync: this,
    );

    _topBarAnim = Tween<double>(begin: -1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _bottomBarAnim = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );

    _bgOpacityAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOut),
    );
  }

  /// 更新沉浸式菜单颜色（对应原项目 ReadMenu.kt Line 79-92）
  void _updateImmersiveColors() {
    final immersiveMenu = AppConfig.instance.readBarStyleFollowPage &&
        ReadBookConfig.durConfig.curBgType() == 0;

    if (immersiveMenu) {
      try {
        final bgStr = ReadBookConfig.durConfig.curBgStr();
        final hex = bgStr.startsWith('#') ? bgStr.substring(1) : bgStr;
        _bgColor = Color(0xFF000000 | int.parse(hex, radix: 16));
      } catch (e) {
        _bgColor = const Color(0xFF2C2C2C);
      }
      _textColor = Color(ReadBookConfig.durConfig.curTextColor());
    } else {
      _bgColor = const Color(0xFF2C2C2C);
      _textColor = Colors.white;
    }
  }

  /// 加载当前亮度
  Future<void> _loadBrightness() async {
    try {
      final brightness = await ScreenBrightness().application;
      if (mounted) {
        setState(() {
          _brightness = brightness;
        });
      }
    } catch (e) {
      // 使用配置中的亮度值
      final readBrightness = AppConfig.instance.readBrightness;
      if (mounted) {
        setState(() {
          _brightness = readBrightness / 255.0;
        });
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
    _systemBrightnessSubscription?.cancel();
    _systemBrightnessSubscription = ScreenBrightness()
        .onSystemScreenBrightnessChanged
        .listen((double systemBrightness) {
      if (!mounted) return;
      if (_isBrightnessAuto) {
        setState(() {
          _brightness = systemBrightness;
        });
        ScreenBrightness().setApplicationScreenBrightness(systemBrightness);
      }
    });
  }

  void _stopSystemBrightnessListener() {
    _systemBrightnessSubscription?.cancel();
    _systemBrightnessSubscription = null;
  }

  /// 设置亮度（对应原项目 ReadMenu.kt Line 275-287）
  Future<void> _setBrightness(double value) async {
    try {
      await ScreenBrightness().setApplicationScreenBrightness(value);
      setState(() {
        _brightness = value;
      });
      // 保存亮度值 0-255
      AppConfig.instance.readBrightness = (value * 255).round().clamp(0, 255);
    } catch (e) {
      // 亮度设置失败
    }
  }

  /// 切换自动亮度（对应原项目 ReadMenu.kt Line 379-382）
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

  /// 切换亮度条位置（对应原项目 ReadMenu.kt Line 397-400）
  void _toggleBrightnessPosition() {
    final currentValue = AppConfig.instance.brightnessVwPos;
    AppConfig.instance.brightnessVwPos = !currentValue;
    setState(() {});
  }

  /// 调整字体大小
  void _adjustFontSize(int delta) {
    final config = ReadBookConfig.instance;
    final newSize = (config.textSize + delta).clamp(10, 60);
    config.textSize = newSize;
    widget.onFontSizeChanged?.call(newSize);
    setState(() {});
  }

  /// 调整行间距
  void _adjustLineSpacing(double delta) {
    final config = ReadBookConfig.instance;
    final newSpacing = (config.lineSpacing + delta).clamp(0.5, 5.0);
    config.lineSpacing = newSpacing;
    widget.onLineSpacingChanged?.call(newSpacing);
    setState(() {});
  }

  /// 设置翻页动画类型（对应原项目 rgPageAnim.setOnCheckedChangeListener）
  void _setPageAnim(int anim) {
    final config = ReadBookConfig.durConfig;
    if (config.curPageAnim() == anim) return;
    config.setCurPageAnim(anim);
    ReadBookConfig.saveConfigList();
    widget.onPageAnimChanged?.call(anim);
    setState(() {});
  }

  /// 显示书源操作弹出菜单（对应原项目 ReadMenu.kt Line 104-117, 369-377）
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
        onDismiss: () => entry.remove(),
        sourceName: widget.sourceName,
      ),
    );
    overlay.insert(entry);
  }

  /// 获取进度条显示文本
  String get _progressText {
    if (_isPageMode) {
      final page = (widget.currentPageIndex ?? 0) + 1;
      final total = widget.pageSize ?? 1;
      return '$page/$total';
    } else {
      final chapter = (widget.currentChapterIndex ?? 0) + 1;
      final total = widget.totalChapters ?? 1;
      return '$chapter/$total';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animController,
      builder: (context, child) {
        return GestureDetector(
          onTap: widget.onDismiss,
          child: Container(
            color: Colors.black54.withValues(alpha: _bgOpacityAnim.value * 0.54),
            child: Column(
              children: [
                // 顶部工具栏 - 从顶部滑入
                _buildAnimatedTopBar(),
                // 中间区域 - 亮度面板
                Expanded(child: _buildMiddleArea()),
                // 底部控制栏 - 从底部滑入
                _buildAnimatedBottomBar(),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建带动画的顶部工具栏（对应原项目 Line 18-71, 289-301）
  Widget _buildAnimatedTopBar() {
    return FractionalTranslation(
      translation: Offset(0.0, _topBarAnim.value),
      child: _buildTopBar(context),
    );
  }

  /// 构建带动画的底部控制栏
  Widget _buildAnimatedBottomBar() {
    return FractionalTranslation(
      translation: Offset(0.0, _bottomBarAnim.value),
      child: _buildBottomBar(context),
    );
  }

  /// 构建中间区域（亮度面板 + 空白区域）
  Widget _buildMiddleArea() {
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

  /// 构建顶部工具栏（对应原项目 Line 18-71）
  Widget _buildTopBar(BuildContext context) {
    final showAddition = AppConfig.instance.showReadTitleBarAddition;
    return Container(
      color: _bgColor,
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
                  icon: Icon(Icons.arrow_back, color: _textColor),
                  onPressed: widget.onClose,
                  tooltip: '返回',
                ),
                // 书名 - 点击打开书籍信息（对应原项目 Line 326-328）
                Expanded(
                  child: GestureDetector(
                    onTap: widget.onBookInfo,
                    child: Text(
                      widget.bookName ?? '',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: _textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                // 书源按钮（对应原项目 Line 369-377）
                if (!widget.isLocalBook)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _showSourceMenu,
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primary
                                .withValues(alpha: 0.8),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            widget.sourceName ?? '书源',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),
                IconButton(
                  icon: Icon(Icons.close, color: _textColor),
                  onPressed: widget.onClose,
                  tooltip: '关闭',
                ),
              ],
            ),
            // 章节名称和URL（对应原项目 Line 219-223, 502-519）
            if (showAddition) _buildTitleBarAddition(),
          ],
        ),
      ),
    );
  }

  /// 构建标题栏附加信息（对应原项目 titleBarAddition）
  Widget _buildTitleBarAddition() {
    final lightTextColor =
        Color(ReadBookConfig.durConfig.curTextColor()).withValues(alpha: 0.75);
    return Padding(
      padding: const EdgeInsets.only(left: 48, right: 48, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.chapterName != null)
            GestureDetector(
              child: Text(
                widget.chapterName!,
                style: TextStyle(fontSize: 13, color: lightTextColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (widget.chapterUrl != null && !widget.isLocalBook)
            GestureDetector(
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

  /// 构建亮度调节面板（对应原项目 Line 73-119）
  Widget _buildBrightnessPanel() {
    return Container(
      width: 60,
      height: 200,
      decoration: BoxDecoration(
        color: _bgColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // 自动亮度按钮（对应原项目 Line 379-382）
          IconButton(
            icon: Icon(
              _isBrightnessAuto
                  ? Icons.brightness_auto
                  : Icons.brightness_low,
              color: _isBrightnessAuto
                  ? Theme.of(context).colorScheme.primary
                  : _textColor.withValues(alpha: 0.5),
            ),
            onPressed: _toggleBrightnessAuto,
            tooltip: '自动亮度',
          ),

          // 垂直亮度滑块（对应原项目 seekBrightness Line 384-396）
          Expanded(
            child: Opacity(
              opacity: _isBrightnessAuto ? 0.4 : 1.0,
              child: RotatedBox(
                quarterTurns: 3,
                child: Slider(
                  value: _brightness.clamp(0.0, 1.0),
                  min: 0.0,
                  max: 1.0,
                  divisions: 255,
                  onChanged: _isBrightnessAuto ? null : _setBrightness,
                ),
              ),
            ),
          ),

          // 亮度位置调整按钮（对应原项目 vwBrightnessPosAdjust Line 397-400）
          IconButton(
            icon: Icon(Icons.swap_horiz, color: _textColor),
            onPressed: _toggleBrightnessPosition,
            tooltip: '调整位置',
          ),
        ],
      ),
    );
  }

  /// 构建底部控制栏（对应原项目 Line 121-465）
  Widget _buildBottomBar(BuildContext context) {
    return Container(
      color: _bgColor,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 浮动按钮栏（对应原项目 Line 128-212）
            _buildFloatingButtons(),

            // 字体/行距调节行
            _buildFontAdjustRow(),

            // 翻页动画选择行（对应原项目 ReadStyleDialog 中的 rgPageAnim）
            _buildPageAnimRow(),

            // 底部背景区域（对应原项目 Line 215-465）
            _buildBottomSettings(context),
          ],
        ),
      ),
    );
  }

  /// 构建浮动按钮栏
  Widget _buildFloatingButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildMiniFab(
            icon: Icons.search,
            label: '搜索',
            onPressed: widget.onSearchContent,
          ),
          _buildMiniFab(
            icon: Icons.auto_awesome,
            label: '自动',
            onPressed: widget.onAutoPage,
          ),
          _buildMiniFab(
            icon: Icons.find_replace,
            label: '替换',
            onPressed: widget.onReplaceRule,
          ),
          _buildMiniFab(
            icon: AppConfig.instance.isNightTheme
                ? Icons.light_mode
                : Icons.dark_mode,
            label: AppConfig.instance.isNightTheme ? '日间' : '夜间',
            onPressed: widget.onNightMode,
          ),
        ],
      ),
    );
  }

  /// 构建字体/行距调节行（对应原项目 ReadStyleDialog 中的快速调节）
  Widget _buildFontAdjustRow() {
    final config = ReadBookConfig.instance;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          // A- 减小字体
          _buildAdjustButton(
            label: 'A-',
            onPressed: () => _adjustFontSize(-1),
          ),
          // 字体大小显示
          Container(
            constraints: const BoxConstraints(minWidth: 36),
            alignment: Alignment.center,
            child: Text(
              '${config.textSize}',
              style: TextStyle(
                color: _textColor,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          // A+ 增大字体
          _buildAdjustButton(
            label: 'A+',
            onPressed: () => _adjustFontSize(1),
          ),
          const SizedBox(width: 12),
          // 行间距 -
          _buildAdjustButton(
            label: '距-',
            onPressed: () => _adjustLineSpacing(-0.1),
          ),
          // 行间距显示
          Container(
            constraints: const BoxConstraints(minWidth: 36),
            alignment: Alignment.center,
            child: Text(
              config.lineSpacing.toStringAsFixed(1),
              style: TextStyle(
                color: _textColor,
                fontSize: 12,
              ),
            ),
          ),
          // 行间距 +
          _buildAdjustButton(
            label: '距+',
            onPressed: () => _adjustLineSpacing(0.1),
          ),
        ],
      ),
    );
  }

  /// 构建翻页动画选择行（对应原项目 ReadStyleDialog 中的 rgPageAnim RadioGroup）
  Widget _buildPageAnimRow() {
    final currentAnim = ReadBookConfig.durConfig.curPageAnim();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标签
          Padding(
            padding: const EdgeInsets.only(left: 5, bottom: 4),
            child: Text(
              '翻页动画',
              style: TextStyle(
                color: _textColor.withValues(alpha: 0.75),
                fontSize: 12,
              ),
            ),
          ),
          // 动画选项（水平排列，对应原项目 RadioGroup）
          Row(
            children: List.generate(5, (index) {
              final isSelected = index == currentAnim;
              return Expanded(
                child: GestureDetector(
                  onTap: () => _setPageAnim(index),
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? _textColor.withValues(alpha: 0.2)
                          : Colors.transparent,
                      border: Border.all(
                        color: isSelected
                            ? _textColor.withValues(alpha: 0.6)
                            : _textColor.withValues(alpha: 0.2),
                      ),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      PageAnim.getAnimName(index),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _textColor,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  /// 构建调节按钮
  Widget _buildAdjustButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            border: Border.all(color: _textColor.withValues(alpha: 0.3)),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: _textColor,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  /// 构建迷你浮动按钮
  Widget _buildMiniFab({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FloatingActionButton.small(
          heroTag: label,
          backgroundColor: _bgColor,
          foregroundColor: _textColor,
          elevation: 2,
          onPressed: onPressed,
          child: Icon(icon, size: 20),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(color: _textColor.withValues(alpha: 0.7), fontSize: 10),
        ),
      ],
    );
  }

  /// 构建底部设置区域
  Widget _buildBottomSettings(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 章节导航（对应原项目 Line 223-273, 402-433）
          _buildChapterNavigation(context),

          const SizedBox(height: 8),

          // 功能按钮栏（对应原项目 Line 275-464）
          _buildFunctionButtons(context),
        ],
      ),
    );
  }

  /// 构建章节导航（对应原项目 Line 223-273, 402-433）
  Widget _buildChapterNavigation(BuildContext context) {
    return Row(
      children: [
        // 上一章按钮
        TextButton(
          onPressed: widget.onPreviousChapter,
          style: TextButton.styleFrom(
            foregroundColor: _textColor,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
          child: const Text('上一章', style: TextStyle(fontSize: 14)),
        ),

        // 进度滑块 + 进度文本
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Slider(
                value: widget.pageProgress.clamp(0.0, 1.0),
                min: 0.0,
                max: 1.0,
                divisions: _isPageMode
                    ? (widget.pageSize ?? 100) - 1
                    : (widget.totalChapters ?? 100) - 1,
                onChanged: widget.onPageProgressChanged,
              ),
              // 进度信息文本
              Text(
                _progressText,
                style: TextStyle(
                  color: _textColor.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),

        // 下一章按钮
        TextButton(
          onPressed: widget.onNextChapter,
          style: TextButton.styleFrom(
            foregroundColor: _textColor,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
          child: const Text('下一章', style: TextStyle(fontSize: 14)),
        ),
      ],
    );
  }

  /// 构建功能按钮栏
  Widget _buildFunctionButtons(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        _buildMenuButton(
          icon: Icons.list,
          label: '目录',
          onPressed: widget.onCatalog,
        ),
        _buildMenuButton(
          icon: Icons.volume_up,
          label: '朗读',
          onPressed: widget.onReadAloud,
        ),
        _buildMenuButton(
          icon: Icons.text_fields,
          label: '界面',
          onPressed: widget.onInterfaceSettings,
        ),
        _buildMenuButton(
          icon: Icons.settings,
          label: '设置',
          onPressed: widget.onMoreSettings,
        ),
      ],
    );
  }

  /// 构建菜单按钮
  Widget _buildMenuButton({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _textColor, size: 20),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(color: _textColor, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

/// 书源操作弹出菜单（对应原项目 book_read_source.xml）
class _SourcePopupMenu extends StatelessWidget {
  final VoidCallback onLogin;
  final VoidCallback onEditSource;
  final VoidCallback onDisableSource;
  final VoidCallback onDismiss;
  final String? sourceName;

  const _SourcePopupMenu({
    required this.onLogin,
    required this.onEditSource,
    required this.onDisableSource,
    required this.onDismiss,
    this.sourceName,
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
          top: MediaQuery.of(context).padding.top + 48,
          right: 48,
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              width: 160,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 登录
                  _buildMenuItem(
                    context: context,
                    icon: Icons.login,
                    label: '登录',
                    onTap: onLogin,
                  ),
                  const Divider(height: 1),
                  // 编辑书源
                  _buildMenuItem(
                    context: context,
                    icon: Icons.edit,
                    label: '编辑书源',
                    onTap: onEditSource,
                  ),
                  const Divider(height: 1),
                  // 禁用书源
                  _buildMenuItem(
                    context: context,
                    icon: Icons.block,
                    label: '禁用书源',
                    onTap: onDisableSource,
                  ),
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
            Icon(icon, size: 18, color: Theme.of(context).colorScheme.onSurface),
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
