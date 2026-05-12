import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'; // Clipboard, ClipboardData
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../models/read_book.dart'; // ReadBook
import '../../../../helpers/config/read_book_config.dart'; // ReadBookConfig
import '../../../../helpers/config/app_config.dart'; // AppConfig
import '../../../../data/entities/book.dart'; // Book
import 'entities/text_page.dart';
import 'entities/text_pos.dart';
import 'entities/text_chapter.dart'; // TextChapter
import 'api/data_source.dart'; // DataSource（统一接口）
import 'view/content_text_view.dart';
import 'provider/text_page_factory.dart';
import 'delegate/page_delegate.dart';

/// 页面视图 - 对应原 Android 项目的 PageView.kt
///
/// 注意：这是一个简化版本，完整功能需要以下模块支持：
/// - BatteryView（电池显示组件）
/// - ReadBookConfig（阅读配置）
/// - AutoPager（自动翻页）
class PageView extends ConsumerStatefulWidget {
  final bool isMainView;
  final bool isScroll;
  final VoidCallback? onSizeChanged;

  const PageView({
    super.key,
    this.isMainView = false,
    this.isScroll = false,
    this.onSizeChanged,
  });

  @override
  ConsumerState<PageView> createState() => PageViewState();
}

class PageViewState extends ConsumerState<PageView> {
  late TextPage textPage;
  int battery = 100;

  // Header/Footer 高度
  double headerHeight = 0.0;
  double footerHeight = 0.0;

  // 是否显示状态栏/导航栏
  bool showStatusBar = true;
  bool showNavigationBar = true;

  // RepaintBoundary key（用于截图）
  final GlobalKey repaintKey = GlobalKey();

  // ContentTextView key（用于滚动和获取选中状态）
  final GlobalKey contentTextViewKey = GlobalKey();

  // TextPageFactory（对应原项目的 pageFactory）
  late TextPageFactory pageFactory;

  // DataSource（TextPageFactory 的数据源）
  late DataSource _dataSource;

  // 公开 getter 供外部访问
  TextPage get currentPage => textPage;

  /// 获取当前书籍（对应原项目 ReadBook.book）
  Book? get book {
    return ref.watch(readBookProvider).book;
  }

  @override
  void initState() {
    super.initState();
    textPage = TextPage();

    // 初始化 DataSource 和 TextPageFactory
    _dataSource = _ReadBookDataSource(this, ref);
    pageFactory = TextPageFactory(_dataSource);
  }

