import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart'; // url_launcher
import 'package:legado_flutter/models/read_manga.dart'; // ReadMangaNotifier, readMangaProvider
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig

/// 漫画菜单 - 对应原 Android 项目的 MangaMenu.kt
///
/// 包括：翻页模式、缩放、方向切换等
class MangaMenu extends ConsumerStatefulWidget {
  final VoidCallback? onClose;
  final bool isVisible;

  const MangaMenu({super.key, this.onClose, this.isVisible = false});

  @override
  ConsumerState<MangaMenu> createState() => _MangaMenuState();
}

class _MangaMenuState extends ConsumerState<MangaMenu>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _topAnimation;
  late Animation<double> _bottomAnimation;
  // 预计算 Tween<Offset>，避免在 AnimatedBuilder.builder 每帧分配（300ms 动画期间）
  late final Animation<Offset> _topSlideAnimation = Tween<Offset>(
    begin: const Offset(0, -1),
    end: Offset.zero,
  ).animate(_topAnimation);
  late final Animation<Offset> _bottomSlideAnimation = Tween<Offset>(
    begin: const Offset(0, 1),
    end: Offset.zero,
  ).animate(_bottomAnimation);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _topAnimation = Tween<double>(begin: -1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _bottomAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    if (widget.isVisible) {
      _animationController.value = 1.0;
    }
  }

  @override
  void didUpdateWidget(MangaMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible != oldWidget.isVisible) {
      if (widget.isVisible) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  /// 打开书籍信息页面（对应原项目 Line 172）
  Future<void> _openBookInfoActivity() async {
    final readState = ref.read(readMangaProvider);
    final book = readState.book;

    if (book == null) {
      debugPrint('MangaMenu - 没有打开书籍');
      return;
    }

    // 跳转到书籍信息页面（对应原项目 Line 1158-1162）
    if (!mounted) return;
    await Navigator.pushNamed(
      context,
      '/book/${Uri.encodeComponent(book.bookUrl)}',
    );
  }

  /// 跳转到指定页（对应原项目 Line 216）
  void _skipToPage(int index) {
    final notifier = ref.read(readMangaProvider.notifier);
    notifier.skipToPage(index);
  }

  /// 下一章（对应原项目 Line 207）
  Future<void> _nextChapter() async {
    final notifier = ref.read(readMangaProvider.notifier);
    await notifier.loadNextChapter();
  }

  /// 上一章（对应原项目 Line 210）
  Future<void> _prevChapter() async {
    final notifier = ref.read(readMangaProvider.notifier);
    await notifier.loadPrevChapter();
  }

  /// 打开章节URL（对应原项目 Line 175-187）
  Future<void> _openChapterUrl(String url) async {
    if (AppConfig.instance.readUrlInBrowser) {
      // 在浏览器中打开（对应原项目 Line 176）
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        debugPrint('MangaMenu - 无法打开URL: $url');
      }
    } else {
      // 在应用内 WebView 中打开（对应原项目 Line 178-186）
      if (!mounted) return;
      final uri = Uri(
        path: '/book/chapter-webview',
        queryParameters: {'url': url, 'title': '章节内容'},
      );
      await Navigator.pushNamed(context, uri.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final readState = ref.watch(readMangaProvider);
    final book = readState.book;
    final currentChapter = readState.currentChapter;
    final currentPage = readState.durChapterPos;
    final totalPages = currentChapter?.pages.length ?? 0;

    return AnimatedBuilder(
      animation: _animationController,
      builder: (context, child) {
        if (_animationController.value == 0.0) {
          return const SizedBox.shrink();
        }

        return Stack(
          children: [
            // 背景遮罩
            Positioned.fill(
              child: GestureDetector(
                onTap: widget.onClose,
                child: Container(color: Colors.black54),
              ),
            ),

            // 顶部工具栏
            SlideTransition(
              position: _topSlideAnimation,
              child: AppBar(
                automaticallyImplyLeading: false,
                title: Text(book?.name ?? '漫画阅读器'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.info_outline),
                    onPressed: _openBookInfoActivity,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: widget.onClose,
                  ),
                ],
              ),
            ),

            // 底部菜单
            SlideTransition(
              position: _bottomSlideAnimation,
              child: Container(
                color:
                    Theme.of(context).bottomAppBarTheme.color ??
                    Theme.of(context).cardColor,
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 章节信息
                    if (currentChapter != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: () =>
                                    _openChapterUrl(currentChapter.chapter.url),
                                onLongPress: () {
                                  // 长按切换打开方式（对应原项目 Line 189-199）
                                  AppConfig.instance.readUrlInBrowser =
                                      !AppConfig.instance.readUrlInBrowser;
                                  if (!mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        AppConfig.instance.readUrlInBrowser
                                            ? '已在浏览器中打开'
                                            : '已在应用内打开',
                                      ),
                                    ),
                                  );
                                },
                                child: Text(
                                  currentChapter.chapter.title,
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // 页码进度条
                    if (totalPages > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Text('${currentPage + 1}'),
                            Expanded(
                              child: Slider(
                                value: currentPage.toDouble(),
                                min: 0,
                                max: (totalPages - 1).toDouble(),
                                divisions: totalPages > 1 ? totalPages - 1 : 1,
                                label: '${currentPage + 1}/$totalPages',
                                onChanged: (value) {
                                  _skipToPage(value.toInt());
                                },
                              ),
                            ),
                            Text('$totalPages'),
                          ],
                        ),
                      ),

                    // 上一章/下一章按钮
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        ElevatedButton.icon(
                          onPressed: readState.hasPrevChapter
                              ? _prevChapter
                              : null,
                          icon: const Icon(Icons.arrow_back),
                          label: const Text('上一章'),
                        ),
                        ElevatedButton.icon(
                          onPressed: readState.hasNextChapter
                              ? _nextChapter
                              : null,
                          icon: const Icon(Icons.arrow_forward),
                          label: const Text('下一章'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
