import 'dart:async';
import 'dart:math' as math; // math.max, math.min

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart'; // Clipboard, ClipboardData
import 'package:legava/view_models/read/page/entities/text_line.dart'; // TextLine
import 'package:legava/view_models/read/page/entities/text_pos.dart'; // TextPos

import 'content_text_view_state_interface.dart'; // ContentTextViewStateInterface

import 'package:legava/view_models/read/page/entities/column/base_column.dart'; // BaseColumn
import 'package:legava/view_models/read/page/entities/column/image_column.dart'; // ImageColumn
import 'package:legava/helpers/read/read_image_loader.dart'; // ReadImageLoader
import 'package:legava/helpers/read/review_icon_loader.dart'; // 段评 SVG 图标
import 'package:legava/view_models/read/page/entities/column/text_column.dart'; // TextColumn
import 'package:legava/view_models/read/page/entities/column/button_column.dart'; // ButtonColumn
import 'package:legava/view_models/read/page/entities/column/review_column.dart'; // ReviewColumn
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

import '../delegate/page_delegate.dart';

import 'package:legava/view_models/read/page/provider/chapter_provider.dart'; // ChapterProvider
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/data/entities/book.dart'; // Book（预载正文图片需要）
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/data/entities/bookmark.dart'; // Bookmark
import 'package:legava/view_models/read_book.dart'; // ReadBookNotifier

/// 内容文本视图 - 对应原 Android 项目的 ContentTextView.kt
///
/// 集成 AutoPager（自动翻页）、TextPage.draw()、ImageColumn/ButtonColumn/ReviewColumn 列类型、文本选择等功能
class ContentTextView extends StatefulWidget {
  final TextPage textPage;
  final bool isMainView;
  final bool longScreenshot;
  final bool isScroll;
  final CallBack callBack;

  /// 样式预览模式：不写全局排版状态、不预载图片、不响应选择/点击
  final bool previewMode;

  const ContentTextView({
    super.key,
    required this.textPage,
    this.isMainView = false,
    this.longScreenshot = false,
    this.isScroll = false,
    required this.callBack,
    this.previewMode = false,
  });

  @override
  State<ContentTextView> createState() => _ContentTextViewState();
}

/// 选区是否有可标注内容（对应原项目 Line 965-966）
///
/// 抽成顶层纯函数是为了**可测**。
///
/// 这里**不能**用 [String.trim]：首行缩进常常是原文里真实存在的全角空格
/// 「　」(U+3000)，而 trim() 会剔除所有 Unicode 空白、它正在其中 —— 于是选中
/// 段首缩进后 trim() 得到空串，被当成"没内容"拒绝标注，表现为"段首缩进划不
/// 了线"。上游排除的只是换行符，空白字符是真实内容、可以划线。
bool hasHighlightableContent(String text) =>
    text.replaceAll('\n', '').replaceAll('\r', '').isNotEmpty;