  /// 设置内容（对应原项目 Line 317-329）
  void setContent(TextPage page, {bool resetPageOffset = true}) {
    setState(() {
      textPage = page;

      if (widget.isMainView && !widget.isScroll) {
        setProgress(page);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          setProgress(page);
        });
      }

      if (resetPageOffset) {
        _resetPageOffset();
      }
    });
  }

  /// 重置滚动位置（对应原项目 Line 345-347）
  void _resetPageOffset() {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      (state as dynamic).resetPageOffset();
    }
  }

  /// 设置进度信息（对应原项目 Line 352-368）
  void setProgress(TextPage page) {
    // 触发 UI 更新，_buildFooter 中的 Consumer 会重新获取最新数据
    setState(() {});

    debugPrint(
      'PageView.setProgress - '
      '章节: ${page.title}, '
      '进度: ${page.readProgress}',
    );
  }

  /// 更新时间信息（对应原项目 Line 288-291）
  void updateTime() {
    setState(() {}); // 触发重绘，_buildHeader 会重新获取当前时间
  }

  /// 更新电池信息（对应原项目 Line 296-302）
  void updateBattery(int batteryLevel) {
    setState(() {
      battery = batteryLevel;
    });
  }

  /// 设置自动翻页（对应原项目 Line 370-372）
  void setAutoPager(dynamic autoPager) {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      (state as dynamic).setAutoPager(autoPager);
    }
  }

  /// 设置滚动模式（对应原项目 Line 378-381）
  void setIsScroll(bool value) {
    setState(() {
      // isScroll = value;
    });
  }

  /// 滚动事件（对应原项目 Line 386-388）
  void scroll(int offset) {
    // 对应原项目: binding.contentTextView.scroll(offset)
    final state = contentTextViewKey.currentState;
    if (state != null) {
      // 调用 ContentTextView 的 scroll 方法
      // 由于 _ContentTextViewState 是私有的，这里使用 dynamic
      (state as dynamic).scroll(offset);
    }
  }

  /// 更新选择功能（对应原项目 Line 393-395）
  void updateSelectAble(bool selectAble) {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      (state as dynamic).updateSelectAble(selectAble);
    }
  }

  /// 取消选择（对应原项目 PageView.cancelSelect）
  void cancelSelect() {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      (state as dynamic).cancelSelect();
    }
  }

  /// 单击事件（对应原项目 Line 401-403）
  bool onClick(double x, double y) {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      return (state as dynamic).click(x, y - headerHeight);
    }
    return false;
  }

  /// 长按事件（对应原项目 Line 408-413）
  void longPress(double x, double y, void Function(TextPos textPos) select) {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      (state as dynamic).longPress(x, y - headerHeight, select);
    }
  }

  /// 选择文本（对应原项目 Line 418-423）
  void selectText(double x, double y, void Function(TextPos textPos) select) {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      (state as dynamic).selectText(x, y - headerHeight, select);
    }
  }

  /// 获取当前可见页面（对应原项目 Line 425-427）
  TextPage getCurVisiblePage() {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      return (state as dynamic).getCurVisiblePage();
    }
    return textPage;
  }

  /// 获取朗读位置（对应原项目 Line 429-431）
  Pair<int, dynamic>? getReadAloudPos() {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      return (state as dynamic).getReadAloudPos();
    }
    return null;
  }

  /// 标记为主视图（对应原项目 Line 433-436）
  void markAsMainView() {
    setState(() {
      // isMainView = true;
    });
  }

  /// 创建书签（对应原项目 Line 490-492）
  dynamic createBookmark() {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      return (state as dynamic).createBookmark();
    }
    return null;
  }

  /// 获取选中文字（对应原项目 Line 500）
  String get selectedText {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      return (state as dynamic).selectedText;
    }
    return '';
  }

  /// 获取选择起始位置（对应原项目 Line 502）
  TextPos? get selectStartPos {
    final state = contentTextViewKey.currentState;
    if (state != null) {
      return (state as dynamic).selectStartPos;
    }
    return null;
  }

  /// 移动选择起始位置（对应原项目 ContentTextView Line 498-500）
  void selectStartMoveIndex(TextPos textPos) {
    // 对应原项目: selectStartMoveIndex(textPos.relativePagePos, textPos.lineIndex, textPos.columnIndex)
    final state = contentTextViewKey.currentState;
    if (state != null) {
      // 调用 ContentTextView 的 selectStartMoveIndex 方法
      (state as dynamic).selectStartMoveIndex(
        textPos.relativePagePos,
        textPos.lineIndex,
        textPos.columnIndex,
      );
    }
  }

  /// 移动选择结束位置（对应原项目 ContentTextView Line 522-524）
  void selectEndMoveIndex(TextPos textPos) {
    // 对应原项目: selectEndMoveIndex(textPos.relativePagePos, textPos.lineIndex, textPos.columnIndex)
    final state = contentTextViewKey.currentState;
    if (state != null) {
      // 调用 ContentTextView 的 selectEndMoveIndex 方法
      (state as dynamic).selectEndMoveIndex(
        textPos.relativePagePos,
        textPos.lineIndex,
        textPos.columnIndex,
      );
    }
  }

  /// 截取页面图像（对应原项目 ViewExtensions.kt Line 189-195）
  ///
  /// 使用 RepaintBoundary + toImage() 将 Widget 渲染为 Picture
  Future<void> screenshot(dynamic canvasRecorder) async {
    try {
      final renderObject = repaintKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) return;

      final image = await renderObject.toImage(pixelRatio: 1.0);

      // 将 image 绘制到 canvasRecorder
      if (canvasRecorder is ui.PictureRecorder) {
        final canvas = Canvas(canvasRecorder);
        final paint = Paint();
        canvas.drawImage(image, Offset.zero, paint);
      }

      // 释放 image 资源
      image.dispose();
    } catch (e) {
      debugPrint('Screenshot error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      key: repaintKey,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 计算 header/footer 高度
          headerHeight = showStatusBar ? 24.0 : 0.0; // 状态栏高度
          footerHeight = 0.0; // 导航栏高度

          return Container(
            decoration: BoxDecoration(
              // 从 ReadBookConfig 获取背景配置
              color: _getBackgroundColor(),
              // 背景图片支持（对应原项目 ReadBookConfig.bg）
              image: ReadBookConfig.instance.backgroundImage != null
                  ? DecorationImage(
                      image: AssetImage(
                        ReadBookConfig.instance.backgroundImage!,
                      ),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: Column(
              children: [
                // 状态栏占位
                if (showStatusBar) SizedBox(height: headerHeight),

                // Header 区域（标题、时间、电池等）
                _buildHeader(),

                // 分隔线
                if (!showStatusBar) Divider(height: 1, thickness: 1),

                // 主要内容区域
                Expanded(
                  child: ContentTextView(
                    key: contentTextViewKey,
                    textPage: textPage,
                    isMainView: widget.isMainView,
                    isScroll: widget.isScroll,
                    callBack: _buildCallBack(),
                  ),
                ),

                // Footer 区域（页码、进度等）
                _buildFooter(),

                // 导航栏占位
                if (showNavigationBar) SizedBox(height: footerHeight),
              ],
            ),
          );
        },
      ),
    );
  }

  /// 构建 Header（对应原项目 Line 80-122）
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 左侧：章节标题
          Expanded(
            child: Text(
              textPage.title,
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),

          // 中间：时间
          Text(
            _formatTime(DateTime.now()),
            style: const TextStyle(fontSize: 12),
          ),

          // 右侧：电池
          Text('$battery%', style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  /// 构建 Footer（对应原项目 Line 80-122）
  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 左侧：书籍名称（对应原项目 tvBookName）
          Expanded(
            child: Consumer(
              builder: (context, ref, child) {
                final bookName =
                    ref.watch(readBookProvider).book?.name ?? '未知书籍';
                return Text(
                  bookName,
                  style: const TextStyle(fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                );
              },
            ),
          ),

          // 中间：页码 + 总进度（对应原项目 tvPageAndTotal）
          Consumer(
            builder: (context, ref, child) {
              final readState = ref.watch(readBookProvider);
              final chapterIndex = readState.durChapterIndex;
              final chapterSize = readState.chapterList.length;
              final totalProgress = '$textPage.readProgress';

              return Text(
                '${textPage.index + 1}/${textPage.pageSize}  $totalProgress',
                style: const TextStyle(fontSize: 12),
              );
            },
          ),

          // 右侧：章节进度（对应原项目 tvTotalProgress1）
          Consumer(
            builder: (context, ref, child) {
              final readState = ref.watch(readBookProvider);
              final chapterIndex = readState.durChapterIndex;
              final chapterSize = readState.chapterList.length;

              return Text(
                '${chapterIndex + 1}/$chapterSize',
                style: const TextStyle(fontSize: 12),
              );
            },
          ),
        ],
      ),
    );
  }

  /// 格式化时间
  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  /// 获取背景颜色（对应原项目 ReadBookConfig.textColor）
  Color _getBackgroundColor() {
    // 从 ReadBookConfig 获取背景颜色配置
    final bgColorInt = ReadBookConfig.instance.backgroundColor;
    return Color(bgColorInt);
  }

  /// 构建 CallBack（对应原项目 ContentTextView 需要的回调）
  CallBack _buildCallBack() {
    return _PageViewCallBack(this, pageFactory: pageFactory);
  }
}

