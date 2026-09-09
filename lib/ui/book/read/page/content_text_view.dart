import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'entities/text_pos.dart';
import 'entities/text_page.dart';
import 'entities/column/text_column.dart';
import 'entities/column/image_column.dart';
import 'entities/column/button_column.dart';
import 'entities/column/review_column.dart';
import 'read_view.dart' show ReadViewCallBack; // 导入 ReadViewCallBack 接口
import 'page_view.dart' show Pair; // 导入 Pair 类
import 'provider/text_page_factory.dart'; // TextPageFactory
import 'provider/chapter_provider.dart'; // ChapterProvider
import 'delegate/page_delegate.dart'; // PageDelegate
import 'auto_pager.dart'; // AutoPager
import 'package:legava_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legava_flutter/helpers/book/book_help.dart'; // BookHelp
import 'package:legava_flutter/helpers/paint_pool.dart'; // PaintPool
import 'package:legava_flutter/models/image_provider.dart'; // ImageProviderManager
import 'package:legava_flutter/ui/widget/dialog/photo_dialog.dart'; // PhotoDialog
import 'package:legava_flutter/utils/app_i18n.dart';
// ReadBook
import 'package:legava_flutter/data/entities/bookmark.dart'; // Bookmark
import 'package:legava_flutter/data/entities/book.dart'; // Book

/// 选择手柄拖拽状态
enum _DraggingHandle { none, start, end }

/// 内容文本视图 - 对应原 Android 项目的 ContentTextView.kt
class ContentTextView extends StatefulWidget {
  final TextPage textPage;
  final double fontSize;
  final Color textColor;
  final double lineHeight;

  /// 选择手柄半径（对应原项目 cursorWidth = 24.dpToPx()）
  static const double handleRadius = 12.0;

  /// 选择手柄触摸命中区域半径
  static const double handleHitRadius = 24.0;

  const ContentTextView({
    super.key,
    required this.textPage,
    this.fontSize = 18.0,
    this.textColor = Colors.black,
    this.lineHeight = 1.5,
  });

  @override
  State<ContentTextView> createState() => _ContentTextViewState();
}

class _ContentTextViewState extends State<ContentTextView> {
  // 文本选择相关
  bool isSelecting = false;
  bool selectAble = true; // 对应原项目 Line 38，默认允许选择
  TextPos selectStart = TextPos(); // 对应原项目 Line 47
  TextPos selectEnd = TextPos(); // 对应原项目 Line 48

  // 选择手柄拖拽状态（对应原项目 ReadBookActivity.onTouch）
  _DraggingHandle _draggingHandle = _DraggingHandle.none;

  // 反转光标标志（对应原项目 Line 53-54）
  bool reverseStartCursor = false;
  bool reverseEndCursor = false;

  // 选择手柄位置缓存（用于绘制和命中检测）
  Offset? _startHandlePosition;
  Offset? _endHandlePosition;
  double? _startHandleTop;

  // CallBack 接口（对应原项目 Line 705-719）
  ContentTextViewCallBack? callBack;

  // 滚动偏移量（对应原项目 Line 59）
  int pageOffset = 0;

  // 自动翻页（对应原项目 Line 60）
  AutoPager? autoPager;

  // 可点击区域列表（用于按钮和段评的点击检测）
  final List<_ClickableArea> _clickableAreas = [];

  // 图片缓存（URL -> ui.Image）
  final Map<String, ui.Image> _imageCache = {};
  final Set<String> _loadingImages = {};
  // 图片流监听器引用追踪（用于 dispose 时正确 removeListener，避免内存泄漏）
  final Map<String, ImageStreamListener> _imageListeners = {};
  final Map<String, ImageStream> _imageStreams = {};

  /// 设置回调（对应原项目 ContentTextView.callBack setter）
  void setCallBack(ContentTextViewCallBack callback) {
    callBack = callback;
  }

  @override
  void dispose() {
    // 移除所有 ImageStream 监听器，避免 setState 在 Widget 销毁后被调用
    for (final entry in _imageListeners.entries) {
      final stream = _imageStreams[entry.key];
      stream?.removeListener(entry.value);
    }
    _imageListeners.clear();
    _imageStreams.clear();
    _imageCache.clear();
    _loadingImages.clear();
    super.dispose();
  }

