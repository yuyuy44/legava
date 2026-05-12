import 'package:flutter/material.dart';
import 'dart:async'; // StreamSubscription
import 'package:screen_brightness/screen_brightness.dart'; // ScreenBrightness
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig

/// 阅读菜单 - 对应原 Android 项目的 ReadMenu.kt
///
/// 包括：顶部工具栏、亮度调节、底部控制栏（章节导航、功能按钮）
class ReadMenu extends StatefulWidget {
  final String? chapterName;
  final String? chapterUrl;
  final VoidCallback? onClose;
  final VoidCallback? onSourceAction;
  final VoidCallback? onPreviousChapter;
  final VoidCallback? onNextChapter;
  final ValueChanged<double>? onPageProgressChanged;
  final double pageProgress;
  final VoidCallback? onCatalog;
  final VoidCallback? onReadAloud;
  final VoidCallback? onInterfaceSettings;
  final VoidCallback? onMoreSettings;
  final VoidCallback? onSearchContent;
  final VoidCallback? onAutoPage;
  final VoidCallback? onReplaceRule;
  final VoidCallback? onNightMode;

  const ReadMenu({
    super.key,
    this.chapterName,
    this.chapterUrl,
    this.onClose,
    this.onSourceAction,
    this.onPreviousChapter,
    this.onNextChapter,
    this.onPageProgressChanged,
    this.pageProgress = 0.0,
    this.onCatalog,
    this.onReadAloud,
    this.onInterfaceSettings,
    this.onMoreSettings,
    this.onSearchContent,
    this.onAutoPage,
    this.onReplaceRule,
    this.onNightMode,
  });

  @override
  State<ReadMenu> createState() => _ReadMenuState();
}

class _ReadMenuState extends State<ReadMenu> {
  double _brightness = 0.5;
  bool _isBrightnessAuto = false;

  // 系统亮度变化监听订阅
  StreamSubscription<double>? _systemBrightnessSubscription;

  @override
  void initState() {
    super.initState();
    _loadBrightness();
    _loadBrightnessAuto();

    // 如果启用了自动亮度，启动系统亮度监听
    if (_isBrightnessAuto) {
      _startSystemBrightnessListener();
    }
  }

  @override
  void dispose() {
    // 取消订阅，防止内存泄漏
    _systemBrightnessSubscription?.cancel();
    super.dispose();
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
      print('加载亮度失败: $e');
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
    // 取消之前的订阅（如果有）
    _systemBrightnessSubscription?.cancel();

    // 监听系统亮度变化
    _systemBrightnessSubscription = ScreenBrightness()
        .onSystemScreenBrightnessChanged
        .listen((double systemBrightness) {
          if (!mounted) return;

          // 如果启用了自动亮度，同步应用亮度到系统亮度
          if (_isBrightnessAuto) {
            setState(() {
              _brightness = systemBrightness;
            });

            // 将应用亮度设置为系统亮度
            ScreenBrightness().setApplicationScreenBrightness(systemBrightness);

            print('自动亮度：系统亮度变化为 $systemBrightness');
          }
        });

    print('已启动系统亮度监听');
  }

  /// 停止系统亮度监听
  void _stopSystemBrightnessListener() {
    _systemBrightnessSubscription?.cancel();
    _systemBrightnessSubscription = null;
    print('已停止系统亮度监听');
  }

  /// 设置亮度
  Future<void> _setBrightness(double value) async {
    try {
      await ScreenBrightness().setApplicationScreenBrightness(value);
      setState(() {
        _brightness = value;
      });
    } catch (e) {
      print('设置亮度失败: $e');
    }
  }

  /// 切换自动亮度（对应原项目 ReadMenu.kt Line 379-382）
  void _toggleBrightnessAuto() {
    final newValue = !_isBrightnessAuto;
    AppConfig.instance.brightnessAuto = newValue;
    setState(() {
      _isBrightnessAuto = newValue;
    });

    // 根据新的设置启动或停止系统亮度监听
    if (newValue) {
      _startSystemBrightnessListener();
    } else {
      _stopSystemBrightnessListener();
    }
  }