/// PageView 的 CallBack 实现
class _PageViewCallBack implements CallBack {
  final PageViewState pageViewState;
  final TextPageFactory _pageFactory;

  _PageViewCallBack(this.pageViewState, {required TextPageFactory pageFactory})
    : _pageFactory = pageFactory;

  @override
  int get headerHeight => pageViewState.headerHeight.toInt();

  @override
  double get visibleHeight {
    // 从实际布局计算可见高度（对应原项目 Line 60-65）
    // h1 = if (binding.vwStatusBar.isGone) 0 else binding.vwStatusBar.height
    // h2 = if (binding.llHeader.isGone) 0 else binding.llHeader.height
    // return h1 + h2 + binding.vwRoot.paddingTop

    final statusBarHeight = pageViewState.showStatusBar ? 24.0 : 0.0;
    final headerHeight = pageViewState.headerHeight;
    final footerHeight = pageViewState.footerHeight;

    // 使用 MediaQuery 获取屏幕高度并减去 header 和 footer
    final screenHeight = MediaQuery.of(pageViewState.context).size.height;
    return screenHeight - statusBarHeight - headerHeight - footerHeight;
  }

  @override
  TextPageFactory get pageFactory => _pageFactory;

  @override
  PageDelegate? get pageDelegate => null; // page_view.dart 不需要 PageDelegate，由 read_view.dart 管理