  /// 异步加载图片（对齐原项目 ImageProvider.getImage）
  ///
  /// 原项目通过 BookHelp.getImage(book, src) 获取缓存文件路径，
  /// 然后解码为 Bitmap。Flutter 中需要：
  /// 1. 先尝试从本地缓存文件加载（对应原项目 BookHelp.getImage）
  /// 2. 如果本地文件不存在，使用 NetworkImage 加载并触发缓存
  ///
  /// [targetWidth] 为目标解码宽度（物理像素），通过 ResizeImage 限制解码尺寸，
  /// 对应原项目 Glide 自动降采样到目标 View 尺寸。
  Future<void> _loadImage(String imageUrl, {int? targetWidth}) async {
    if (_imageCache.containsKey(imageUrl) ||
        _loadingImages.contains(imageUrl)) {
      return; // 已缓存或正在加载
    }

    _loadingImages.add(imageUrl);

    try {
      // 获取当前书籍（对应原项目 ReadBook.book）
      final book = callBack?.book;
      if (book == null) {
        _loadingImages.remove(imageUrl);
        return;
      }

      // 通过 BookHelp.getImage 获取缓存文件路径（对应原项目 BookHelp.getImage）
      final cacheFile = await BookHelp.getImage(book, imageUrl);

      // 选择合适的 ImageProvider
      // 对应原项目: 如果缓存文件存在则从文件解码，否则返回 errorBitmap
      final ImageProvider<Object> imageProvider;
      if (await cacheFile.exists()) {
        // 本地缓存文件存在，使用 FileImage（对应原项目 BitmapUtils.decodeBitmap）
        imageProvider = FileImage(cacheFile);
      } else {
        // 缓存文件不存在，尝试网络加载并缓存（对应原项目 cacheImage 逻辑）
        // 对于本地书籍（EPUB等），BookHelp.getImage 返回的路径不存在时
        // 会由 ImageProviderManager.cacheImage 负责提取
        if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
          imageProvider = NetworkImage(imageUrl);
        } else {
          // 本地书籍图片（如 EPUB 内部图片），尝试通过 ImageProviderManager 加载
          final provider = await ImageProviderManager.getImage(
            book,
            imageUrl,
            0,
            null,
          );
          imageProvider = provider;
        }
      }

      // 使用 ResizeImage 限制解码尺寸，避免全分辨率解码浪费内存
      // （对应原项目 Glide 自动降采样到目标 View 尺寸）
      final effectiveProvider = (targetWidth != null && targetWidth > 0)
          ? ResizeImage(imageProvider, width: targetWidth)
          : imageProvider;

      final imageStream = effectiveProvider.resolve(ImageConfiguration.empty);

      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool synchronousCall) {
          if (!mounted) {
            _imageCache[imageUrl] = info.image;
            _loadingImages.remove(imageUrl);
            _imageListeners.remove(imageUrl);
            _imageStreams.remove(imageUrl);
            imageStream.removeListener(listener);
            return;
          }
          setState(() {
            _imageCache[imageUrl] = info.image;
            _loadingImages.remove(imageUrl);
          });
          _imageListeners.remove(imageUrl);
          _imageStreams.remove(imageUrl);
          imageStream.removeListener(listener);
        },
        onError: (dynamic exception, StackTrace? stackTrace) {
          if (!mounted) {
            _loadingImages.remove(imageUrl);
            _imageListeners.remove(imageUrl);
            _imageStreams.remove(imageUrl);
            imageStream.removeListener(listener);
            return;
          }
          setState(() {
            _loadingImages.remove(imageUrl);
          });
          _imageListeners.remove(imageUrl);
          _imageStreams.remove(imageUrl);
          imageStream.removeListener(listener);
          debugPrint('Image load error: $exception');
        },
      );
      _imageListeners[imageUrl] = listener;
      _imageStreams[imageUrl] = imageStream;
      imageStream.addListener(listener);
    } catch (e) {
      _loadingImages.remove(imageUrl);
      debugPrint('Image load exception: $e');
    }
  }

  /// 预加载页面中的图片
  void _preloadImages(TextPage page) {
    // 获取设备像素比，用于计算图片解码目标宽度（物理像素）
    // 对应原项目 Glide 根据 View 尺寸自动降采样
    final dpr = MediaQuery.devicePixelRatioOf(context);
    for (final textLine in page.textLines) {
      for (final column in textLine.columns) {
        if (column is ImageColumn) {
          // 显示宽度（逻辑像素 column.end - column.start）× DPR = 物理像素
          final displayWidth = ((column.end - column.start) * dpr).round();
          _loadImage(column.imageUrl, targetWidth: displayWidth);
        }
      }
    }
  }

  /// 获取相对页面（对应原项目 ContentTextView.relativePage）
  TextPage? getRelativePage(int relativePagePos) {
    // 对应原项目 Line 243-254
    if (callBack is ReadViewCallBack) {
      final readView = callBack as ReadViewCallBack;
      if (relativePagePos == -1) {
        return readView.prevPage?.currentPage;
      } else if (relativePagePos == 0) {
        return readView.curPage?.currentPage;
      } else if (relativePagePos == 1) {
        return readView.nextPage?.currentPage;
      }
    }
    return null;
  }

  /// 长按事件（对应原项目 ContentTextView.onLongClick）
  void longPress(double x, double y, void Function(TextPos textPos) onSelect) {
    setState(() {
      isSelecting = true;
    });

    // 将屏幕坐标转换为文本位置（对应原项目 Line 368-420）
    final textPos = _touchRough(x, y);

    if (textPos != null) {
      onSelect(textPos);
    }
  }

  /// 选择文本（对应原项目 ContentTextView.selectText）
  void selectText(double x, double y, void Function(TextPos textPos) onSelect) {
    // 将屏幕坐标转换为文本位置（对应原项目 Line 259-270）
    final textPos = _touchRough(x, y);

    if (textPos != null) {
      // 标记为选中状态
      final textPage = getRelativePage(textPos.relativePagePos);
      if (textPage != null && textPos.lineIndex < textPage.textLines.length) {
        final textLine = textPage.textLines[textPos.lineIndex];
        if (textPos.columnIndex < textLine.columns.length) {
          final column = textLine.columns[textPos.columnIndex];
          if (column is TextColumn) {
            column.selected = true;
          }
        }
      }
      onSelect(textPos);
    }
  }

  /// 取消选择（对应原项目 ContentTextView Line 572-592）
  void cancelSelect({bool clearSearchResult = false}) {
    final last = callBack?.isScroll == true ? 2 : 0;

    for (var relativePos = 0; relativePos <= last; relativePos++) {
      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      for (final textLine in textPage.textLines) {
        for (final column in textLine.columns) {
          if (column is TextColumn) {
            column.selected = false;
            if (clearSearchResult) {
              column.isSearchResult = false;
              textPage.searchResult.remove(column);
            }
          }
        }
      }
    }

    setState(() {
      selectStart.reset();
      selectEnd.reset();
      isSelecting = false;
    });

    callBack?.onCancelSelect();
  }

  /// 滚动事件（对应原项目 ContentTextView Line 138-170）
  void scroll(int offset) {
    pageOffset += offset;

    // 边界检查和翻页逻辑（对齐原项目 Line 143-168）
    final pageFactory = callBack?.pageFactory;
    final pageDelegate = callBack?.pageDelegate;

    if (pageFactory == null) {
      // 如果没有 pageFactory，直接返回
      setState(() {});
      return;
    }

    final currentPageHeight = widget.textPage.height.toInt();

    // 检查是否到达第一页的顶部
    if (!pageFactory.hasPrev() && pageOffset > 0) {
      pageOffset = 0;
      pageDelegate?.abortAnim();
    }
    // 检查是否到达最后一页的底部
    else if (!pageFactory.hasNext() &&
        pageOffset < 0 &&
        pageOffset + currentPageHeight < ChapterProvider.visibleHeight) {
      final newOffset = (ChapterProvider.visibleHeight - currentPageHeight);
      pageOffset = newOffset < 0 ? newOffset : 0;
      pageDelegate?.abortAnim();
    }
    // 向上滚动超过当前页，需要翻到上一页
    else if (pageOffset > 0) {
      if (pageFactory.moveToPrev(upContent: true)) {
        pageOffset -= currentPageHeight;
      } else {
        pageOffset = 0;
        pageDelegate?.abortAnim();
      }
    }
    // 向下滚动超过当前页，需要翻到下一页
    else if (pageOffset < -currentPageHeight) {
      if (pageFactory.moveToNext(upContent: true)) {
        pageOffset += currentPageHeight;
      } else {
        pageOffset = -currentPageHeight;
        pageDelegate?.abortAnim();
      }
    }

    setState(() {});
  }

  /// 重置滚动位置（对应原项目 ContentTextView Line 204-206）
  void resetPageOffset() {
    setState(() {
      pageOffset = 0;
    });
  }

  /// 单击事件（对应原项目 ContentTextView Line 233-254）
  bool click(double x, double y) {
    var handled = false;

    final textPos = _touchRough(x, y);
    if (textPos != null) {
      final textPage = getRelativePage(textPos.relativePagePos);
      if (textPage != null && textPos.lineIndex < textPage.textLines.length) {
        final textLine = textPage.textLines[textPos.lineIndex];
        if (textPos.columnIndex < textLine.columns.length) {
          final column = textLine.columns[textPos.columnIndex];

          // 处理按钮点击
          if (column is ButtonColumn) {
            column.onTap?.call();
            handled = true;
          }
          // 处理段评点击（对应原项目 ContentTextView Line 242-245）
          else if (column is ReviewColumn) {
            // 对齐原项目 ContentTextView.kt Line 242-244: toastOnUi("Button Pressed!")
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Button Pressed!'),
                duration: Duration(seconds: 1),
              ),
            );
            handled = true;
          }
          // 处理图片点击（对应原项目 ContentTextView Line 247-250）
          else if (column is ImageColumn) {
            // 检查是否启用点击图片预览
            if (AppConfig.instance.previewImageByClick) {
              // 显示图片预览对话框
              showDialog(
                context: context,
                builder: (dialogContext) => PhotoDialog(src: column.imageUrl),
              );
            } else {
              // 如果未启用预览，调用 onImageLongPress（可能是长按保存图片等）
              callBack?.onImageLongPress(x, y, column.imageUrl);
            }
            handled = true;
          }
        }
      }
    }

    return handled;
  }

  /// 获取当前可见页面（对应原项目 ContentTextView Line 426-450）
  TextPage getCurVisiblePage() {
    for (var relativePos = 0; relativePos <= 2; relativePos++) {
      final relativeOffset = _getRelativeOffset(relativePos);

      if (relativePos > 0) {
        // 滚动翻页模式下检查边界
        if (callBack?.isScroll != true) break;
        if (relativeOffset >= widget.textPage.height) break;
      }

      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      // 返回第一个可见的页面
      return textPage;
    }

    return widget.textPage;
  }

  /// 获取朗读位置（对应原项目 ContentTextView Line 452-479）
  Pair<int, dynamic>? getReadAloudPos() {
    for (var relativePos = 0; relativePos <= 2; relativePos++) {
      final relativeOffset = _getRelativeOffset(relativePos);

      if (relativePos > 0) {
        // 滚动翻页模式下检查边界
        if (callBack?.isScroll != true) break;
        if (relativeOffset >= widget.textPage.height) break;
      }

      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      final lines = textPage.textLines;
      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        final textLine = lines[lineIndex];

        // 找到第一个非空行
        if (textLine.columns.isNotEmpty) {
          return Pair<int, dynamic>(relativePos, textLine);
        }
      }
    }

    return null;
  }

  /// 创建书签（对应原项目 ContentTextView Line 637-651）
  Bookmark? createBookmark() {
    // 检查是否有选中的文本
    if (!selectStart.isSelected()) return null;

    // 获取相对页面
    final page = getRelativePage(selectStart.relativePagePos);
    if (page == null) return null;

    // 获取 TextChapter
    final chapter = page.textChapter;

    // 获取当前书籍（通过 CallBack）
    final book = callBack?.book;
    if (book == null) return null;

    // 创建书签并设置属性（对齐原项目 Line 641-647）
    return book.createBookMark()
      ..chapterIndex = page.chapterIndex
      ..chapterPos =
          chapter.getReadLength(page.index) +
          page.getPosByLineColumn(
            selectStart.lineIndex,
            selectStart.columnIndex,
          )
      ..chapterName = chapter.title
      ..bookText = getSelectedText();
  }

  /// 获取选中文字（对应原项目 ContentTextView Line 653-668）
  String get selectedText {
    if (!selectStart.isSelected() || !selectEnd.isSelected()) {
      return '';
    }

    final buffer = StringBuffer();
    final last = callBack?.isScroll == true ? 2 : 0;

    for (var relativePos = 0; relativePos <= last; relativePos++) {
      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      for (
        var lineIndex = 0;
        lineIndex < textPage.textLines.length;
        lineIndex++
      ) {
        final textLine = textPage.textLines[lineIndex];

        for (
          var charIndex = 0;
          charIndex < textLine.columns.length;
          charIndex++
        ) {
          final column = textLine.columns[charIndex];
          if (column is TextColumn && column.selected) {
            buffer.write(column.charData);
          }
        }
      }
    }

    return buffer.toString();
  }

  /// 获取选择起始位置（对应原项目 ContentTextView Line 47）
  TextPos? get selectStartPos {
    if (selectStart.isSelected()) {
      return selectStart;
    }
    return null;
  }

  /// 设置自动翻页（对应原项目 ContentTextView Line 669-671）
  void setAutoPager(AutoPager? autoPager) {
    this.autoPager = autoPager;
  }

  /// 更新选择功能（对应原项目 ContentTextView Line 38）
  void updateSelectAble(bool selectAble) {
    setState(() {
      this.selectAble = selectAble;
    });
  }

  /// 移动选择起始位置（对应原项目 ContentTextView Line 480-500）
  void selectStartMoveIndex(int relativePagePos, int lineIndex, int charIndex) {
    // 对应原项目 Line 485-494
    setState(() {
      selectStart.relativePagePos = relativePagePos;
      selectStart.lineIndex = lineIndex;
      selectStart.columnIndex = charIndex < 0 ? 0 : charIndex;
    });

    // 获取目标文本行和列（对应原项目 Line 488-494）
    final textPage = getRelativePage(relativePagePos);
    if (textPage == null || lineIndex >= textPage.textLines.length) return;

    final textLine = textPage.textLines[lineIndex];
    if (charIndex >= textLine.columns.length) return;

    final textColumn = textLine.getColumn(charIndex);
    // getColumn 永远返回非空值（超出范围时返回 last），无需 null 检查

    // 计算坐标并更新 UI（对应原项目 Line 490-494）
    final relativeOffset = _getRelativeOffset(relativePagePos);
    final x = charIndex < textLine.columns.length
        ? textColumn.start
        : textColumn.end;
    final y = textLine.lineBottom + relativeOffset;
    final top = textLine.lineTop + relativeOffset;

    callBack?.upSelectedStart(x, y, top);

    // 更新选中字符高亮
    upSelectChars();
  }

  /// 移动选择结束位置（对应原项目 ContentTextView Line 505-524）
  void selectEndMoveIndex(int relativePagePos, int lineIndex, int charIndex) {
    // 对应原项目 Line 510-519
    setState(() {
      selectEnd.relativePagePos = relativePagePos;
      selectEnd.lineIndex = lineIndex;

      // 获取目标文本行（对应原项目 Line 512）
      final textPage = getRelativePage(relativePagePos);
      if (textPage != null && lineIndex < textPage.textLines.length) {
        final textLine = textPage.textLines[lineIndex];
        selectEnd.columnIndex = charIndex > textLine.columns.length - 1
            ? textLine.columns.length - 1
            : charIndex;
      } else {
        selectEnd.columnIndex = charIndex;
      }
    });

    // 计算坐标并更新 UI（对应原项目 Line 514-518）
    final textPage = getRelativePage(relativePagePos);
    if (textPage != null && lineIndex < textPage.textLines.length) {
      final textLine = textPage.textLines[lineIndex];
      final textColumn = textLine.getColumn(charIndex);

      // getColumn 永远返回非空值（超出范围时返回 last）
      final relativeOffset = _getRelativeOffset(relativePagePos);
      final x = charIndex > -1 ? textColumn.end : textColumn.start;
      final y = textLine.lineBottom + relativeOffset;

      callBack?.upSelectedEnd(x, y);
    }

    // 调用 upSelectChars 更新选中字符高亮
    upSelectChars();
  }

  /// 开始选择符移动（对应原项目 ContentTextView Line 275-294）
  void selectStartMove(double x, double y) {
    final textPos = _touchRough(x, y);
    if (textPos == null) return;

    if (selectStart.compare(textPos) == 0) {
      return;
    }
    if (textPos.compare(selectEnd) <= 0) {
      selectStartMoveIndex(
        textPos.relativePagePos,
        textPos.lineIndex,
        textPos.columnIndex,
      );
    } else {
      // 拖过结束位置，尝试反转（对应原项目 Line 283-293）
      final adjustedPos = _touchRough(
        x - 2 * ContentTextView.handleRadius,
        y,
      );
      if (adjustedPos != null && adjustedPos.compare(selectEnd) > 0) {
        reverseStartCursor = true;
        reverseEndCursor = false;
        selectEnd.columnIndex++;
        selectStartMoveIndex(
          selectEnd.relativePagePos,
          selectEnd.lineIndex,
          selectEnd.columnIndex,
        );
        selectEndMoveIndex(
          adjustedPos.relativePagePos,
          adjustedPos.lineIndex,
          adjustedPos.columnIndex,
        );
      }
    }
  }

  /// 结束选择符移动（对应原项目 ContentTextView Line 299-318）
  void selectEndMove(double x, double y) {
    final textPos = _touchRough(x, y);
    if (textPos == null) return;

    if (textPos.compare(selectEnd) == 0) {
      return;
    }
    if (textPos.compare(selectStart) >= 0) {
      selectEndMoveIndex(
        textPos.relativePagePos,
        textPos.lineIndex,
        textPos.columnIndex,
      );
    } else {
      // 拖过开始位置，尝试反转（对应原项目 Line 307-316）
      final adjustedPos = _touchRough(
        x + 2 * ContentTextView.handleRadius,
        y,
      );
      if (adjustedPos != null && adjustedPos.compare(selectStart) < 0) {
        reverseEndCursor = true;
        reverseStartCursor = false;
        selectStart.columnIndex--;
        selectEndMoveIndex(
          selectStart.relativePagePos,
          selectStart.lineIndex,
          selectStart.columnIndex,
        );
        selectStartMoveIndex(
          adjustedPos.relativePagePos,
          adjustedPos.lineIndex,
          adjustedPos.columnIndex,
        );
      }
    }
  }

  /// 重置反转光标标志（对应原项目 ContentTextView Line 567-570）
  void resetReverseCursor() {
    reverseStartCursor = false;
    reverseEndCursor = false;
  }

  /// 获取选中文字（对应原项目 ContentTextView Line 594-635）
  /// 完整版，包含段落换行处理
  String getSelectedText() {
    if (!selectStart.isSelected() || !selectEnd.isSelected()) {
      return '';
    }

    final buffer = StringBuffer();
    final textPos = TextPos();

    for (
      var relativePos = selectStart.relativePagePos;
      relativePos <= selectEnd.relativePagePos;
      relativePos++
    ) {
      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      textPos.relativePagePos = relativePos;

      for (
        var lineIndex = 0;
        lineIndex < textPage.textLines.length;
        lineIndex++
      ) {
        textPos.lineIndex = lineIndex;
        final textLine = textPage.textLines[lineIndex];

        for (
          var charIndex = 0;
          charIndex < textLine.columns.length;
          charIndex++
        ) {
          textPos.columnIndex = charIndex;
          final column = textLine.columns[charIndex];
          final compareStart = textPos.compare(selectStart);
          final compareEnd = textPos.compare(selectEnd);

          if (column is TextColumn) {
            if (compareStart == -1) {
              // 在选择起始位置之前
              if (selectStart.columnIndex == textLine.columns.length &&
                  charIndex == textLine.columns.length - 1) {
                buffer.write('\n');
              }
            } else if (compareEnd == 1) {
              // 在选择结束位置之后
              if (selectEnd.columnIndex == -1 && charIndex == 0) {
                buffer.write('\n');
              }
            } else if (compareStart >= 0 && compareEnd <= 0) {
              // 在选择范围内
              buffer.write(column.charData);
              if (textLine.isParagraphEnd &&
                  charIndex == textLine.columns.length - 1 &&
                  compareEnd != 0) {
                buffer.write('\n');
              }
            }
          }
        }
      }
    }

    return buffer.toString();
  }

  /// 计算选择起始手柄位置（对应原项目 upSelectedStart）
  Offset? _getStartHandlePosition() {
    if (!selectStart.isSelected()) return null;

    final textPage = getRelativePage(selectStart.relativePagePos);
    if (textPage == null || selectStart.lineIndex >= textPage.textLines.length) {
      return null;
    }

    final textLine = textPage.textLines[selectStart.lineIndex];
    final relativeOffset = _getRelativeOffset(selectStart.relativePagePos);

    double x;
    if (selectStart.columnIndex < textLine.columns.length) {
      final column = textLine.getColumn(selectStart.columnIndex);
      x = column.start;
    } else if (textLine.columns.isNotEmpty) {
      x = textLine.columns.last.end;
    } else {
      return null;
    }

    final y = textLine.lineBottom + relativeOffset;
    _startHandleTop = textLine.lineTop + relativeOffset;

    return Offset(x, y);
  }

  /// 计算选择结束手柄位置（对应原项目 upSelectedEnd）
  Offset? _getEndHandlePosition() {
    if (!selectEnd.isSelected()) return null;

    final textPage = getRelativePage(selectEnd.relativePagePos);
    if (textPage == null || selectEnd.lineIndex >= textPage.textLines.length) {
      return null;
    }

    final textLine = textPage.textLines[selectEnd.lineIndex];
    final relativeOffset = _getRelativeOffset(selectEnd.relativePagePos);

    double x;
    if (selectEnd.columnIndex > -1 && selectEnd.columnIndex < textLine.columns.length) {
      final column = textLine.getColumn(selectEnd.columnIndex);
      x = column.end;
    } else if (selectEnd.columnIndex >= textLine.columns.length && textLine.columns.isNotEmpty) {
      x = textLine.columns.last.end;
    } else if (textLine.columns.isNotEmpty) {
      x = textLine.columns.first.start;
    } else {
      return null;
    }

    final y = textLine.lineBottom + relativeOffset;

    return Offset(x, y);
  }

  /// 检测触摸点是否命中选择手柄
  _DraggingHandle _hitTestHandle(Offset position) {
    if (!isSelecting) return _DraggingHandle.none;

    // 检测起始手柄
    final startPos = _startHandlePosition;
    if (startPos != null) {
      final handleCenter = Offset(
        startPos.dx - ContentTextView.handleRadius,
        startPos.dy + ContentTextView.handleRadius,
      );
      if ((position - handleCenter).distance <= ContentTextView.handleHitRadius) {
        return _DraggingHandle.start;
      }
    }

    // 检测结束手柄
    final endPos = _endHandlePosition;
    if (endPos != null) {
      final handleCenter = Offset(
        endPos.dx + ContentTextView.handleRadius,
        endPos.dy + ContentTextView.handleRadius,
      );
      if ((position - handleCenter).distance <= ContentTextView.handleHitRadius) {
        return _DraggingHandle.end;
      }
    }

    return _DraggingHandle.none;
  }

  /// 更新选中字符高亮（对应原项目 ContentTextView Line 526-553）
  void upSelectChars() {
    if (!selectStart.isSelected() && !selectEnd.isSelected()) {
      return;
    }

    final textPos = TextPos();
    final last = callBack?.isScroll == true ? 2 : 0;

    for (var relativePos = 0; relativePos <= last; relativePos++) {
      textPos.relativePagePos = relativePos;

      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      for (
        var lineIndex = 0;
        lineIndex < textPage.textLines.length;
        lineIndex++
      ) {
        textPos.lineIndex = lineIndex;
        final textLine = textPage.textLines[lineIndex];

        for (
          var charIndex = 0;
          charIndex < textLine.columns.length;
          charIndex++
        ) {
          textPos.columnIndex = charIndex;
          final column = textLine.getColumn(charIndex);

          if (column is TextColumn) {
            final compareStart = textPos.compare(selectStart);
            final compareEnd = textPos.compare(selectEnd);
            column.selected = compareStart >= 0 && compareEnd <= 0;
            column.isSearchResult =
                column.selected && (callBack?.isSelectingSearchResult ?? false);

            if (column.isSearchResult) {
              textPage.searchResult.add(column);
            }
          }
        }
      }
    }

    // 触发重绘
    setState(() {});
  }

  /// 获取相对偏移量（对应原项目 Line 653-659）
  double _getRelativeOffset(int relativePos) {
    if (relativePos == 0) {
      return pageOffset.toDouble();
    } else if (relativePos == 1) {
      return pageOffset + widget.textPage.height;
    } else {
      // relativePos == 2
      final nextPage = getRelativePage(1);
      return pageOffset + widget.textPage.height + (nextPage?.height ?? 0);
    }
  }

  /// 触摸检测（对应原项目 Line 368-420）
  /// 将屏幕坐标 (x, y) 转换为 TextPos
  TextPos? _touchRough(double x, double y, {double? canvasWidth}) {
    final last = callBack?.isScroll == true ? 2 : 0;

    for (var relativePos = 0; relativePos <= last; relativePos++) {
      final relativeOffset = _getRelativeOffset(relativePos);

      // 滚动翻页模式下，relativePos > 0 时需要检查边界
      if (relativePos > 0) {
        if (!callBack!.isScroll) return null;
        if (relativeOffset >= widget.textPage.height) return null;
      }

      final textPage = getRelativePage(relativePos);
      if (textPage == null) continue;

      for (
        var lineIndex = 0;
        lineIndex < textPage.textLines.length;
        lineIndex++
      ) {
        final textLine = textPage.textLines[lineIndex];

        // 检查 Y 坐标是否在此行内（对应原项目 Line 390）
        if (textLine.isTouchY(y, relativeOffset)) {
          // 双页模式处理（对应原项目 Line 391-398）
          if (textPage.doublePage) {
            // 双页模式下，使用 Canvas 宽度的一半作为分界线
            final halfWidth =
                canvasWidth ?? 400.0; // 默认值，实际应从 CustomPainter 的 size.width 获取
            if (textLine.isLeftLine && x > halfWidth) {
              continue; // 左页但触摸在右半部分，跳过
            }
            if (!textLine.isLeftLine && x < halfWidth) {
              continue; // 右页但触摸在左半部分，跳过
            }
          }

          final columns = textLine.columns;

          // 遍历列，查找触摸的字符（对应原项目 Line 401-411）
          for (var charIndex = 0; charIndex < columns.length; charIndex++) {
            final column = columns[charIndex];
            if (column is TextColumn && column.isTouch(x)) {
              return TextPos(
                relativePagePos: relativePos,
                lineIndex: lineIndex,
                columnIndex: charIndex,
              );
            }
          }

          // 如果未找到精确匹配，返回行首或行尾（对应原项目 Line 412-420）
          final isLast = columns.isNotEmpty && columns.first.start < x;
          final charIndex = isLast ? columns.length : -1;

          return TextPos(
            relativePagePos: relativePos,
            lineIndex: lineIndex,
            columnIndex: charIndex,
          );
        }
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    // 对应原项目 Line 95-124: onDraw + drawPage
    // Flutter 实现：使用 CustomPaint 绘制文本和选择高亮，并支持点击交互

    // 清空可点击区域列表（每次重绘前重新计算）
    _clickableAreas.clear();

    // 预加载当前页面的图片
    _preloadImages(widget.textPage);

    // 更新手柄位置缓存
    _startHandlePosition = _getStartHandlePosition();
    _endHandlePosition = _getEndHandlePosition();

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTapDown: (details) {
            _handleTap(details.localPosition, constraints.maxWidth);
          },
          onPanStart: (details) {
            _handlePanStart(details.localPosition);
          },
          onPanUpdate: (details) {
            _handlePanUpdate(details.localPosition);
          },
          onPanEnd: (details) {
            _handlePanEnd();
          },
          child: CustomPaint(
            painter: _ContentTextViewPainter(
              textPage: widget.textPage,
              fontSize: widget.fontSize,
              textColor: widget.textColor,
              lineHeight: widget.lineHeight,
              selectStart: selectStart,
              selectEnd: selectEnd,
              isSelecting: isSelecting,
              // 复用 PaintPool.selectedPaint，避免每次重建创建新 Paint
              selectedPaint: PaintPool.selectedPaint,
              canvasWidth: constraints.maxWidth,
              clickableAreas: _clickableAreas,
              callBack: callBack, // 传递回调接口
              imageCache: _imageCache, // 传递图片缓存
              startHandlePosition: _startHandlePosition,
              endHandlePosition: _endHandlePosition,
              startHandleTop: _startHandleTop,
            ),
            size: Size(constraints.maxWidth, constraints.maxHeight),
          ),
        );
      },
    );
  }

  /// 处理拖拽开始（选择手柄）
  void _handlePanStart(Offset position) {
    final hitHandle = _hitTestHandle(position);
    if (hitHandle != _DraggingHandle.none) {
      _draggingHandle = hitHandle;
    }
  }

  /// 处理拖拽更新（选择手柄移动）
  void _handlePanUpdate(Offset position) {
    if (_draggingHandle == _DraggingHandle.none) return;

    setState(() {
      if (_draggingHandle == _DraggingHandle.start) {
        if (!reverseStartCursor) {
          selectStartMove(position.dx, position.dy);
        } else {
          selectEndMove(position.dx, position.dy);
        }
      } else if (_draggingHandle == _DraggingHandle.end) {
        if (!reverseEndCursor) {
          selectEndMove(position.dx, position.dy);
        } else {
          selectStartMove(position.dx, position.dy);
        }
      }
    });
  }

  /// 处理拖拽结束（选择手柄释放）
  void _handlePanEnd() {
    if (_draggingHandle != _DraggingHandle.none) {
      _draggingHandle = _DraggingHandle.none;
      resetReverseCursor();
      // 更新手柄位置缓存
      _startHandlePosition = _getStartHandlePosition();
      _endHandlePosition = _getEndHandlePosition();
      setState(() {});
    }
  }

  /// 处理点击事件（检测是否点击了按钮或段评）
  void _handleTap(Offset position, double canvasWidth) {
    for (final area in _clickableAreas) {
      if (area.rect.contains(position)) {
        if (area.type == 'button') {
          final buttonColumn = area.data as ButtonColumn;
          // 调用按钮的 onTap 回调
          buttonColumn.onTap?.call();
        } else if (area.type == 'review') {
          // 段评点击：显示简单提示（对应原项目 Line 242-245）
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Button Pressed!'),
              duration: Duration(seconds: 1),
            ),
          );
        }
        return;
      }
    }
  }
}