  /// 切换亮度条位置（左/右）
  void _toggleBrightnessPosition() {
    final currentValue = AppConfig.instance.brightnessVwPosLeft;
    AppConfig.instance.brightnessVwPosLeft = !currentValue;
    // 重新构建 UI 以反映位置变化
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black54,
      child: Column(
        children: [
          // 顶部工具栏
          _buildTopBar(context),

          // 亮度调节面板
          _buildBrightnessPanel(),

          // 底部控制栏
          _buildBottomBar(context),
        ],
      ),
    );
  }

  /// 构建顶部工具栏（对应原项目 Line 18-71）
  Widget _buildTopBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.chapterName != null)
            Text(
              widget.chapterName!,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (widget.chapterUrl != null)
            Text(
              widget.chapterUrl!,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
        ],
      ),
      actions: [
        if (widget.onSourceAction != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ElevatedButton(
              onPressed: widget.onSourceAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
              ),
              child: const Text('书源', style: TextStyle(fontSize: 12)),
            ),
          ),
        IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: widget.onClose,
          tooltip: '关闭',
        ),
      ],
    );
  }

  /// 构建亮度调节面板（对应原项目 Line 73-119）
  Widget _buildBrightnessPanel() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          // 亮度调节控件
          Container(
            width: 60,
            height: 200,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // 自动亮度按钮
                IconButton(
                  icon: Icon(
                    _isBrightnessAuto
                        ? Icons.brightness_auto
                        : Icons.brightness_low,
                    color: _isBrightnessAuto ? Colors.yellow : Colors.white,
                  ),
                  onPressed: _toggleBrightnessAuto,
                  tooltip: '自动亮度',
                ),

                // 垂直亮度滑块
                Expanded(
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Slider(
                      value: _brightness,
                      min: 0.0,
                      max: 1.0,
                      divisions: 10,
                      onChanged: _setBrightness,
                    ),
                  ),
                ),

                // 亮度位置调整按钮
                IconButton(
                  icon: const Icon(Icons.swap_horiz, color: Colors.white),
                  onPressed: _toggleBrightnessPosition,
                  tooltip: '调整位置',
                ),
              ],
            ),
          ),

          const Spacer(),
        ],
      ),
    );
  }

  /// 构建底部控制栏（对应原项目 Line 121-465）
  Widget _buildBottomBar(BuildContext context) {
    return Container(
      color: const Color(0xFF2C2C2C),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 浮动按钮栏（对应原项目 Line 128-212）
          _buildFloatingButtons(),

          // 底部背景区域（对应原项目 Line 215-465）
          _buildBottomSettings(context),
        ],
      ),
    );
  }

  /// 构建浮动按钮栏
  Widget _buildFloatingButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
            icon: Icons.dark_mode,
            label: '夜间',
            onPressed: widget.onNightMode,
          ),
        ],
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
          backgroundColor: const Color(0xFF3C3C3C),
          foregroundColor: Colors.white,
          elevation: 2,
          onPressed: onPressed,
          child: Icon(icon, size: 20),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 10),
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
          // 章节导航（对应原项目 Line 223-273）
          _buildChapterNavigation(context),

          const SizedBox(height: 8),

          // 功能按钮栏（对应原项目 Line 275-464）
          _buildFunctionButtons(context),
        ],
      ),
    );
  }

  /// 构建章节导航
  Widget _buildChapterNavigation(BuildContext context) {
    return Row(
      children: [
        // 上一章按钮
        TextButton(
          onPressed: widget.onPreviousChapter,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          ),
          child: const Text('上一章', style: TextStyle(fontSize: 14)),
        ),

        // 进度滑块
        Expanded(
          child: Slider(
            value: widget.pageProgress,
            min: 0.0,
            max: 1.0,
            divisions: 100,
            onChanged: widget.onPageProgressChanged,
          ),
        ),

        // 下一章按钮
        TextButton(
          onPressed: widget.onNextChapter,
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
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
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(height: 3),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