  Book? get book {
    // 从 PageViewState 获取当前书籍（对应原项目 ReadBook.book）
    return pageViewState.book;
  }

  @override
  bool get isScroll => pageViewState.widget.isScroll;

  @override
  bool get selectAble => false;

  @override
  bool get previewImageByClick => false;

  @override
  bool get isSelectingSearchResult => false;

  @override
  void upSelectedStart(double x, double y, double top) {}

  @override
  void upSelectedEnd(double x, double y) {}

  @override
  void onImageLongPress(double x, double y, String src) {}

  @override
  void onTextLongPress(TextPos textPos) {
    // 显示文本选择菜单（对应原项目 Line 219-223）
    final context = pageViewState.context;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final offset = renderBox.localToGlobal(Offset.zero);
    final size = renderBox.size;

    // 在异步操作前捕获 ScaffoldMessenger，避免跨 async gap 使用 BuildContext
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    showMenu<String>(
      context: context,
      position: RelativeRect.fromSize(
        Rect.fromLTWH(
          offset.dx + size.width / 2,
          offset.dy + size.height / 2,
          0,
          0,
        ),
        MediaQuery.of(context).size,
      ),
      items: [
        const PopupMenuItem(value: 'copy', child: Text('复制')),
        const PopupMenuItem(value: 'share', child: Text('分享')),
        const PopupMenuItem(value: 'search', child: Text('搜索')),
      ],
    ).then((value) {
      if (value == 'copy') {
        // 复制选中的文本到剪贴板
        final selectedText = getSelectedText();
        if (selectedText.isNotEmpty) {
          Clipboard.setData(ClipboardData(text: selectedText));
          // 使用预先捕获的 scaffoldMessenger，避免跨 async gap 使用 BuildContext
          scaffoldMessenger.showSnackBar(
            const SnackBar(
              content: Text('已复制到剪贴板'),
              duration: Duration(seconds: 1),
            ),
          );
        }
      } else if (value == 'share') {
        debugPrint('分享文本');
      } else if (value == 'search') {
        debugPrint('搜索文本');
      }
    });
  }

  @override
  void onButtonClick() {
    // 显示按钮点击提示（对应原项目 Line 237-240）
    ScaffoldMessenger.of(pageViewState.context).showSnackBar(
      const SnackBar(content: Text('按钮被点击'), duration: Duration(seconds: 1)),
    );
  }