/// ContentTextView 绘制器（对应原项目 ContentTextView.onDraw + TextPage.draw）
class _ContentTextViewPainter extends CustomPainter {
  final TextPage textPage;
  final double fontSize;
  final Color textColor;
  final double lineHeight;
  final TextPos selectStart;
  final TextPos selectEnd;
  final bool isSelecting;
  final Paint selectedPaint;
  final double? canvasWidth;
  final List<_ClickableArea>? clickableAreas;
  final ContentTextViewCallBack? callBack; // 新增：回调接口
  final Map<String, ui.Image>? imageCache; // 新增：图片缓存
  final Offset? startHandlePosition; // 选择起始手柄位置
  final Offset? endHandlePosition; // 选择结束手柄位置
  final double? startHandleTop; // 选择起始手柄顶部位置

  _ContentTextViewPainter({
    required this.textPage,
    required this.fontSize,
    required this.textColor,
    required this.lineHeight,
    required this.selectStart,
    required this.selectEnd,
    required this.isSelecting,
    required this.selectedPaint,
    this.canvasWidth,
    this.clickableAreas,
    this.callBack, // 新增：回调接口
    this.imageCache, // 新增：图片缓存
    this.startHandlePosition,
    this.endHandlePosition,
    this.startHandleTop,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 绘制文本行和列（对应原项目 Line 109-124）
    var relativeOffset = 0.0;
    _drawPage(canvas, textPage, relativeOffset);

    // 滚动翻页模式：绘制下一页和下下页（对应原项目 Line 112-123）
    if (callBack?.isScroll == true) {
      // 绘制下一页
      if (callBack!.hasNext()) {
        final nextPage = callBack!.getNextPage();
        if (nextPage != null) {
          relativeOffset += textPage.height;
          _drawPage(canvas, nextPage, relativeOffset);
        }
      }

      // 绘制下下页（如果还有空间）
      if (callBack!.hasNextPlus() && relativeOffset < size.height) {
        final nextPlusPage = callBack!.getNextPlusPage();
        if (nextPlusPage != null) {
          relativeOffset += (callBack!.getNextPage()?.height ?? 0);
          _drawPage(canvas, nextPlusPage, relativeOffset);
        }
      }
    }

    // 绘制选择手柄（对应原项目 ReadBookActivity 中的 cursorLeft/cursorRight）
    if (isSelecting) {
      _drawSelectionHandles(canvas);
    }
  }

  /// 绘制选择手柄（对应原项目 ic_cursor_left / ic_cursor_right）
  void _drawSelectionHandles(Canvas canvas) {
    const handleRadius = ContentTextView.handleRadius;

    // 绘制起始手柄（左侧，对应原项目 cursorLeft）
    if (startHandlePosition != null) {
      final pos = startHandlePosition!;
      // 手柄圆心在文字下方偏左
      final handleCenter = Offset(
        pos.dx - handleRadius,
        pos.dy + handleRadius,
      );

      // 绘制连接线（从文字底部到手柄圆心）
      // 复用 PaintPool.handleLinePaint，避免每次重绘创建新 Paint
      canvas.drawLine(
        Offset(pos.dx, pos.dy),
        handleCenter,
        PaintPool.handleLinePaint,
      );

      // 绘制圆形手柄
      // 复用 PaintPool.handleCirclePaint，避免每次重绘创建新 Paint
      canvas.drawCircle(handleCenter, handleRadius, PaintPool.handleCirclePaint);
    }

    // 绘制结束手柄（右侧，对应原项目 cursorRight）
    if (endHandlePosition != null) {
      final pos = endHandlePosition!;
      // 手柄圆心在文字下方偏右
      final handleCenter = Offset(
        pos.dx + handleRadius,
        pos.dy + handleRadius,
      );

      // 绘制连接线（从文字底部到手柄圆心）
      // 复用 PaintPool.handleLinePaint，避免每次重绘创建新 Paint
      canvas.drawLine(
        Offset(pos.dx, pos.dy),
        handleCenter,
        PaintPool.handleLinePaint,
      );

      // 绘制圆形手柄
      // 复用 PaintPool.handleCirclePaint，避免每次重绘创建新 Paint
      canvas.drawCircle(handleCenter, handleRadius, PaintPool.handleCirclePaint);
    }
  }

  /// 绘制页面（对应原项目 Line 109-124）
  void _drawPage(Canvas canvas, TextPage page, double relativeOffset) {
    for (final textLine in page.textLines) {
      // 绘制选中高亮背景
      if (isSelecting) {
        _drawSelectedHighlight(canvas, textLine, relativeOffset);
      }

      // 绘制文本列
      for (final column in textLine.columns) {
        if (column is TextColumn) {
          _drawTextColumn(canvas, column, textLine, relativeOffset);
        } else if (column is ImageColumn) {
          _drawImageColumn(canvas, column, textLine, relativeOffset);
        } else if (column is ButtonColumn) {
          _drawButtonColumn(canvas, column, textLine, relativeOffset);
        } else if (column is ReviewColumn) {
          _drawReviewColumn(canvas, column, textLine, relativeOffset);
        }
      }
    }
  }

  /// 绘制选中高亮（对应原项目 TextColumn.draw 中的 selected 逻辑）
  void _drawSelectedHighlight(
    Canvas canvas,
    dynamic textLine,
    double relativeOffset,
  ) {
    for (final column in textLine.columns) {
      if (column is TextColumn && column.selected) {
        final rect = Rect.fromLTRB(
          column.start,
          textLine.lineTop + relativeOffset,
          column.end,
          textLine.lineBottom + relativeOffset,
        );
        canvas.drawRect(rect, selectedPaint);
      }
    }
  }

  /// 绘制文本列（对应原项目 TextColumn.draw）
  void _drawTextColumn(
    Canvas canvas,
    TextColumn column,
    dynamic textLine,
    double relativeOffset,
  ) {
    final textPainter = TextPainter(
      text: TextSpan(
        text: column.charData, // 使用 charData 而不是 text
        style: TextStyle(
          fontSize: fontSize,
          color: textColor,
          height: lineHeight,
        ),
      ),
      textDirection: TextDirection.ltr,
    );

    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(column.start, textLine.lineTop + relativeOffset),
    );
  }

