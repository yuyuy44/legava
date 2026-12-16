/// 可复用的阅读样式预览
///
/// 直接复用真实阅读页 [read_page.PageView] 渲染：用合成示例内容跑一遍真实排版引擎
/// 生成 TextPage，再交给预览模式的 PageView 显示。样式/布局设置改动后
/// 自动一致，不再复制一套渲染逻辑。
library;

import '../../../../helpers/ui/system_ui_style.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../../../data/entities/book.dart';
import '../../../../data/entities/book_chapter.dart';
import '../../../../helpers/book/book_content.dart';
import '../../../../helpers/config/app_config.dart';
import '../../../../helpers/config/read_book_config.dart';
import '../../../../helpers/ui/reader_orientation.dart';
import '../../../../view_models/read/page/entities/text_page.dart';
import '../../../../view_models/read/page/provider/chapter_provider.dart';
import '../page/page_view.dart' as read_page;

/// 弹出阅读样式预览：全屏页面（不用 Dialog，避免 iOS safeArea 留空）
Future<void> showReadStylePreview(BuildContext context) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (context, _, _) => const ReadStylePreviewDialog(),
    ),
  );
}

/// 阅读样式预览页：全屏铺满，底部悬浮标签 + 关闭按钮
class ReadStylePreviewDialog extends StatefulWidget {
  const ReadStylePreviewDialog({super.key});

  @override
  State<ReadStylePreviewDialog> createState() => _ReadStylePreviewDialogState();
}

class _ReadStylePreviewDialogState extends State<ReadStylePreviewDialog> {
  final GlobalKey<read_page.PageViewState> _pageKey =
      GlobalKey<read_page.PageViewState>();
  TextPage? _page;
  String? _error;

  @override
  void initState() {
    super.initState();
    // 预览是独立路由，需自行施加方向锁定（与真实阅读页同源）
    applyReaderOrientation();
    _applyPreviewSystemUi();
    // getString 依赖 Localizations，须等 initState 完成后再取；
    // 先把文案取成纯字符串，异步期间不再触碰 context。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final sampleTitle = 'read_style_preview_title'.getString(context);
      final sampleText = 'read_style_preview_sample'.getString(context);
      final bookName = 'example'.getString(context);
      final unavailable = 'read_style_preview_unavailable'.getString(context);
      // 再等一帧：让 PageView 内的 ContentTextView 用 LayoutBuilder 上报
      // 内容区尺寸（走与阅读页完全相同的 upViewSize 初始化路径）。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_buildPage(sampleTitle, sampleText, bookName, unavailable));
        }
      });
    });
  }

  /// 预览要所见即所得：按真实阅读态的工具栏隐藏状态施加系统栏可见性
  /// （从设置页进入时菜单是展开的，状态栏可见，不施加就会与阅读页不一致）
  void _applyPreviewSystemUi() {
    final config = ReadBookConfig.instance;
    final hideStatus = config.hideStatusBar;
    final hideNav = config.hideNavigationBar;
    final overlays = <SystemUiOverlay>[
      if (!hideStatus) SystemUiOverlay.top,
      if (!hideNav) SystemUiOverlay.bottom,
    ];
    if (overlays.isEmpty) {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    } else {
      unawaited(
        SystemChrome.setEnabledSystemUIMode(
          SystemUiMode.manual,
          overlays: overlays,
        ),
      );
    }
    // 与真实阅读页 AnnotatedRegion 同源：按系统夜间模式决定图标亮度
    final isNight = AppConfig.instance.isNightTheme;
    SystemChrome.setSystemUIOverlayStyle(
      systemUiStyle(darkIcons: !isNight, statusBarColor: Colors.transparent),
    );
  }

  /// 退出预览回到设置页：菜单展开态，系统栏应可见
  void _restorePreviewSystemUi() {
    unawaited(
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
      ),
    );
  }

  @override
  void dispose() {
    _restorePreviewSystemUi();
    super.dispose();
  }

  /// 用合成示例内容跑真实排版，拿到第一页
  Future<void> _buildPage(
    String sampleTitle,
    String sampleText,
    String bookName,
    String unavailable,
  ) async {
    try {
      // 排版引擎的初始化完全交给 PageView 内的 ContentTextView：
      // 它的 LayoutBuilder 拿到内容区尺寸后走 upViewSize（与阅读页同一路径），
      // 内部会在 contentPaint 为空时自动 upStyle。这里只管排版。
      final chapter = await ChapterProvider.getTextChapter(
        book: Book(bookUrl: 'preview://style', name: bookName),
        bookChapter: BookChapter(index: 0, title: sampleTitle),
        displayTitle: sampleTitle,
        bookContent: BookContent(
          sameTitleRemoved: false,
          textList: sampleText.split('\n'),
          effectiveReplaceRules: null,
        ),
        chapterSize: 100,
      );
      if (!mounted) return;
      final page = chapter.pages.isNotEmpty ? chapter.pages.first : TextPage();
      setState(() => _page = page);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _page != null) {
          _pageKey.currentState?.setContent(_page!);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = unavailable);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 悬浮控件颜色随深浅主题切换（避免深色下黑底黑字/浅色下白底白字）
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final chipBg = isDark
        ? Theme.of(context).colorScheme.surfaceContainerHigh
              .withValues(alpha: 0.9)
        : Colors.black54;
    final chipFg = isDark
        ? Theme.of(context).colorScheme.onSurface
        : Colors.white;

    // widget 级覆盖状态栏样式，与真实阅读页 AnnotatedRegion 同源，
    // 避免单独改 darkStatusIcon 时图标亮度反向
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiStyle(
        darkIcons: !AppConfig.instance.isNightTheme,
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Theme.of(context).colorScheme.surface,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            Positioned.fill(
              child: _error != null
                  ? Center(
                      child: Text(_error!, style: TextStyle(color: chipFg)),
                    )
                  : read_page.PageView(
                      key: _pageKey,
                      isMainView: false,
                      previewMode: true,
                    ),
            ),
            // 屏幕靠下 3/4 处悬浮标签 + 关闭按钮（避开顶部页眉与底部页脚）
            Align(
              alignment: const Alignment(0, 0.5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: chipBg,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      'preview_mode'.getString(context),
                      style: TextStyle(color: chipFg, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CircleAvatar(
                    backgroundColor: chipBg,
                    child: IconButton(
                      icon: Icon(Icons.close, color: chipFg),
                      tooltip: 'close'.getString(context),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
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

/// 供设置页内嵌展示的预览视图
class ReadStylePreview extends StatelessWidget {
  const ReadStylePreview({super.key});

  @override
  Widget build(BuildContext context) {
    return const read_page.PageView(isMainView: false, previewMode: true);
  }
}