  @override
  void onReviewClick({int count = 0}) {
    // 显示段评提示（对应原项目 Line 242-245）
    // 原项目中段评功能只是显示一个简单的 Toast "Button Pressed!"
    final context = pageViewState.context;

    // 使用 SnackBar 显示段评提示，与原项目 Toast 效果类似
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(count > 0 ? '段评按钮被点击 ($count 条评论)' : '段评按钮被点击'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  void onImageClick(String imageUrl) {
    // 显示图片预览对话框（对应原项目 PhotoDialog）
    showDialog(
      context: pageViewState.context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        child: GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: InteractiveViewer(
            child: Image.network(
              imageUrl,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return const Center(
                  child: Icon(
                    Icons.broken_image,
                    color: Colors.white,
                    size: 64,
                  ),
                );
              },
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Center(
                  child: CircularProgressIndicator(
                    value: loadingProgress.expectedTotalBytes != null
                        ? loadingProgress.cumulativeBytesLoaded /
                              loadingProgress.expectedTotalBytes!
                        : null,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void onCancelSelect() {}

  @override
  bool onLongScreenshotTouchEvent(dynamic event) => false;

  @override
  String getSelectedText() {
    // 通过 contentTextViewKey 获取 _ContentTextViewState（使用 dynamic）
    final state = pageViewState.contentTextViewKey.currentState;
    if (state == null) return '';

    // 使用 dynamic 调用 getSelectedText 方法
    // 由于 _ContentTextViewState 是私有的，我们无法直接引用它的类型
    try {
      return (state as dynamic).getSelectedText() as String;
    } catch (e) {
      debugPrint('Error calling getSelectedText: $e');
      return '';
    }
  }
}

/// 简单的 Pair 类（用于 getReadAloudPos 返回值）
class Pair<A, B> {
  final A first;
  final B second;

  Pair(this.first, this.second);
}

/// ReadBook 数据源实现（对应原项目的 DataSource）
///
/// 这个类将 ReadBook 的状态适配为 TextPageFactory 需要的 DataSource 接口
class _ReadBookDataSource implements DataSource {
  final PageViewState pageViewState;
  final WidgetRef ref; // 添加 ref 以访问 Riverpod Provider

  _ReadBookDataSource(this.pageViewState, this.ref);

  @override
  int get pageIndex => pageViewState.textPage.index;

  @override
  void setPageIndex(int index) {
    // 回收页面记录器（对应原项目 ReadBook.recycleRecorders Line 437-450）
    _recycleRecorders(pageViewState.textPage.index, index);

    // 调用 ReadBook.setPageIndex（对应原项目 ReadBook.setPageIndex Line 430-435）
    final readBookNotifier = ref.read(readBookProvider.notifier);
    readBookNotifier.setPageIndex(index);
  }

  /// 回收页面记录器（对应原项目 ReadBook.recycleRecorders Line 437-450）
  void _recycleRecorders(int beforeIndex, int afterIndex) {
    // 检查是否启用渲染优化（对应原项目 Line 438-440）
    if (!AppConfig.instance.optimizeRender) {
      return;
    }

    // 获取当前章节的 TextChapter
    final textChapter = pageViewState.textPage.textChapter;

    // 根据跳转方向回收特定页面的记录器（对应原项目 Line 443-448）
    if (afterIndex > beforeIndex) {
      // 向前跳转，回收前面的页面
      final page = textChapter.getPage(afterIndex - 2);
      page?.recycleRecorders();
    } else if (afterIndex < beforeIndex) {
      // 向后跳转，回收后面的页面
      final page = textChapter.getPage(afterIndex + 3);
      page?.recycleRecorders();
    }
  }

  @override
  TextChapter? get currentChapter {
    // 返回当前页面的 TextChapter（对应原项目 DataSource.currentChapter）
    return pageViewState.textPage.textChapter;
  }

  @override
  TextChapter? get prevChapter {
    // 对应原项目 ReadView.prevChapter Line 732-735
    // Flutter 架构：TextChapter 由 TextPageFactory 管理，不在此处返回
    // 原项目: return if (callBack.isInitFinish) ReadBook.textChapter(-1) else null
    return null;
  }

  @override
  TextChapter? get nextChapter {
    // 对应原项目 ReadView.nextChapter Line 727-730
    // Flutter 架构：TextChapter 由 TextPageFactory 管理，不在此处返回
    // 原项目: return if (callBack.isInitFinish) ReadBook.textChapter(1) else null
    return null;
  }

  @override
  String? get msg => null; // 暂无错误消息

  @override
  bool get isScroll => pageViewState.widget.isScroll;

  @override
  bool hasPrevChapter() {
    // 对应原项目 ReadView.hasPrevChapter Line 741-743
    // 检查是否有上一章：当前章节索引 > 0
    final readState = ref.read(readBookProvider);
    return readState.durChapterIndex > 0;
  }

  @override
  bool hasNextChapter() {
    // 对应原项目 ReadView.hasNextChapter Line 737-739
    // 检查是否有下一章：当前章节索引 < 总章节数 - 1
    final readState = ref.read(readBookProvider);
    return readState.durChapterIndex < readState.chapterList.length - 1;
  }

  @override
  void moveToNextChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    // 对应原项目 ReadBook.moveToNextChapter Line 334-360
    // 异步切换到下一章（不等待完成）
    ref.read(readBookProvider.notifier).moveToNextChapter(false);
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    // 对应原项目 ReadBook.moveToPrevChapter Line 393-420
    // 异步切换到上一章（不等待完成）
    ref.read(readBookProvider.notifier).moveToPrevChapter(false);
  }

  @override
  void upContent({required bool resetPageOffset}) {
    // 对应原项目 ReadView.upContent Line 565-587
    // 更新页面内容：重新获取当前页并设置
    final page = pageViewState.pageFactory.curPage;
    pageViewState.setContent(page, resetPageOffset: resetPageOffset);
  }
}