  /// 绘制图片列（对应原项目 ImageColumn.draw）
  void _drawImageColumn(
    Canvas canvas,
    ImageColumn column,
    dynamic textLine,
    double relativeOffset,
  ) {
    final imageUrl = column.imageUrl;

    // 计算图片绘制区域
    final rect = Rect.fromLTRB(
      column.start,
      textLine.lineTop + relativeOffset,
      column.end,
      textLine.lineBottom + relativeOffset,
    );

    // 如果图片已加载，绘制到 Canvas
    final cachedImage = imageCache?[imageUrl];
    if (cachedImage != null) {
      // 计算缩放比例以保持宽高比
      final imageWidth = cachedImage.width.toDouble();
      final imageHeight = cachedImage.height.toDouble();
      final rectWidth = rect.width;
      final rectHeight = rect.height;

      final scale = (rectWidth / imageWidth < rectHeight / imageHeight)
          ? rectWidth / imageWidth
          : rectHeight / imageHeight;

      final scaledWidth = imageWidth * scale;
      final scaledHeight = imageHeight * scale;

      final offsetX = rect.left + (rectWidth - scaledWidth) / 2;
      final offsetY = rect.top + (rectHeight - scaledHeight) / 2;

      // 复用 PaintPool.imagePaint，避免每次绘制图片创建新 Paint
      canvas.drawImageRect(
        cachedImage,
        Rect.fromLTWH(0, 0, imageWidth, imageHeight),
        Rect.fromLTWH(offsetX, offsetY, scaledWidth, scaledHeight),
        PaintPool.imagePaint,
      );
    } else {
      // 加载中或加载失败：绘制占位符
      // 复用 PaintPool.imagePlaceholderPaint，避免每次创建新 Paint
      canvas.drawRect(rect, PaintPool.imagePlaceholderPaint);

      // 绘制占位符文本
      final textPainter = TextPainter(
        text: TextSpan(
          text: AppI18n.t('image_placeholder'),
          style: const TextStyle(fontSize: 12.0, color: Colors.grey),
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();
      textPainter.paint(
        canvas,
        Offset(
          column.start +
              (column.end - column.start) / 2 -
              textPainter.width / 2,
          textLine.lineTop +
              relativeOffset +
              (textLine.lineBottom - textLine.lineTop) / 2 -
              textPainter.height / 2,
        ),
      );
    }
  }

  /// 绘制按钮列（对应原项目 ButtonColumn.draw）
  void _drawButtonColumn(
    Canvas canvas,
    ButtonColumn column,
    dynamic textLine,
    double relativeOffset,
  ) {
    // 计算按钮区域
    final rect = Rect.fromLTRB(
      column.start,
      textLine.lineTop + relativeOffset,
      column.end,
      textLine.lineBottom + relativeOffset,
    );

    // 记录可点击区域
    if (clickableAreas != null) {
      clickableAreas!.add(
        _ClickableArea(rect: rect, type: 'button', data: column),
      );
    }

    // 绘制按钮样式矩形
    // 复用 PaintPool.buttonBgPaint，避免每次创建新 Paint
    canvas.drawRect(rect, PaintPool.buttonBgPaint);

    // 绘制边框
    // 复用 PaintPool.buttonBorderPaint，避免每次创建新 Paint
    canvas.drawRect(rect, PaintPool.buttonBorderPaint);
  }

  /// 绘制段评列（对应原项目 ReviewColumn.draw）
  void _drawReviewColumn(
    Canvas canvas,
    ReviewColumn column,
    dynamic textLine,
    double relativeOffset,
  ) {
    // 计算段评区域
    final rect = Rect.fromLTRB(
      column.start,
      textLine.lineTop + relativeOffset,
      column.end,
      textLine.lineBottom + relativeOffset,
    );

    // 记录可点击区域
    if (clickableAreas != null) {
      clickableAreas!.add(
        _ClickableArea(rect: rect, type: 'review', data: column),
      );
    }

    // 绘制段评图标占位符
    // 复用 PaintPool.reviewBgPaint，避免每次创建新 Paint
    canvas.drawRect(rect, PaintPool.reviewBgPaint);

    // 绘制占位符文本
    final textPainter = TextPainter(
      text: const TextSpan(text: '💬', style: TextStyle(fontSize: 14.0)),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset(
        column.start + (column.end - column.start) / 2 - textPainter.width / 2,
        textLine.lineTop +
            relativeOffset +
            (textLine.lineBottom - textLine.lineTop) / 2 -
            textPainter.height / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant _ContentTextViewPainter oldDelegate) {
    return oldDelegate.textPage != textPage ||
        oldDelegate.selectStart != selectStart ||
        oldDelegate.selectEnd != selectEnd ||
        oldDelegate.isSelecting != isSelecting ||
        oldDelegate.startHandlePosition != startHandlePosition ||
        oldDelegate.endHandlePosition != endHandlePosition;
  }
}

/// ContentTextView 回调接口（对应原项目 Line 705-719）
abstract class ContentTextViewCallBack {
  int get headerHeight;
  bool get isScroll;
  bool get isSelectingSearchResult;

  // 新增：访问 pageFactory 和 pageDelegate（对应原项目 CallBack Line 707-708）
  TextPageFactory get pageFactory;
  PageDelegate? get pageDelegate;

  // 新增：访问当前书籍（用于创建书签）
  Book? get book;

  void upSelectedStart(double x, double y, double top);
  void upSelectedEnd(double x, double y);
  void onImageLongPress(double x, double y, String src);
  void onCancelSelect();

  // 新增：滚动翻页支持
  bool hasNext(); // 是否有下一页
  bool hasNextPlus(); // 是否有下下页
  TextPage? getNextPage(); // 获取下一页
  TextPage? getNextPlusPage(); // 获取下下页
}

/// 可点击区域（用于按钮和段评的点击检测）
class _ClickableArea {
  final Rect rect;
  final String type; // 'button' or 'review'
  final dynamic data; // ButtonColumn or ReviewColumn

  _ClickableArea({required this.rect, required this.type, required this.data});
}
