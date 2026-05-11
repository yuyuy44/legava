import 'package:flutter/material.dart';
import '../entities/text_page.dart';
import '../provider/text_page_factory.dart';
import '../delegate/page_delegate.dart';

/// 内容文本视图 - 对应原 Android 项目的 ContentTextView.kt
///
/// 注意：这是一个简化版本，完整功能需要以下模块支持：
/// - AutoPager（自动翻页）
/// - TextPage.draw() 方法
/// - ImageColumn、ButtonColumn、ReviewColumn 等列类型
/// - 文本选择相关功能
class ContentTextView extends StatefulWidget {
  final TextPage textPage;
  final bool isMainView;
  final bool longScreenshot;
  final bool isScroll;
  final CallBack callBack;

  const ContentTextView({
    super.key,
    required this.textPage,
    this.isMainView = false,
    this.longScreenshot = false,
    this.isScroll = false,
    required this.callBack,
  });

  @override
  State<ContentTextView> createState() => _ContentTextViewState();
}

class _ContentTextViewState extends State<ContentTextView> {
  late TextPage textPage;
  int pageOffset = 0;

  // 选择相关（TODO: 需要完整实现）
  // final TextPos selectStart = TextPos(0, -1, -1);
  // final TextPos selectEnd = TextPos(0, -1, -1);

  @override
  void initState() {
    super.initState();
    textPage = widget.textPage;
  }

  @override
  void didUpdateWidget(ContentTextView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.textPage != oldWidget.textPage) {
      setState(() {
        textPage = widget.textPage;
      });
    }
  }

  /// 设置内容（对应原项目 Line 78-86）
  void setContent(TextPage newTextPage) {
    setState(() {
      textPage = newTextPage;
    });
  }

  /// 滚动事件（对应原项目 Line 138-170）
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
        } else {
          pageOffset = 0;
        }
      } else if (pageOffset < -textPage.height) {
        final height = textPage.height;
        if (factory.moveToNext(upContent: true)) {
          pageOffset += height.toInt();
        } else {
          pageOffset = -height.toInt();
        }
      }
    });
  }

  /// 重置滚动位置（对应原项目 Line 204-206）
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

  /// 获取当前可见页面（对应原项目 Line 426-450）
  /// TODO: 需要完整实现
  TextPage getCurVisiblePage() {
    // TODO: 遍历所有相对位置的页面，收集可见行
    return textPage;
  }

  /// 获取朗读位置（对应原项目 Line 452-475）
  /// TODO: 需要完整实现
  Pair<int, dynamic>? getReadAloudPos() {
    // TODO: 返回第一个可见行的位置和章节索引
    return null;
  }

  /// 长按（对应原项目 Line 211-226）
  /// TODO: 需要完整实现触摸检测和列类型判断
  void longPress(double x, double y, Function(dynamic) onSelect) {
    // TODO: 实现 touch 方法和列类型判断
  }

  /// 单击（对应原项目 Line 233-254）
  /// TODO: 需要完整实现
  bool click(double x, double y) {
    // TODO: 检测按钮列、评论列、图片列的点击
    return false;
  }

  /// 选择文字（对应原项目 Line 259-270）
  /// TODO: 需要完整实现
  void selectText(double x, double y, Function(dynamic) onSelect) {
    // TODO: 实现 touchRough 方法
  }

  /// 取消选择（对应原项目 Line 572-592）
  /// TODO: 需要完整实现
  void cancelSelect({bool clearSearchResult = false}) {
    // TODO: 清除所有列的 selected 和 isSearchResult 状态
  }

  /// 获取选中的文本（对应原项目 Line 594-635）
  /// TODO: 需要完整实现
  String getSelectedText() {
    // TODO: 遍历选择的列，拼接文本
    return '';
  }

  static const double cursorWidth = 24.0;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: ContentTextPainter(
        textPage: textPage,
        pageOffset: pageOffset.toDouble(),
        isScroll: widget.isScroll,
        callBack: widget.callBack,
      ),
      child: GestureDetector(
        onTapDown: (details) {
          click(details.localPosition.dx, details.localPosition.dy);
        },
        onLongPressDown: (details) {
          longPress(details.localPosition.dx, details.localPosition.dy, (pos) {
            // TODO: 显示选择菜单
          });
        },
        onPanUpdate: (details) {
          if (widget.isScroll) {
            scroll(-details.delta.dy.toInt());
          }
        },
      ),
    );
  }
}

/// 内容文本绘制器
class ContentTextPainter extends CustomPainter {
  final TextPage textPage;
  final double pageOffset;
  final bool isScroll;
  final CallBack callBack;

  ContentTextPainter({
    required this.textPage,
    required this.pageOffset,
    required this.isScroll,
    required this.callBack,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // TODO: 需要实现 TextPage.draw() 方法
    // 绘制当前页
    // textPage.draw(canvas, pageOffset);

    if (!isScroll) return;

    // 滚动翻页：绘制下一页
    if (!callBack.pageFactory.hasNext()) return;
    final nextPage = callBack.pageFactory.nextPage;
    // nextPage.draw(canvas, pageOffset + textPage.height);

    // 绘制下两页
    if (!callBack.pageFactory.hasNextPlus()) return;
    // final nextPlusPage = callBack.pageFactory.nextPlusPage;
    // nextPlusPage.draw(canvas, pageOffset + textPage.height + nextPage.height);
  }

  @override
  bool shouldRepaint(covariant ContentTextPainter oldDelegate) {
    return oldDelegate.textPage != textPage ||
        oldDelegate.pageOffset != pageOffset;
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
  void onCancelSelect();
  bool onLongScreenshotTouchEvent(dynamic event);
}

/// 简单的 Pair 类
class Pair<A, B> {
  final A first;
  final B second;

  Pair(this.first, this.second);
}
