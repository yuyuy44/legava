import 'package:material_ui/material_ui.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/view_models/read/page/entities/page_direction.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';

import 'page_view.dart' as legado_page;

import 'package:legava/view_models/read/page/provider/text_page_factory.dart';

/// ReadView State 接口 - 供 PageDelegate 访问
///
/// 定义了 PageDelegate 需要访问的 ReadView State 方法和属性
abstract class ReadViewStateInterface {
  // 触摸相关属性
  double get startX;
  double get startY;
  double get lastX;
  double get lastY;
  double get touchX;
  double get touchY;

  // 是否滚动模式（对应原项目 ReadView.isScroll）
  bool get isScroll;

  // 滑动阈值（对应原项目 ReadView.pageSlopSquare）
  int get slopSquare;

  // 滑动阈值平方（对应原项目 ReadView.pageSlopSquare2）
  int get slopSquare2;

  // 页面视图（对应原项目 Line 32-34）
  legado_page.PageViewState? get prevPage;
  legado_page.PageViewState? get curPage;
  legado_page.PageViewState? get nextPage;

  // 填充页面（对应原项目的 fillPage）
  bool fillPage(PageDirection direction);

  /// 是否还有下一章（对应上游 AutoPager.isBookEnd 判定）
  bool hasNextChapter();

  // 刷新方法（对应原项目的 invalidate）
  void invalidate();

  // 设置起始点（对应原项目 ReadView.kt Line 219-230）
  void setStartPoint(double x, double y, {bool invalidate = true});

  // 设置触摸点（对应原项目 ReadView.kt Line 233-244）
  void setTouchPoint(double x, double y, {bool invalidate = true});

  // 页面工厂（对应原项目 ReadView.pageFactory）
  TextPageFactory get pageFactory;

  // 可见高度（对应原项目 ChapterProvider.visibleHeight）
  int get visibleHeight;

  // 异步执行（对应原项目 readView.post）
  void post(VoidCallback callback);

  // 显示 Snackbar（对应原项目 PageDelegate.snackBar）
  void showSnackBar(String message);

  // 显示"没有上一页/下一页"提示（对应原项目 PageDelegate.hasPrev/hasNext 中的 Snackbar）
  void showNoPageTip(bool isNext);

  // 停止自动翻页（对应原项目 ReadView.callBack.autoPageStop）
  // 在 hasNext 返回 false 时调用，停止自动翻页
  void autoPageStop();

  // 关闭"没有上一页/下一页"提示（对应原项目 PageDelegate.dismissSnackBar）
  void dismissNoPageTip();

  // TickerProvider（用于动画控制，对应原项目 Android 的 Choreographer）
  TickerProvider get vsync;

  // 滚动动画开始（对应原项目 ReadView.onScrollAnimStart Line 694-696）
  void onScrollAnimStart();

  // 滚动动画结束（对应原项目 ReadView.onScrollAnimStop Line 698-700）
  void onScrollAnimStop();

  // 动画中止标志（对应原项目 ReadView.isAbortAnim）
  bool get isAbortAnim;
  set isAbortAnim(bool value);

  // 默认动画速度（对应原项目 ReadView.defaultAnimationSpeed）
  int get defaultAnimationSpeed;

  // 获取当前可见页面（对应原项目 ReadView.getCurVisiblePage）
  TextPage getCurVisiblePage();

  // 当前书籍（对应原项目 ReadBook.book）
  Book? get book;

  // ========== 页面布局信息（供 PageDelegate 渲染全页使用）==========
  // 对应原项目 ReadView.onSizeChanged 传递完整尺寸给 PageDelegate，
  // PageDelegate 通过 screenshot() 获取包含 header/footer 的完整 PageView 截图。
  // Flutter 中无 prevPage/nextPage widget，需在 delegate 中手动绘制全页。

  /// 状态栏高度（hideStatusBar 时为 0）
  double get pageStatusBarHeight;

  /// 导航栏高度（hideNavigationBar 时为 0）
  double get pageNavBarHeight;

  /// Header 区域高度（padding + tipRow + divider，showHeader=false 时为 0）
  double get pageHeaderHeight;

  /// Footer 区域高度（divider + padding + tipRow，showFooter=false 时为 0）
  double get pageFooterHeight;

  /// 内容区域 Y 偏移（= statusBar + header）
  double get pageContentOffsetY;

  /// 内容区域高度
  int get pageContentHeight;

  /// 当前电量（对应 PageView.battery）
  int get pageBattery;

  // ========== 供阅读页通过 GlobalKey 调用的方法 ==========
  // 原先这些调用都是 `(_readViewKey.currentState as dynamic).xxx()`，
  // 方法名/参数写错不会被编译期发现。纳入接口后由编译器保证。

  /// 更新内容（对应原项目 ReadView.upContent Line 565-587）
  void upContent({int relativePosition = 0, bool resetPageOffset = true});

  /// 失效文本页面缓存（对应原项目 ReadView.invalidateTextPage Line 682-692）
  void invalidateTextPage();

  /// 获取当前选中的文本
  String getSelectText();

  /// 从当前选区创建标注（对应原项目 menu_highlight），选区无效时返回 null
  BookHighlight? createHighlight([HighlightStyle? style]);

  /// 取消选择
  void cancelSelect();

  /// 键盘/按键翻页（对应原项目 ReadView.keyTurnPage）
  void keyTurnPage(PageDirection direction);

  /// 更新翻页动画（对应原项目 Line 522-558）
  void upPageAnim();

  /// 更新时间显示
  void upTime();

  /// 更新电量显示
  void upBattery(int battery);

  /// 系统字体缩放（对应上游 Widget 树里的 MediaQuery.textScalerOf）
  ///
  /// 翻页动画里手绘页眉/页脚时必须使用同一个 [TextScaler]：
  /// `TextPainter` 默认是 `TextScaler.noScaling`，而真实 Widget 会跟随系统
  /// 字体大小。两者不一致时，动画帧与静态页的文字字号/行高不同，
  /// 翻页过程中和翻页后就会看到页眉页脚文字「抖动/跳一下」。
  TextScaler get textScaler;
}