class _ContentTextViewState extends State<ContentTextView>
    implements ContentTextViewStateInterface {
  late TextPage textPage;
  int pageOffset = 0;
  int _repaintCounter = 0; // 重绘计数器，用于触发 CustomPainter 重绘

  /// 逐视图的文本选择开关（默认开启）
  ///
  /// 文本选择可用性原本只由 AppConfig.textSelectAble 决定（见 [longPress]），
  /// 没有逐视图开关，而自动翻页需要在翻页期间临时禁用选择。
  /// 此前 PageViewState.updateSelectAble 转发到一个并不存在的
  /// `updateSelectAble` 方法，导致自动翻页启停即抛 NoSuchMethodError。
  @override
  bool selectAbleOverride = true;

  // 选择相关（对应原项目 Line 36-37）
  final TextPos selectStart = TextPos(lineIndex: -1);
  final TextPos selectEnd = TextPos(lineIndex: -1);

  /// 当前选中的文本（对应原项目 Line 500）
  ///
  /// `PageViewState.selectedText` 此前经 dynamic 读的是**不存在的** getter
  /// `selectedText`，一取就抛 NoSuchMethodError。实际实现是 `getSelectedText()`。
  @override
  String get selectedText => getSelectedText();

  /// 选择起始位置（对应原项目 Line 502）
  ///
  /// `PageViewState.selectStartPos` 此前经 dynamic 读的是**不存在的** getter
  /// `selectStartPos`（`ReadView.aloudStartSelect` 会用到），一取就抛错。
  /// 真实字段是 [selectStart]；未开始选择时 lineIndex 为 -1，返回 null。
  @override
  TextPos? get selectStartPos => selectStart.lineIndex < 0 ? null : selectStart;

  // 光标反转标志（对应原项目 ContentTextView Line 42-43）
  bool reverseStartCursor = false;
  bool reverseEndCursor = false;

  // 上一次视图尺寸（对应原项目 onSizeChanged 中的 oldw/oldh 判断）
  // 用于在 build 中通过 LayoutBuilder 检测尺寸变化
  Size _previousSize = Size.zero;
  // 防止 onSizeChanged 重入导致无限循环
  bool _isHandlingSizeChange = false;

  @override
  void initState() {
    super.initState();
    textPage = widget.textPage;
    _preloadImages();
  }

  /// 预加载当前页的正文图片
  ///
  /// 排版层是 Canvas 直接绘制的，图片必须先解码成 ui.Image 才能同步画出来；
  /// 解码完成后 setState 触发一次重绘。同一 URL 由 [ReadImageLoader] 去重。
  ///
  /// Referer 取书源域名：很多图床有防盗链（例如图集站点会校验 Referer），
  /// 不带就是 403、图片永远空白。
  void _preloadImages() {
    // 预览模式：不按正在读的书的 Referer 下载图片，也不预载段评图标
    if (widget.previewMode) return;
    // 段评 SVG 图标与书籍无关，先单独预载（下面 book 为空时会提前 return）。
    _preloadReviewIcons(textPage);
    final book = ReadBookNotifier.instance?.book;
    if (book == null) return;
    _preloadPageImages(textPage, book);
    // 滚动模式会在当前页下方直接绘制下一页（见 ContentTextPainter.paint），
    // 不预载的话翻过去时图片才闪现。
    if (widget.isScroll && widget.callBack.pageFactory.hasNext()) {
      final next = widget.callBack.pageFactory.nextPage;
      _preloadReviewIcons(next);
      _preloadPageImages(next, book);
    }
  }

  /// 预加载自定义段评 SVG 图标（对应上游 getReviewIconBitmap 的位图缓存）
  void _preloadReviewIcons(TextPage page) {
    if (ReviewIconLoader.template.isEmpty) return;
    for (final line in page.lines) {
      for (final column in line.columns) {
        if (column is! ReviewColumn || column.count == 0) continue;
        final width = (column.end - column.start).round().clamp(1, 4096);
        final fontSize = column.textLine.isTitle
            ? (ChapterProvider.titlePaint?.text?.style?.fontSize ?? 16.0)
            : (ChapterProvider.contentPaint?.text?.style?.fontSize ?? 16.0);
        final height = (fontSize * 0.9).round().clamp(1, 4096);
        if (ReviewIconLoader.cached(column.count, width, height) != null) {
          continue;
        }
        unawaited(
          ReviewIconLoader.load(column.count, width, height).then((icon) {
            if (!mounted || icon == null) return;
            setState(() => _repaintCounter++);
          }),
        );
      }
    }
  }

  void _preloadPageImages(TextPage page, Book book) {
    for (final line in page.lines) {
      for (final column in line.columns) {
        if (column is! ImageColumn) continue;
        final src = column.src;
        if (src.isEmpty ||
            ReadImageLoader.cached(src, bookUrl: book.bookUrl) != null) {
          continue;
        }
        unawaited(
          ReadImageLoader.load(src, book: book).then((image) {
            if (!mounted || image == null) return;
            setState(() => _repaintCounter++);
          }),
        );
      }
    }
  }

  @override
  void didUpdateWidget(ContentTextView oldWidget) {
    super.didUpdateWidget(oldWidget);

    final pageChanged = widget.textPage != oldWidget.textPage;
    final scrollChanged = widget.isScroll != oldWidget.isScroll;

    if (pageChanged) {
      textPage = widget.textPage;
      _preloadImages();
    }

    if (scrollChanged) {
      // 翻页方式切换时 pageOffset 的语义完全不同：
      // 横向模式必须是 0；从滚动模式切回横向时若保留 -height 附近的偏移，
      // 新页会被整体平移到裁剪区之外，正文直接消失。这里直接归零并强制重绘。
      pageOffset = 0;
      _repaintCounter++;
    } else if (pageChanged && !widget.isScroll && pageOffset != 0) {
      // 横向模式不存在页内滚动偏移，任何残留值都应清掉。
      pageOffset = 0;
      _repaintCounter++;
    } else if (pageChanged && widget.isScroll) {
      // 滚动模式换页后，如果新页比旧页短，旧偏移可能让整页落到裁剪区上方；
      // 反向的残留正值也会把正文整体推到可见区域下方。这里统一夹回新页范围。
      final height = textPage.height;
      if (height <= 0 || pageOffset < -height || pageOffset > 0) {
        pageOffset = 0;
        _repaintCounter++;
      }
    }
  }

  /// 设置内容（对应原项目 Line 78-86）
  void setContent(TextPage newTextPage) {
    setState(() {
      textPage = newTextPage;
    });
    _preloadImages();
  }

  /// 滚动事件（对应原项目 Line 138-170）
  @override
  void scroll(int mOffset) {
    setState(() {
      pageOffset += mOffset;

      final factory = widget.callBack.pageFactory;

      if (!factory.hasPrev() && pageOffset > 0) {
        pageOffset = 0;
      } else if (!factory.hasNext() &&
          pageOffset < 0 &&
          pageOffset + textPage.height < widget.callBack.visibleHeight) {
        final offset = (widget.callBack.visibleHeight - textPage.height)
            .toInt();
        pageOffset = offset < 0 ? offset : 0;
      } else if (pageOffset > 0) {
        if (factory.moveToPrev(upContent: true)) {
          pageOffset -= textPage.height.toInt();
          _clampPageOffsetToCurrentPage();
        } else {
          pageOffset = 0;
        }
      } else if (pageOffset <= -textPage.height) {
        final height = textPage.height;
        if (factory.moveToNext(upContent: true)) {
          pageOffset += height.toInt();
          _clampPageOffsetToCurrentPage();
        } else {
          // 没有下一页时不能把当前页整体平移到裁剪区上方：滚动到底后
          // 正文会整页消失，只剩页脚。保持在当前页顶部即可。
          pageOffset = 0;
        }
      }
    });
  }

  /// 换页后把页内偏移限制在新页高度内。
  ///
  /// 旧页很高、新页很短时（章节末页、图片页、空页），沿用“旧偏移 + 旧页高”
  /// 可能让新页整页落在裁剪区上方，表现为翻页后只剩页脚标题。这里改为从
  /// 新页顶部开始显示，宁可少保留一点连续滚动位置，也不能出现空白页。
  void _clampPageOffsetToCurrentPage() {
    final height = widget.callBack.pageFactory.curPage.height;
    if (height <= 0 || pageOffset < -height || pageOffset > 0) {
      pageOffset = 0;
    }
  }

  /// 重置滚动位置（对应原项目 Line 204-206）
  @override
  void resetPageOffset() {
    setState(() {
      pageOffset = 0;
    });
  }

  /// 获取相对偏移（对应原项目 Line 653-659）
  double getRelativeOffset(int relativePos) {
    switch (relativePos) {
      case 0:
        return pageOffset.toDouble();
      case 1:
        return pageOffset + textPage.height;
      default:
        return pageOffset +
            textPage.height +
            widget.callBack.pageFactory.nextPlusPage.height;
    }
  }

  /// 获取相对页面（对应原项目 Line 661-667）
  TextPage getRelativePage(int relativePos) {
    switch (relativePos) {
      case 0:
        return textPage;
      case 1:
        return widget.callBack.pageFactory.nextPage;
      default:
        return widget.callBack.pageFactory.nextPlusPage;
    }
  }

  /// 获取相对偏移（对应原项目 Line 653-659）
  double _relativeOffset(int relativePos) {
    switch (relativePos) {
      case 0:
        return pageOffset.toDouble();
      case 1:
        return pageOffset + textPage.height;
      default:
        return pageOffset +
            textPage.height +
            widget.callBack.pageFactory.nextPage.height;
    }
  }

  /// 获取相对页面（对应原项目 Line 661-667）
  TextPage _relativePage(int relativePos) {
    switch (relativePos) {
      case 0:
        return textPage;
      case 1:
        return widget.callBack.pageFactory.nextPage;
      default:
        return widget.callBack.pageFactory.nextPlusPage;
    }
  }

  /// 获取当前可见页面（对应原项目 Line 426-450）
  @override
  TextPage getCurVisiblePage() {
    final visiblePage = TextPage();
    double relativeOffset;

    for (var relativePos = 0; relativePos <= 2; relativePos++) {
      relativeOffset = _relativeOffset(relativePos);

      if (relativePos > 0) {
        // 滚动翻页模式检查（对应原项目 Line 431-434）
        if (!widget.callBack.isScroll) break;
        if (relativeOffset >= ChapterProvider.visibleHeight) break;
      }

      final textPage = _relativePage(relativePos);
      final lines = textPage.lines;

      for (var i = 0; i < lines.length; i++) {
        final textLine = lines[i];

        if (textLine.isVisible(relativeOffset)) {
          // 复制行并调整位置（对应原项目 Line 441-445）
          final visibleLine = textLine.copy();
          visibleLine.lineTop += relativeOffset;
          visibleLine.lineBottom += relativeOffset;
          visiblePage.addLine(visibleLine);
        }
      }
    }

    return visiblePage;
  }

  /// 获取朗读位置（对应原项目 Line 452-475）
  @override
  Pair<int, TextLine>? getReadAloudPos() {
    double relativeOffset;

    for (var relativePos = 0; relativePos <= 2; relativePos++) {
      relativeOffset = _relativeOffset(relativePos);

      if (relativePos > 0) {
        // 滚动翻页模式检查（对应原项目 Line 456-460）
        if (!widget.callBack.isScroll) break;
        if (relativeOffset >= ChapterProvider.visibleHeight) break;
      }

      final textPage = _relativePage(relativePos);
      final lines = textPage.lines;

      for (var i = 0; i < lines.length; i++) {
        final textLine = lines[i];

        if (textLine.isVisible(relativeOffset)) {
          // 复制行并调整位置（对应原项目 Line 466-469）
          final visibleLine = textLine.copy();
          visibleLine.lineTop += relativeOffset;
          visibleLine.lineBottom += relativeOffset;

          // 返回章节索引和可见行的配对（对应原项目 Line 470）
          return Pair(textPage.chapterIndex, visibleLine);
        }
      }
    }

    return null;
  }

  /// 触摸检测（对应原项目 Line 324-361）
  void touch(
    double x,
    double y,
    void Function(
      double relativeOffset,
      TextPos textPos,
      TextPage textPage,
      TextLine textLine,
      BaseColumn column,
    )
    touched,
  ) {
    // 对应原项目 Line 335: if (!visibleRect.contains(x, y)) return
    // 检查触摸点是否在可见区域内（排除 padding 区域）
    if (x < ChapterProvider.paddingLeft ||
        x > ChapterProvider.visibleRight ||
        y < ChapterProvider.paddingTop ||
        y > ChapterProvider.visibleBottom) {
      return;
    }

    double relativeOffset;
    for (var relativePos = 0; relativePos <= 2; relativePos++) {
      relativeOffset = _relativeOffset(relativePos);

      if (relativePos > 0) {
        // 滚动翻页模式检查（对应原项目 Line 339-343）
        if (!widget.callBack.isScroll) return;
        if (relativeOffset >= ChapterProvider.visibleHeight) return;
      }

      final textPage = _relativePage(relativePos);
      final lines = textPage.lines;

      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        final textLine = lines[lineIndex];

        if (textLine.isTouch(x, y, relativeOffset)) {
          final columns = textLine.columns;

          for (var charIndex = 0; charIndex < columns.length; charIndex++) {
            final textColumn = columns[charIndex];

            if (textColumn.isTouch(x)) {
              // 调用回调（对应原项目 Line 349-353）
              //
              // 缩进列也是普通 TextColumn（上游 TextChapterLayout Line 1373 用
              // `charData = ChapterProvider.indentChar` 建列），因此**可以被
              // 选中**，与上游一致，不在此处做特殊钳制。
              touched(
                relativeOffset,
                TextPos(
                  relativePagePos: relativePos,
                  lineIndex: lineIndex,
                  columnIndex: charIndex,
                ),
                textPage,
                textLine,
                textColumn,
              );
              return;
            }
          }
          return;
        }
      }
    }
  }

  /// 长按（对应原项目 Line 211-226）
  @override
  void longPress(double x, double y, [void Function(TextPos)? onSelect]) {
    touch(x, y, (relativeOffset, textPos, textPage, textLine, column) {
      // 根据列类型处理（对应原项目 Line 217-224）
      if (column is ImageColumn) {
        // 图片长按：调用回调（对应原项目 Line 218）
        widget.callBack.onImageLongPress(x, y, column.src);
      } else if (column is TextColumn) {
        // 文本列长按：设置选中状态并调用回调（对应原项目 Line 219-223）
        if (!AppConfig.instance.textSelectAble || !selectAbleOverride) return;
        column.selected = true;
        if (onSelect != null) {
          onSelect(textPos);
        } else {
          widget.callBack.onTextLongPress(textPos);
        }
      }
    });
  }

  /// 开始选择符移动（对应原项目 ContentTextView.selectStartMove Line 275-294）
  @override
  void selectStartMove(double x, double y) {
    touchRough(x, y, (relativeOffset, textPos, textPage, textLine, column) {
      if (selectStart.compare(textPos) == 0) {
        return;
      }
      if (textPos.compare(selectEnd) <= 0) {
        selectStartMoveIndex(textPos);
      } else {
        touchRough(x - 2 * cursorWidth, y, (
          relativeOffset,
          textPos,
          textPage,
          textLine,
          column,
        ) {
          if (textPos.compare(selectEnd) > 0) {
            reverseStartCursor = true;
            reverseEndCursor = false;
            selectEnd.columnIndex++;
            selectStartMoveIndex(selectEnd);
            selectEndMoveIndex(textPos);
          }
        });
      }
    });
  }

  /// 结束选择符移动（对应原项目 ContentTextView.selectEndMove Line 299-318）
  @override
  void selectEndMove(double x, double y) {
    touchRough(x, y, (relativeOffset, textPos, textPage, textLine, column) {
      if (textPos.compare(selectEnd) == 0) {
        return;
      }
      if (textPos.compare(selectStart) >= 0) {
        selectEndMoveIndex(textPos);
      } else {
        touchRough(x + 2 * cursorWidth, y, (
          relativeOffset,
          textPos,
          textPage,
          textLine,
          column,
        ) {
          if (textPos.compare(selectStart) < 0) {
            reverseEndCursor = true;
            reverseStartCursor = false;
            selectStart.columnIndex--;
            selectEndMoveIndex(selectStart);
            selectStartMoveIndex(textPos);
          }
        });
      }
    });
  }

  /// 选择开始文字（对应原项目 ContentTextView.selectStartMoveIndex Line 480-500）
  @override
  void selectStartMoveIndex(TextPos textPos) {
    selectStart.relativePagePos = textPos.relativePagePos;
    selectStart.lineIndex = textPos.lineIndex;
    selectStart.columnIndex = math.max(0, textPos.columnIndex);

    final textLine = _relativePage(textPos.relativePagePos)
        .getLine(textPos.lineIndex);
    final textColumn = textLine.getColumn(textPos.columnIndex);

    widget.callBack.upSelectedStart(
      textPos.columnIndex < textLine.columns.length
          ? textColumn.start
          : textColumn.end,
      textLine.lineBottom + _relativeOffset(textPos.relativePagePos),
      textLine.lineTop + _relativeOffset(textPos.relativePagePos),
    );
    _upSelectChars();
  }

  /// 选择结束文字（对应原项目 ContentTextView.selectEndMoveIndex Line 505-524）
  @override
  void selectEndMoveIndex(TextPos textPos) {
    selectEnd.relativePagePos = textPos.relativePagePos;
    selectEnd.lineIndex = textPos.lineIndex;

    final textLine = _relativePage(textPos.relativePagePos)
        .getLine(textPos.lineIndex);
    selectEnd.columnIndex = math.min(
      textPos.columnIndex,
      textLine.columns.length - 1,
    );

    final textColumn = textLine.getColumn(textPos.columnIndex);
    widget.callBack.upSelectedEnd(
      textPos.columnIndex > -1 ? textColumn.end : textColumn.start,
      textLine.lineBottom + _relativeOffset(textPos.relativePagePos),
    );
    _upSelectChars();
  }

  /// 更新选中字符（对应原项目 ContentTextView.upSelectChars Line 526-553）
  void _upSelectChars() {
    if (!selectStart.isSelected() && !selectEnd.isSelected()) {
      return;
    }

    final last = widget.callBack.isScroll ? 2 : 0;
    final textPos = TextPos(lineIndex: 0, columnIndex: 0);

    for (int relativePos = 0; relativePos <= last; relativePos++) {
      textPos.relativePagePos = relativePos;
      final textPage = _relativePage(relativePos);

      for (int lineIndex = 0; lineIndex < textPage.lines.length; lineIndex++) {
        final textLine = textPage.lines[lineIndex];
        textPos.lineIndex = lineIndex;

        for (
          int charIndex = 0;
          charIndex < textLine.columns.length;
          charIndex++
        ) {
          final column = textLine.columns[charIndex];
          textPos.columnIndex = charIndex;

          if (column is TextColumn) {
            final compareStart = textPos.compare(selectStart);
            final compareEnd = textPos.compare(selectEnd);
            column.selected = compareStart >= 0 && compareEnd <= 0;
            column.isSearchResult =
                column.selected && widget.callBack.isSelectingSearchResult;

            if (column.isSearchResult) {
              textPage.searchResult.add(column);
            }
          }
        }
      }
    }

    // 触发重绘（对应原项目 Line 552: postInvalidate()）
    setState(() {
      _repaintCounter++;
    });
  }

  /// 单击（对应原项目 Line 233-254）
  @override
  bool click(double x, double y) {
    var handled = false;

    touch(x, y, (relativeOffset, textPos, textPage, textLine, column) {
      // 根据列类型处理（对应原项目 Line 236-251）
      if (column is ButtonColumn) {
        // 按钮列点击：调用回调（对应原项目 Line 237-240）
        widget.callBack.onButtonClick();
        handled = true;
      } else if (column is ReviewColumn) {
        // 评论列点击：调用回调（对应原项目 ContentTextView 段评点击）
        // 标题段按上游约定传 -1，正文段传段落序号
        widget.callBack.onReviewClick(
          count: column.count,
          paragraphNum: textLine.isTitle ? -1 : textLine.paragraphNum,
        );
        handled = true;
      } else if (column is ImageColumn) {
        // 图片列点击：按 clickImgWay 分派（对应上游 ContentTextView 的 when）
        final way = AppConfig.instance.clickImgWay;
        switch (way) {
          case '1': // 预览图片
            widget.callBack.onImageClick(column.src);
            handled = true;
          case '2': // 兼容处理：优先跳转图片自带的 click 链接
            final click = column.click;
            if (click != null) {
              widget.callBack.onImageLinkClick(click);
              handled = true;
            } else if (AppConfig.instance.previewImageByClick) {
              widget.callBack.onImageClick(column.src);
              handled = true;
            }
          case '3': // 关闭：不处理
            break;
          case '4': // 双击才预览（单击吞掉，避免与双击冲突）
            handled = true;
          default:
            // 沿用旧行为：由 previewImageByClick 决定是否预览
            if (AppConfig.instance.previewImageByClick) {
              widget.callBack.onImageClick(column.src);
              handled = true;
            }
        }
      }
    });

    return handled;
  }

  /// 只读命中查询（见接口说明）
  ///
  /// 用 [touch] 而不是 [touchRough]：touch 只做命中判定、不改选择状态。
  @override
  ({TextPos pos, TextPage page})? textPosAt(double x, double y) {
    ({TextPos pos, TextPage page})? found;
    touch(x, y, (relativeOffset, textPos, textPage, textLine, column) {
      found ??= (
        pos: TextPos(
          relativePagePos: textPos.relativePagePos,
          lineIndex: textPos.lineIndex,
          columnIndex: textPos.columnIndex,
        ),
        page: textPage,
      );
    });
    return found;
  }

  /// 粗略触摸检测（对应原项目 Line 368-424）
  void touchRough(
    double x,
    double y,
    void Function(
      double relativeOffset,
      TextPos textPos,
      TextPage textPage,
      TextLine textLine,
      BaseColumn column,
    )
    touched,
  ) {
    double relativeOffset;
    for (var relativePos = 0; relativePos <= 2; relativePos++) {
      relativeOffset = _relativeOffset(relativePos);

      if (relativePos > 0) {
        // 滚动翻页模式检查（对应原项目 Line 383-385）
        if (!widget.callBack.isScroll) return;
        if (relativeOffset >= ChapterProvider.visibleHeight) return;
      }

      final textPage = _relativePage(relativePos);
      final lines = textPage.lines;

      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        final textLine = lines[lineIndex];

        if (textLine.isTouchY(y, relativeOffset)) {
          // 双页模式检查（对应原项目 Line 391-398）
          if (textPage.doublePage) {
            final halfWidth = MediaQuery.of(context).size.width / 2;
            if (textLine.isLeftLine && x > halfWidth) {
              continue;
            }
            if (!textLine.isLeftLine && x < halfWidth) {
              continue;
            }
          }

          final columns = textLine.columns;

          for (var charIndex = 0; charIndex < columns.length; charIndex++) {
            final textColumn = columns[charIndex];

            if (textColumn.isTouch(x)) {
              // 调用回调（对应原项目 Line 404-409）
              touched(
                relativeOffset,
                TextPos(
                  relativePagePos: relativePos,
                  lineIndex: lineIndex,
                  columnIndex: charIndex,
                ),
                textPage,
                textLine,
                textColumn,
              );
              return;
            }
          }

          // 处理行首或行尾的点击（对应原项目 Line 412-420）
          final isLast = columns.first.start < x;
          final charIndex = isLast ? columns.length : -1;
          final textColumn = isLast ? columns.last : columns.first;

          touched(
            relativeOffset,
            TextPos(
              relativePagePos: relativePos,
              lineIndex: lineIndex,
              columnIndex: charIndex,
            ),
            textPage,
            textLine,
            textColumn,
          );
          return;
        }
      }
    }
  }

  /// 选择文字（对应原项目 Line 259-270）
  @override
  void selectText(double x, double y, void Function(TextPos) onSelect) {
    touchRough(x, y, (relativeOffset, textPos, textPage, textLine, column) {
      if (column is TextColumn) {
        column.selected = true;
        onSelect(textPos);
      }
    });
  }

  /// 取消选择（对应原项目 Line 572-592）
  @override
  void cancelSelect({bool clearSearchResult = false}) {
    final last = widget.callBack.isScroll ? 2 : 0;

    for (var relativePos = 0; relativePos <= last; relativePos++) {
      final textPage = _relativePage(relativePos);
      final lines = textPage.lines;

      for (final textLine in lines) {
        final columns = textLine.columns;

        for (final column in columns) {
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

    selectStart.reset();
    selectEnd.reset();
    _repaintCounter++; // 触发重绘（对应原项目 postInvalidate）
    widget.callBack.onCancelSelect();
  }

  /// 获取选中的文本（对应原项目 Line 594-635）
  @override
  String getSelectedText() {
    final textPos = TextPos(lineIndex: 0, columnIndex: 0);
    final buffer = StringBuffer();

    for (
      var relativePos = selectStart.relativePagePos;
      relativePos <= selectEnd.relativePagePos;
      relativePos++
    ) {
      final textPage = _relativePage(relativePos);
      textPos.relativePagePos = relativePos;
      final lines = textPage.lines;

      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        final textLine = lines[lineIndex];
        textPos.lineIndex = lineIndex;
        final columns = textLine.columns;

        for (var charIndex = 0; charIndex < columns.length; charIndex++) {
          final column = columns[charIndex];
          textPos.columnIndex = charIndex;

          final compareStart = textPos.compare(selectStart);
          final compareEnd = textPos.compare(selectEnd);

          if (column is TextColumn) {
            if (compareStart == -1) {
              // 检查是否在段落末尾且是最后一列（对应原项目 Line 608-612）
              if (selectStart.columnIndex == textLine.columns.length &&
                  charIndex == columns.length - 1) {
                buffer.write('\n');
              }
            } else if (compareEnd == 1) {
              // 检查是否在段落开头且是第一列（对应原项目 Line 615-617）
              if (selectEnd.columnIndex == -1 && charIndex == 0) {
                buffer.write('\n');
              }
            } else if (compareStart >= 0 && compareEnd <= 0) {
              // 在选中范围内，添加字符数据（对应原项目 Line 619-628）
              buffer.write(column.charData);

              // 如果是段落末尾且是最后一列，且不是选择结束位置，添加换行符
              if (textLine.isParagraphEnd &&
                  charIndex == columns.length - 1 &&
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

  /// 全选当前页面文本（对应原项目 selectAll 功能）
  ///
  /// 选中当前可见范围内所有文本：
  /// - selectStart 设为页面起始（relativePagePos=0, lineIndex=0, columnIndex=0）
  /// - selectEnd 设为页面末尾（最后一个 relativePagePos 的最后一行的最后一列之后）
  /// - 调用 _upSelectChars() 更新选中状态并触发重绘
  void selectAll() {
    final last = widget.callBack.isScroll ? 2 : 0;

    // 设置选中起始位置为页面起点
    selectStart.relativePagePos = 0;
    selectStart.lineIndex = 0;
    selectStart.columnIndex = 0;

    // 查找最后一个有效页面作为选中结束位置
    int endRelativePos = 0;
    int endLineIndex = 0;
    int endColumnIndex = 0;

    for (var relativePos = 0; relativePos <= last; relativePos++) {
      final page = _relativePage(relativePos);
      if (page.lines.isEmpty) continue;
      endRelativePos = relativePos;
      endLineIndex = page.lines.length - 1;
      final lastLine = page.lines[endLineIndex];
      // columnIndex 设为列数，表示选中到最后一列之后（对应原项目 selectEnd.columnIndex 越界逻辑）
      endColumnIndex = lastLine.columns.length;
    }

    selectEnd.relativePagePos = endRelativePos;
    selectEnd.lineIndex = endLineIndex;
    selectEnd.columnIndex = endColumnIndex;

    // 更新选中字符并触发重绘
    _upSelectChars();
  }

  /// 复制选中的文本到剪贴板（对应原项目 copySelect 功能）
  ///
  /// 获取当前选中的文本并通过 Clipboard.setData 复制到系统剪贴板。
  /// 对应原项目 TextActionMenu.kt: context.sendToClip(callBack.selectedText)
  Future<void> copySelect() async {
    final selectedText = getSelectedText();
    if (selectedText.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: selectedText));
  }

  /// 光标宽度（对应原项目 ContentTextView.cursorWidth Line 702）
  static const double cursorWidth = 24.0;

  // ==================== 书签创建（对应原项目 createBookmark Line 637-651）====================

  /// 从当前选中位置创建书签（对应原项目 createBookmark Line 637-651）
  ///
  /// 返回包含选中位置信息的 [Bookmark] 对象，如果无法创建则返回 null
  ///
  /// 书签包含：
  /// - bookName: 书名（来自 ReadBook.book）
  /// - bookAuthor: 作者（来自 ReadBook.book）
  /// - chapterIndex: 章节索引
  /// - chapterPos: 章节位置（基于页面索引和行列位置计算）
  /// - chapterName: 章节名称
  /// - bookText: 选中的文本
  @override
  Bookmark? createBookmark() {
    // 获取选中位置所在的页面（对应原项目 Line 638）
    final page = _relativePage(selectStart.relativePagePos);
    // 获取页面所属的章节（对应原项目 page.getTextChapter()）
    final chapter = page.textChapter;

    // 获取当前阅读的书籍（对应原项目 ReadBook.book）
    // 通过 ReadBookNotifier 公开 getter 访问，避免使用受保护的 state 成员
    final book = ReadBookNotifier.instance?.book;
    if (book == null) return null;

    // 创建书签（对应原项目 book.createBookMark().apply { ... }）
    return book.createBookMark().copyWith(
      chapterIndex: page.chapterIndex,
      chapterPos:
          chapter.getReadLength(page.index) +
          page.getPosByLineColumn(
            selectStart.lineIndex,
            selectStart.columnIndex,
          ),
      chapterName: chapter.title,
      bookText: getSelectedText(),
    );
  }

  // ==================== 手动划线（对应原项目 menu_highlight）====================

  /// 从当前选中区间创建标注，选区无效时返回 null
  ///
  /// 坐标换算与 [createBookmark] 同一套范式：页面在章节内的偏移
  /// （`getReadLength(page.index)`）加上页内行列位置。
  ///
  /// 起止可能落在**不同页**（跨页选择），因此两端各自取所属页的章节偏移，
  /// 不能用同一个 page。
  ///
  /// [layoutTitleLength] 留 -1（未知）而非在创建时钉住：钉住是一次性的、
  /// 改不回来，而「当前标题长度」在不同版本的排版里口径未必一致；留 -1 时
  /// [BookHighlight.bodyStart] 会回退到调用方传入的当前标题长度，行为更稳。
  @override
  BookHighlight? createHighlight([HighlightStyle? style]) {
    final book = ReadBookNotifier.instance?.book;
    if (book == null) return null;

    final startPage = _relativePage(selectStart.relativePagePos);
    final endPage = _relativePage(selectEnd.relativePagePos);

    // 以下四项保护对应原项目 Line 948-951：跨章、落在标题行上都不该产生标注
    if (startPage.chapterIndex != endPage.chapterIndex) return null;
    final startLine = startPage.getLine(selectStart.lineIndex);
    final endLine = endPage.getLine(selectEnd.lineIndex);
    if (startLine.isTitle || endLine.isTitle) return null;

    final start =
        startPage.textChapter.getReadLength(startPage.index) +
        startPage.getPosByLineColumn(
          selectStart.lineIndex,
          selectStart.columnIndex,
        );

    // 终点：原项目是 `getPosByLineColumn(endCol) + endColumn.positionLength`，
    // 即"末字符的起始位置 + 该字符的长度"，得到末字符之后的位置。
    //
    // 不能直接写 columnIndex + 1：getPosByLineColumn 按 charData.length 累加，
    // 遇上一个字占多个码元（代理对）时两者不等价。
    final endColumn = endLine.getColumn(selectEnd.columnIndex);
    final endLength = endColumn is TextColumn ? endColumn.charData.length : 0;
    final end =
        endPage.textChapter.getReadLength(endPage.index) +
        endPage.getPosByLineColumn(selectEnd.lineIndex, selectEnd.columnIndex) +
        endLength;

    if (end <= start) return null;

    final bookText = getSelectedText();
    if (!hasHighlightableContent(bookText)) return null;

    return BookHighlight(
      time: DateTime.now().microsecondsSinceEpoch,
      bookUrl: book.bookUrl,
      chapterUrl: startPage.textChapter.chapter?.url ?? '',
      bookName: book.name,
      bookAuthor: book.author,
      chapterIndex: startPage.chapterIndex,
      chapterPos: start,
      chapterPosEnd: end,
      chapterName: startPage.textChapter.title,
      bookText: bookText,
    )..applyStyle(style ?? const HighlightStyle());
  }

  // ==================== 预渲染机制（对应原项目 preRenderPage Line 176-199）====================

  /// 预渲染线程的替代方案
  ///
  /// 原项目使用 Executors.newSingleThreadExecutor 在后台线程预渲染
  /// Flutter 中 Canvas 操作必须在主线程执行，使用微任务调度避免阻塞当前帧
  bool _isRenderScheduled = false;

  /// 提交预渲染任务（对应原项目 submitRenderTask Line 172-174）
  ///
  /// 使用微任务异步调度预渲染，避免阻塞主线程
  void submitRenderTask() {
    if (_isRenderScheduled) return;
    _isRenderScheduled = true;
    scheduleMicrotask(() {
      _isRenderScheduled = false;
      preRenderPage();
    });
  }

  /// 预渲染页面（对应原项目 preRenderPage Line 176-199）
  ///
  /// 预渲染前一页、当前页、下一页、下下页
  /// 如果有页面被重新渲染，则触发重绘
  void preRenderPage() {
    var invalidate = false;
    final factory = widget.callBack.pageFactory;

    // 预渲染前一页（对应原项目 Line 180-182）
    if (factory.hasPrev() && _renderPage(factory.prevPage)) {
      invalidate = true;
    }

    // 预渲染当前页（对应原项目 Line 183-185）
    if (_renderPage(factory.curPage)) {
      invalidate = true;
    }

    // 预渲染下一页（仅滚动模式）（对应原项目 Line 186-188）
    if (factory.hasNext() &&
        _renderPage(factory.nextPage) &&
        widget.callBack.isScroll) {
      invalidate = true;
    }

    // 预渲染下下页（仅滚动模式且在可见区域内）（对应原项目 Line 189-193）
    if (factory.hasNextPlus() &&
        _renderPage(factory.nextPlusPage) &&
        widget.callBack.isScroll &&
        _relativeOffset(2) < ChapterProvider.visibleHeight) {
      invalidate = true;
    }

    // 如果有页面被重新渲染，触发重绘（对应原项目 Line 194-197）
    if (invalidate) {
      setState(() {
        _repaintCounter++;
      });
      widget.callBack.pageDelegate?.postInvalidate();
    }
  }

  /// 渲染单个页面（对应原项目 TextPage.render Line 337-342）
  ///
  /// 使用 CanvasRecorder 预录制页面绘制内容
  /// 返回 true 表示进行了重新录制
  bool _renderPage(TextPage page) {
    // 未完成排版的页面不渲染（对应原项目 Line 338）
    if (!page.isCompleted) return false;

    // 检查是否需要重新录制（对应原项目 canvasRecorder.recordIfNeeded）
    if (!page.canvasRecorder.needRecord()) return false;

    // 使用 CanvasRecorder 预录制页面内容
    // 对应原项目: canvasRecorder.recordIfNeeded(view.width, renderHeight) { drawPage(view, this) }
    page.canvasRecorder.record(
      ChapterProvider.viewWidth,
      page.renderHeight,
      (canvas) => page.drawPage(this, canvas),
    );
    return true;
  }

  /// 处理视图尺寸变化（对应原项目 ContentTextView.onSizeChanged Line 88-93）
  ///
  /// 原项目在 View.onSizeChanged 回调中：
  /// 1. 仅主视图（isMainView）处理尺寸变化
  /// 2. 调用 ChapterProvider.upViewSize(w, h) 更新全局视图尺寸
  /// 3. 调用 textPage.format() 重新格式化当前页面
  ///
  /// Flutter 中通过 LayoutBuilder 在 build 时检测尺寸变化，
  /// 使用微任务调度避免在 build 过程中调用 setState 导致无限循环
  void _onSizeChanged(double width, double height) {
    // 主视图与预览都处理尺寸变化：两者内容区尺寸同源（配置固定 + 全屏），
    // 预览走的也是同一套 upViewSize，尺寸相同时不会产生任何重排副作用。
    if (!widget.isMainView && !widget.previewMode) return;

    final newWidth = width.toInt();
    final newHeight = height.toInt();

    // 尺寸未变化则跳过
    if (newWidth == _previousSize.width.toInt() &&
        newHeight == _previousSize.height.toInt()) {
      return;
    }

    // 防止重入
    if (_isHandlingSizeChange) return;
    _isHandlingSizeChange = true;

    _previousSize = Size(newWidth.toDouble(), newHeight.toDouble());

    // 调用 ChapterProvider.upViewSize（对应原项目 ChapterProvider.upViewSize(w, h)）
    ChapterProvider.upViewSize(newWidth, newHeight);

    // 重新格式化当前页面（对应原项目 textPage.format()）
    // 使用微任务调度避免在 build 过程中同步修改状态
    scheduleMicrotask(() {
      _isHandlingSizeChange = false;
      if (!mounted) return;
      setState(() {
        textPage = textPage.format();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    // 对应原项目 spToPx() 中的 fontScale 补偿
    // 预览与阅读页共用同一个 MediaQuery，写入的是同一个值，不会污染。
    ChapterProvider.textScaleFactor = MediaQuery.textScalerOf(context)
        .scale(1.0);

    return LayoutBuilder(
      builder: (context, constraints) {
        // 检测尺寸变化并触发 onSizeChanged 回调（对应原项目 onSizeChanged）
        if (constraints.hasBoundedWidth && constraints.hasBoundedHeight) {
          _onSizeChanged(constraints.maxWidth, constraints.maxHeight);
        }

        return CustomPaint(
          painter: ContentTextPainter(
            textPage: textPage,
            pageOffset: pageOffset.toDouble(),
            isScroll: widget.isScroll,
            callBack: widget.callBack,
            repaintCounter: _repaintCounter, // 传递重绘计数器
            styleVersion: ChapterProvider.styleVersion, // 传递样式版本号
            // 朗读高亮版本号：高亮是原地修改 TextPage，引用不变，
            // 仅靠 textPage 比较无法触发重绘
            aloudVersion: ChapterProvider.aloudVersion,
          ),
        );
      },
    );
  }
}

/// 内容文本绘制器
class ContentTextPainter extends CustomPainter {
  final TextPage textPage;
  final double pageOffset;
  final bool isScroll;
  final CallBack callBack;
  final int repaintCounter; // 重绘计数器，用于触发重绘
  final int styleVersion; // 样式版本号，用于触发重绘
  final int aloudVersion; // 朗读高亮版本号，用于触发重绘

  ContentTextPainter({
    required this.textPage,
    required this.pageOffset,
    required this.isScroll,
    required this.callBack,
    this.repaintCounter = 0, // 默认为 0
    this.styleVersion = 0,
    this.aloudVersion = 0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 对应原项目 ContentTextView.onDraw() 中的 canvas.clipRect(visibleRect)
    // 裁剪绘制区域为可见区域，防止滚动模式下文字绘制到 footer/bottom bar 下方
    // 使用 visibleRight/visibleBottom 而非 visibleWidth/visibleHeight，
    // 因为双页模式下 visibleWidth 仅为半屏宽度，会导致右列文字被裁剪掉
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        ChapterProvider.paddingLeft.toDouble(),
        ChapterProvider.paddingTop.toDouble(),
        ChapterProvider.visibleRight.toDouble(),
        ChapterProvider.visibleBottom.toDouble(),
      ),
    );

    // 绘制当前页（对应原项目 Line 300-311）
    textPage.draw(this, canvas, pageOffset);

    if (!isScroll) {
      canvas.restore();
      return;
    }

    // 滚动翻页：绘制下一页（对应原项目 Line 314-317）
    if (!callBack.pageFactory.hasNext()) {
      canvas.restore();
      return;
    }
    final nextPage = callBack.pageFactory.nextPage;
    nextPage.draw(this, canvas, pageOffset + textPage.height);

    // 绘制下两页（对应原项目 Line 320-322）
    // 只有当偏移量还在可见区域内时才绘制第三页
    final nextPlusOffset = pageOffset + textPage.height + nextPage.height;
    if (nextPlusOffset < ChapterProvider.visibleHeight &&
        callBack.pageFactory.hasNextPlus()) {
      final nextPlusPage = callBack.pageFactory.nextPlusPage;
      nextPlusPage.draw(this, canvas, nextPlusOffset);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ContentTextPainter oldDelegate) {
    return oldDelegate.textPage != textPage ||
        oldDelegate.pageOffset != pageOffset ||
        oldDelegate.isScroll != isScroll || // 翻页方式影响是否绘制后续页
        oldDelegate.repaintCounter != repaintCounter || // 检查重绘计数器
        oldDelegate.styleVersion != styleVersion || // 检查样式版本号
        oldDelegate.aloudVersion != aloudVersion; // 检查朗读高亮版本号
  }
}

/// 回调接口（对应原项目 Line 705-716）
abstract class CallBack {
  int get headerHeight;
  TextPageFactory get pageFactory;
  PageDelegate? get pageDelegate;
  bool get isScroll;
  bool get selectAble;
  bool get previewImageByClick;
  bool get isSelectingSearchResult;
  double get visibleHeight;

  void upSelectedStart(double x, double y, double top);
  void upSelectedEnd(double x, double y);
  void onImageLongPress(double x, double y, String src);
  void onTextLongPress(TextPos textPos); // 文本长按回调（显示选择菜单）
  void onButtonClick(); // 按钮点击回调
  void onReviewClick({int count = 0, int paragraphNum = 0}); // 评论点击回调（显示段评对话框）
  void onImageClick(String imageUrl); // 图片点击回调（预览）
  void onImageLinkClick(String url); // 图片自带链接点击（clickImgWay = 2）
  void onCancelSelect();
  bool onLongScreenshotTouchEvent(dynamic event);
  String getSelectedText(); // 获取选中的文本
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  Pair(this.first, this.second);
}
