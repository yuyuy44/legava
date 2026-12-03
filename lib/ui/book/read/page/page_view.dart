import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:legava/utils/app_navigator.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart'; // Clipboard, ClipboardData
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book.dart'; // Book
import 'package:legava/data/entities/bookmark.dart'; // Bookmark
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/ui/display_safety.dart'; // DisplaySafety（异形屏安全区）
import 'package:legava/helpers/config/read_book_config.dart'; // ReadBookConfig
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightStyle
import 'package:legava/utils/string_extensions.dart'; // isAbsUrl
import 'package:legava/helpers/config/read_tip_config.dart'; // ReadTipConfig
import 'package:legava/view_models/read_book.dart'; // ReadBook
import 'package:legava/ui/widget/battery_view.dart'; // BatteryView
import 'package:legava/utils/app_i18n.dart';
import 'package:share_plus/share_plus.dart'; // SharePlus
import 'package:url_launcher/url_launcher.dart'; // launchUrl

import 'api/data_source.dart'; // DataSource（统一接口）
import 'delegate/page_delegate.dart';

import 'package:legava/view_models/read/page/entities/bookmark_indicator_geometry.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart'; // TextChapter
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/text_pos.dart';
import 'package:legava/view_models/read/page/provider/text_page_factory.dart';
import 'package:legava/ui/book/read/review_detail_dialog.dart'; // ReviewDetailDialog

import 'view/content_text_view.dart';
import 'view/content_text_view_state_interface.dart'; // ContentTextViewStateInterface
import 'package:legava/utils/app_toast.dart';

/// 当前书籍的书签流（对应原项目 observeBookmarks + flowByBook）
///
/// 书签标志需要**响应式**地跟随书签表变化：加/删书签后，标志要立即出现/消失。
/// 上游在 ReadBookActivity 里用 flowByBook 收集书签再 upBookmarkIndicator；
/// legava 用 Riverpod 观察同一个流，page_view 里 watch 它即可自动刷新。
///
/// key 为 (bookName, bookAuthor)；书籍未加载时用空串，flowByBook('','') 返回空流。
final bookmarksProvider = StreamProvider.autoDispose
    .family<List<Bookmark>, (String, String)>((ref, key) {
      return appDb.bookmarkDao.flowByBook(key.$1, key.$2);
    });

/// 页面视图 - 对应原 Android 项目的 PageView.kt
///
/// 集成 BatteryView（电池显示）、ReadBookConfig（阅读配置）、AutoPager（自动翻页）等模块
class PageView extends ConsumerStatefulWidget {
  final bool isMainView;
  final bool isScroll;

  /// 样式预览模式：复用真实排版与渲染，但禁用进度写回、书签、
  /// 图片预载等副作用，避免污染正在阅读的书。
  final bool previewMode;
  final VoidCallback? onSizeChanged;
  final void Function(double x, double y, double top)? onSelectedStartChanged;
  final void Function(double x, double y)? onSelectedEndChanged;

  /// 图片长按回调（对应原项目 ReadBookActivity.onImageLongPress）
  final void Function(double x, double y, String src)? onImageLongPress;

  const PageView({
    super.key,
    this.isMainView = false,
    this.isScroll = false,
    this.previewMode = false,
    this.onSizeChanged,
    this.onSelectedStartChanged,
    this.onSelectedEndChanged,
    this.onImageLongPress,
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

  /// 页眉/页脚提示文字的**基准样式**（由 build 时计算并暴露）
  ///
  /// 必须是 `DefaultTextStyle.merge(fontSize: 12)` 的结果，不能是裸的
  /// `TextStyle(fontSize: 12)`：真实 Text 会继承 DefaultTextStyle
  /// （字体族/行高/字距），而翻页动画 `HorizontalPageDelegate.drawFullPage`
  /// 用 TextPainter 手绘同一行文字。两边样式不一致时，行高差 4.8px、
  /// 字距差 0.3/字符，动画起停（图层切换）就会看到文字「跳一下」——即
  /// 真机反馈的页眉页脚抖动。
  TextStyle? tipDefaultStyle;

  /// 页眉/页脚文字在**真实 Text** 里还会从环境继承的三样东西：
  ///
  /// - `textHeightBehavior`：来自 `DefaultTextStyle` / `DefaultTextHeightBehavior`，
  ///   影响首末行的行高分配（默认值不同会让整行基线上下偏 1~2px）；
  /// - `locale`：`Text` 用 `Localizations.maybeLocaleOf` 选字体回退，
  ///   中文/日文汉字在不同 locale 下字形不同；
  /// - `boldText`：系统「粗体文本」无障碍开关，`Text` 会自动加粗。
  ///
  /// `TextPainter` 默认这三项全是 null/false，所以翻页动画手绘出来的
  /// 页眉页脚与静止状态不一致（看起来就是字一直在变）。
  TextHeightBehavior? tipTextHeightBehavior;
  Locale? tipLocale;
  bool tipBoldText = false;

  // 截图绘制用 Paint（对应原项目 view.screenshotPaint）
  // 缓存为 final 实例字段，避免每次 screenshot 内联构造
  final Paint _screenshotPaint = Paint();

  // RepaintBoundary key（用于截图）
  final GlobalKey repaintKey = GlobalKey();

  // ContentTextView key（用于滚动和获取选中状态）
  final GlobalKey contentTextViewKey = GlobalKey();

  /// ContentTextView 的状态（_ContentTextViewState 是私有类，经接口访问）
  ///
  /// 这是本类里唯一的强转点。此前各方法都是 `(state as dynamic).xxx()`，
  /// 成员写错或**根本不存在**都不会被编译期发现 —— setAutoPager、
  /// getter selectedText、getter selectStartPos 三处就是这样，运行时必抛
  /// NoSuchMethodError。
  ContentTextViewStateInterface? get contentTextViewState =>
      contentTextViewKey.currentState as ContentTextViewStateInterface?;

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

      if (widget.previewMode) {
        // 预览页不刷新进度，也不写回阅读状态
      } else if (widget.isMainView && !widget.isScroll) {
        setProgress(page);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setProgress(page);
        });
      }

      if (resetPageOffset) {
        _resetPageOffset();
      }
    });
  }

  /// 重置滚动位置（对应原项目 Line 345-347）
  void _resetPageOffset() {
    contentTextViewState?.resetPageOffset();
  }

  /// 设置进度信息（对应原项目 Line 352-368）
  void setProgress(TextPage page) {
    // 触发 UI 更新，_buildFooter 中的 Consumer 会重新获取最新数据
    setState(() {});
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
  ///
  /// 已移除：_ContentTextViewState 上并没有 setAutoPager，此前经 dynamic
  /// 调用一执行就抛 NoSuchMethodError；且该方法全项目无调用方。

  /// 设置滚动模式（对应原项目 Line 378-381）
  void setIsScroll(bool value) {
    setState(() {
      // isScroll = value;
    });
  }

  /// 滚动事件（对应原项目 Line 386-388）
  void scroll(int offset) {
    // 对应原项目: binding.contentTextView.scroll(offset)
    // 调用 ContentTextView 的 scroll 方法
    // 由于 _ContentTextViewState 是私有的，这里使用 dynamic
    contentTextViewState?.scroll(offset);
  }

  /// 更新选择功能（对应原项目 Line 393-395）
  void updateSelectAble(bool selectAble) {
    // 写入 _ContentTextViewState 的逐视图开关。
    // 该类并没有 updateSelectAble 方法（选择可用性原本只读 AppConfig），
    // 原先转发到不存在的方法会在自动翻页启停时抛 NoSuchMethodError。
    contentTextViewState?.selectAbleOverride = selectAble;
  }

  /// 取消选择（对应原项目 PageView.cancelSelect）
  void cancelSelect() {
    contentTextViewState?.cancelSelect();
  }

  /// 单击事件（对应原项目 Line 401-403）
  bool onClick(double x, double y) {
    return contentTextViewState?.click(x, y - headerHeight) ?? false;
  }

  /// 长按事件（对应原项目 Line 408-413）
  void longPress(double x, double y, void Function(TextPos textPos) select) {
    contentTextViewState?.longPress(x, y - headerHeight, select);
  }

  /// 选择文本（对应原项目 Line 418-423）
  void selectText(double x, double y, void Function(TextPos textPos) select) {
    contentTextViewState?.selectText(x, y - headerHeight, select);
  }

  /// 获取当前可见页面（对应原项目 Line 425-427）
  TextPage getCurVisiblePage() {
    return contentTextViewState?.getCurVisiblePage() ?? textPage;
  }

  /// 获取朗读位置（对应原项目 Line 429-431）
  Pair<int, dynamic>? getReadAloudPos() {
    // 注意：本文件末尾也定义了一个 Pair，与 content_text_view.dart 的 Pair
    // 是两个**互不相干**的类型。此前经 dynamic 返回时类型不被检查，
    // 调用方拿到的是另一个类的实例；这里显式拆开重建，保持本类声明的类型。
    final pos = contentTextViewState?.getReadAloudPos();
    if (pos == null) return null;
    return Pair<int, dynamic>(pos.first, pos.second);
  }

  /// 标记为主视图（对应原项目 Line 433-436）
  void markAsMainView() {
    setState(() {
      // isMainView = true;
    });
  }

  /// 创建书签（对应原项目 Line 490-492）
  dynamic createBookmark() {
    return contentTextViewState?.createBookmark();
  }

  /// 从当前选区创建标注（对应原项目 menu_highlight）
  dynamic createHighlight([HighlightStyle? style]) {
    return contentTextViewState?.createHighlight(style);
  }

  /// 获取选中文字（对应原项目 Line 500）
  String get selectedText {
    return contentTextViewState?.selectedText ?? '';
  }

  /// 获取选择起始位置（对应原项目 Line 502）
  TextPos? get selectStartPos {
    return contentTextViewState?.selectStartPos;
  }

  /// 移动选择起始位置（对应原项目 ContentTextView Line 498-500）
  void selectStartMoveIndex(TextPos textPos) {
    contentTextViewState?.selectStartMoveIndex(textPos);
  }

  void selectEndMoveIndex(TextPos textPos) {
    contentTextViewState?.selectEndMoveIndex(textPos);
  }

  void selectStartMove(double x, double y) {
    contentTextViewState?.selectStartMove(x, y - headerHeight);
  }

  /// 只读命中查询（不改动选择状态）
  ({TextPos pos, TextPage page})? textPosAt(double x, double y) =>
      contentTextViewState?.textPosAt(x, y - headerHeight);

  void selectEndMove(double x, double y) {
    contentTextViewState?.selectEndMove(x, y - headerHeight);
  }

  String getSelectedText() {
    try {
      return contentTextViewState?.getSelectedText() ?? '';
    } catch (_) {
      return '';
    }
  }

  /// 截取页面图像（对应原项目 ViewExtensions.kt Line 189-195）
  ///
  /// 使用 RepaintBoundary + toImage() 将 Widget 渲染为 Picture
  Future<void> screenshot(dynamic canvasRecorder) async {
    try {
      final renderObject = repaintKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) return;

      // 等待帧绘制完成，避免 debugNeedsPaint 断言失败
      if (renderObject.debugNeedsPaint) {
        await _waitForFrame();
        if (renderObject.debugNeedsPaint) return;
      }

      final image = await renderObject.toImage();

      // 将 image 绘制到 canvasRecorder
      if (canvasRecorder is ui.PictureRecorder) {
        // 检查 recorder 是否仍在录制状态
        if (canvasRecorder.isRecording) {
          final canvas = Canvas(canvasRecorder);
          canvas.drawImage(image, Offset.zero, _screenshotPaint);
        }
      }

      // 释放 image 资源
      image.dispose();
    } catch (e) {
      debugPrint('PageView.screenshot error: $e');
    }
  }

  /// 等待下一帧绘制完成
  Future<void> _waitForFrame() async {
    final completer = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      completer.complete();
    });
    await completer.future;
  }

  @override
  Widget build(BuildContext context) {
    // 跟随系统夜间模式时，亮度变化需触发重建以重新解析昼夜背景/文字色
    MediaQuery.platformBrightnessOf(context);

    // 对应原项目 upTipStyle 中 headerMode/footerMode 逻辑
    // 使用 instance.config 尊重 shareLayout 配置（与 read_view.dart / delegate 保持一致）
    final config = ReadBookConfig.instance.config;
    final hideStatusBar = ReadBookConfig.instance.hideStatusBar;
    final hideNavigationBar = ReadBookConfig.instance.hideNavigationBar;

    // headerMode: 0=状态栏显示时隐藏, 1=始终显示, 2=始终隐藏
    final headerMode = ReadTipConfig.headerMode;
    final showHeader =
        headerMode == 1 ||
        (!(headerMode == 2) && hideStatusBar); // 0: 状态栏隐藏时才显示header

    // footerMode: 0=始终显示, 1=始终隐藏
    final footerMode = ReadTipConfig.footerMode;
    final showFooter = footerMode != 1;

    // 异形屏（刘海 / 挖孔 / 灵动岛）适配 —— iOS 与 Android 同一套逻辑：
    // DisplaySafety 取 viewPadding 与 padding 的较大值，隐藏状态栏后
    // 挖孔/灵动岛的高度仍然有效（padding 会被系统置 0，viewPadding 不会）。
    //
    // - readBodyToLh（「扩展到刘海」）：false 时正文避让顶部剪裁区；
    // - paddingDisplayCutouts（「刘海适配」）：额外避让左右/底部（横屏侧边挖孔）。
    final cutoutInsets = DisplaySafety.contentInsetsOf(
      context,
      extendToCutout: true, // 顶部单独处理（见 statusBarHeight）
      paddingCutouts: AppConfig.instance.paddingDisplayCutouts,
    );

    // 顶部占位高度：与 ReadView 排版用的高度**必须同源**，
    // 否则正文会比实际区域高，画到底部信息栏下面
    // （见 DisplaySafety.readerStatusBarHeight）。
    final statusBarHeight =
        DisplaySafety.readerStatusBarHeight(context, showHeader: showHeader);
    // 对应原项目 PageView.headerHeight: h1(状态栏) + h2(提示行) + paddingTop
    // headerHeight 用于 onClick/longPress 等方法的 y 坐标偏移
    final headerRowHeight = showHeader ? 20.0 : 0.0;
    final headerPaddingHeight = showHeader
        ? (config.headerPaddingTop + config.headerPaddingBottom).toDouble()
        : 0.0;
    final headerDividerHeight = (showHeader && config.showHeaderLine)
        ? 0.5
        : 0.0;
    headerHeight =
        statusBarHeight +
        headerRowHeight +
        headerPaddingHeight +
        headerDividerHeight;
    // 底部安全区不再单独占位：页脚自己控制到屏幕底的距离，
    // 否则页脚下边距拉到 0 后仍有一段无法消除的空白。
    footerHeight = 0.0;

    // 当前书籍的书签列表（响应式）：加/删书签后，书签标志自动刷新。
    // 对应原项目 observeBookmarks 收集的 bookmarks 字段。
    final book = ref.watch(readBookProvider).book;
    final bookmarksAsync = ref.watch(
      bookmarksProvider((book?.name ?? '', book?.author ?? '')),
    );
    final bookmarks = bookmarksAsync.value ?? const <Bookmark>[];
    // 当前页是否有书签（对应原项目 upBookmarkIndicator 的 hasBookmark）
    final hasBookmark = bookmarks.any(
      (m) =>
          m.chapterIndex == textPage.chapterIndex &&
          textPage.containPos(m.chapterPos),
    );

    // 提示文字颜色（对应原项目 upStyle 中 tipColor 逻辑）
    final tipColor = _getTipColor();

    // 分隔线颜色（对应原项目 upStyle 中 tipDividerColor 逻辑）
    final tipDividerColor = _getTipDividerColor();

    // 提示文字基准样式：与翻页动画手绘共用（见 [tipDefaultStyle] 说明）
    tipDefaultStyle = DefaultTextStyle.of(context).style;
    tipTextHeightBehavior =
        DefaultTextStyle.of(context).textHeightBehavior ??
        DefaultTextHeightBehavior.maybeOf(context);
    tipLocale = Localizations.maybeLocaleOf(context);
    tipBoldText = MediaQuery.boldTextOf(context);

    // 背景信息（对应原项目 PageView.upBg 的 LayerDrawable）
    // 纯色背景直接用当前 drawable 的颜色——系统夜间切换后 curBgStr() 立即变，
    // 不依赖 bgMeanColor 静态缓存（那个只有 upBg() 才重算，切换时不会调）。
    // 图片背景的可视主色用缓存（需异步取色），图片层单独叠在上面。
    final bgDrawable = ReadBookConfig.instance.config.curBgDrawable();
    final bgColor = bgDrawable.color != null
        ? Color(bgDrawable.color!)
        : _getBackgroundColor();
    // 背景图按屏幕宽度降采样（对应原项目 Glide 自动降采样到 View 尺寸）
    final bgTargetWidth =
        (MediaQuery.sizeOf(context).width *
                MediaQuery.devicePixelRatioOf(context))
            .round();
    DecorationImage? bgImage;
    if (bgDrawable.isAsset) {
      bgImage = DecorationImage(
        image: ResizeImage(
          AssetImage('assets/${bgDrawable.assetPath}'),
          width: bgTargetWidth,
        ),
        fit: BoxFit.cover,
      );
    } else if (bgDrawable.isImage) {
      bgImage = DecorationImage(
        image: ResizeImage(
          FileImage(File(bgDrawable.imagePath!)),
          width: bgTargetWidth,
        ),
        fit: BoxFit.cover,
      );
    } else if (bgDrawable.isNetwork) {
      bgImage = DecorationImage(
        image: ResizeImage(
          NetworkImage(bgDrawable.networkUrl!),
          width: bgTargetWidth,
        ),
        fit: BoxFit.cover,
      );
    }

    return RepaintBoundary(
      key: repaintKey,
      child: DecoratedBox(
        decoration: BoxDecoration(color: bgColor, image: bgImage),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 状态栏占位（对应原项目 vwStatusBar）
                // 仅占用状态栏高度，header 区域由下方 Padding+TipRow+Divider 自行布局
                // 此前误用 headerHeight 导致内容起始 Y 比 delegate 的 pageContentOffsetY
                // 多出约 20px（row+padding+divider），翻页动画移交瞬间产生抖动
                // 隐藏状态栏 + 显示页眉时高度为 0，页眉贴顶不再留空白
                if (statusBarHeight > 0) SizedBox(height: statusBarHeight),

                // Header 区域（对应原项目 llHeader）
                if (showHeader)
                  Padding(
                    padding: EdgeInsets.only(
                      left:
                          config.headerPaddingLeft.toDouble() +
                          cutoutInsets.left,
                      top: config.headerPaddingTop.toDouble(),
                      right:
                          config.headerPaddingRight.toDouble() +
                          cutoutInsets.right,
                      bottom: config.headerPaddingBottom.toDouble(),
                    ),
                    child: _buildTipRow(
                      leftType: ReadTipConfig.tipHeaderLeft,
                      middleType: ReadTipConfig.tipHeaderMiddle,
                      rightType: ReadTipConfig.tipHeaderRight,
                      tipColor: tipColor,
                      isHeader: true,
                    ),
                  ),

                // 顶部分隔线（对应原项目 vwTopDivider）
                if (showHeader && config.showHeaderLine)
                  Divider(height: 0.5, thickness: 0.5, color: tipDividerColor),

                // 主要内容区域
                Expanded(
                  child: Padding(
                    // 横屏/挖孔在侧边时避让左右 inset（paddingDisplayCutouts 开启时）；
                    // 隐藏导航栏时顺带避让底部 home indicator 区域。
                    padding: EdgeInsets.only(
                      left: cutoutInsets.left,
                      right: cutoutInsets.right,
                      bottom: hideNavigationBar ? cutoutInsets.bottom : 0,
                    ),
                    child: ContentTextView(
                      key: contentTextViewKey,
                      textPage: textPage,
                      isMainView: widget.isMainView,
                      isScroll: widget.isScroll,
                      callBack: _buildCallBack(),
                      previewMode: widget.previewMode,
                    ),
                  ),
                ),

                // 底部分隔线（对应原项目 vwBottomDivider）
                if (showFooter && config.showFooterLine)
                  Divider(height: 0.5, thickness: 0.5, color: tipDividerColor),

                // Footer 区域（对应原项目 llFooter）
                if (showFooter)
                  Padding(
                    padding: EdgeInsets.only(
                      left:
                          config.footerPaddingLeft.toDouble() +
                          cutoutInsets.left,
                      top: config.footerPaddingTop.toDouble(),
                      right:
                          config.footerPaddingRight.toDouble() +
                          cutoutInsets.right,
                      bottom: config.footerPaddingBottom.toDouble(),
                    ),
                    child: _buildTipRow(
                      leftType: ReadTipConfig.tipFooterLeft,
                      middleType: ReadTipConfig.tipFooterMiddle,
                      rightType: ReadTipConfig.tipFooterRight,
                      tipColor: tipColor,
                      isHeader: false,
                    ),
                  ),

              ],
            ),
            // 书签标志（对应原项目 pageBookmarkIndicator）：开关开启、非滚动模式
            // 且**当前页有书签**时才显示。之前只判断开关，导致标志在所有页面常驻。
            if (!widget.previewMode &&
                AppConfig.instance.pullToToggleBookmark &&
                !widget.isScroll &&
                hasBookmark)
              _buildBookmarkIndicator(
                tipColor: tipColor,
                statusBarHeight: statusBarHeight,
                hideStatusBar: hideStatusBar,
                showHeader: showHeader,
                config: config,
              ),
          ],
        ),
      ),
    );
  }

  /// 书签标志（对应原项目 PageView.pageBookmarkIndicator + BookmarkIndicatorGeometry）
  ///
  /// 位置与 header 右提示行基线对齐，用已移植的几何函数算 top / marginRight。
  /// 只在下拉切换书签开启时显示（[AppConfig.pullToToggleBookmark]）。
  Widget _buildBookmarkIndicator({
    required Color tipColor,
    required double statusBarHeight,
    required bool hideStatusBar,
    required bool showHeader,
    required Config config,
  }) {
    const size = 14.0;
    // 顶部实际占位就是这个值（隐藏状态栏但未扩展到刘海时仍为剪裁区高度）
    final rootTop = statusBarHeight;
    // header 右提示行的近似基线：状态栏 + 顶部内边距 + 行内基线下移量。
    // Flutter 里没有 Text 的 baseline 可直接拿，这里用行高 * 0.75 近似。
    final baseline =
        rootTop +
        (showHeader ? config.headerPaddingTop.toDouble() : 0.0) +
        (showHeader ? 20.0 : 0.0) * 0.75;
    final top = BookmarkIndicatorGeometry.top(baseline, size, 0, rootTop);
    final right = BookmarkIndicatorGeometry.marginRight(
      0,
      showHeader ? config.headerPaddingRight.toDouble() : 0.0,
      0,
    );
    return Positioned(
      top: top,
      right: right,
      child: Icon(Icons.bookmark, size: size, color: tipColor),
    );
  }

  /// 构建 Header/Footer 提示行（对应原项目布局 llHeader/llFooter）
  ///
  /// 使用 Stack 实现左-中-右三栏布局：
  /// - 左侧：Expanded 占据剩余空间
  /// - 中间：居中显示
  /// - 右侧：右对齐
  Widget _buildTipRow({
    required int leftType,
    required int middleType,
    required int rightType,
    required Color tipColor,
    required bool isHeader,
  }) {
    // 自定义模板：页眉/页脚各取对应位置的（对应上游 Config.tip*Template）
    final tipConfig = ReadBookConfig.durConfig;
    final leftTemplate = isHeader
        ? tipConfig.tipHeaderLeftTemplate
        : tipConfig.tipFooterLeftTemplate;
    final middleTemplate = isHeader
        ? tipConfig.tipHeaderMiddleTemplate
        : tipConfig.tipFooterMiddleTemplate;
    final rightTemplate = isHeader
        ? tipConfig.tipHeaderRightTemplate
        : tipConfig.tipFooterRightTemplate;

    final leftVisible = leftType != ReadTipConfig.none;
    final middleVisible = middleType != ReadTipConfig.none;
    final rightVisible = rightType != ReadTipConfig.none;

    // 对应原项目：tvFooterLeft.isInvisible = tipFooterLeft == none
    // footerLeft 使用 invisible（保留空间），其他使用 gone（不保留空间）
    final leftMaintainSpace = !isHeader;

    return SizedBox(
      height: 20.0,
      child: Stack(
        children: [
          // 左侧和右侧
          Row(
            children: [
              // 左侧提示（对应原项目 tvHeaderLeft/tvFooterLeft）
              if (leftMaintainSpace)
                Expanded(
                  child: Visibility(
                    visible: leftVisible,
                    maintainSize: true,
                    maintainAnimation: true,
                    maintainState: true,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildTipWidget(
                        leftType,
                        tipColor,
                        template: leftTemplate,
                      ),
                    ),
                  ),
                )
              else if (leftVisible)
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: _buildTipWidget(
                      leftType,
                      tipColor,
                      template: leftTemplate,
                    ),
                  ),
                )
              else
                const Expanded(child: SizedBox.shrink()),

              // 右侧提示（对应原项目 tvHeaderRight/tvFooterRight，marginLeft=3dp）
              if (rightVisible)
                Padding(
                  padding: const EdgeInsets.only(left: 3),
                  child: _buildTipWidget(
                    rightType,
                    tipColor,
                    template: rightTemplate,
                  ),
                ),
            ],
          ),

          // 中间提示（对应原项目 tvHeaderMiddle/tvFooterMiddle，居中）
          if (middleVisible)
            Center(
              child: _buildTipWidget(
                middleType,
                tipColor,
                template: middleTemplate,
              ),
            ),
        ],
      ),
    );
  }

  /// 根据提示类型构建对应的 Widget（对应原项目 upTipStyle 中各 tipView 赋值逻辑）
  /// 解析页眉页脚自定义模板（对应上游 Config.tip*Template）
  ///
  /// 中文占位符与上游 ReaderInfoTemplate 一致；英文占位符为本端既有格式，
  /// 两套都支持以免升级后旧模板失效。模板为空返回 null（走类型渲染）。
  String? _resolveTipTemplate(String? template) {
    if (template == null || template.isEmpty) return null;
    final preview = widget.previewMode;
    final time = _formatTime(DateTime.now());
    final pageText = preview ? '1/10' : _getPageText();
    final bookName = preview
        ? 'example'.getString(context)
        : ref.read(readBookProvider).book?.name ?? '';
    final chapterTitle = preview
        ? 'read_style_preview_title'.getString(context)
        : textPage.title;
    final chapterNo = preview ? '1' : '${textPage.chapterIndex + 1}';
    final chapterTotal = preview ? '10' : '${textPage.chapterSize}';
    final progress = preview ? '10%' : textPage.readProgress;
    final replacements = <String, String>{
      // 上游中文占位符
      '{书名}': bookName,
      '{章节}': chapterTitle,
      '{时间}': time,
      '{电量}': preview ? '80%' : '$battery%',
      '{电量图标数值}': preview ? '80%' : '$battery%',
      '{页码}': pageText,
      '{总页数}': pageText,
      '{阅读进度}': progress,
      '{章节序号}': chapterNo,
      '{章节总数}': chapterTotal,
      // 本端既有英文占位符
      '{time}': time,
      '{battery}': preview ? '80%' : '$battery%',
      '{chapterTitle}': chapterTitle,
      '{page}': pageText,
    };
    var result = template;
    replacements.forEach((key, value) {
      result = result.replaceAll(key, value);
    });
    return result;
  }

  Widget _buildTipWidget(int tipType, Color tipColor, {String? template}) {
    // 用 build 时暴露的 DefaultTextStyle 基准（含字体族/行高/字距），
    // 保证与 HorizontalPageDelegate.drawFullPage 的手绘完全一致
    var style = (tipDefaultStyle ?? const TextStyle()).merge(
      TextStyle(fontSize: ReadTipConfig.tipTextSize.toDouble(), color: tipColor),
    );
    // Text 会自动应用系统「粗体文本」开关；这里显式合并一次，
    // 使手绘侧（delegate）用同一份样式时结果一致（合并是幂等的）
    if (tipBoldText) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }

    // 自定义模板优先（对应上游 Config.tip*Template）：
    // 模板里支持 {time} / {battery} / {chapterTitle} / {page} 占位符，
    // 替换后直接显示；模板为空才走类型渲染。
    final resolved = _resolveTipTemplate(template);
    if (resolved != null) {
      return Text(
        resolved,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    // 预览模式：页眉页脚显示示例值，不泄漏正在读的书的标题/进度/书名
    if (widget.previewMode) {
      switch (tipType) {
        case ReadTipConfig.chapterTitle:
          return Text(
            'read_style_preview_title'.getString(context),
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        case ReadTipConfig.battery:
          return BatteryView(battery: 80, isBattery: true, color: tipColor);
        case ReadTipConfig.page:
          return Text('1/10', style: style, maxLines: 1);
        case ReadTipConfig.totalProgress:
          return Text('10%', style: style, maxLines: 1);
        case ReadTipConfig.pageAndTotal:
          return Text('1/10  10%', style: style, maxLines: 1);
        case ReadTipConfig.bookName:
          return Text(
            'example'.getString(context),
            style: style,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        case ReadTipConfig.timeBattery:
          return BatteryView(
            battery: 80,
            isBattery: true,
            text: '12:30',
            color: tipColor,
          );
        case ReadTipConfig.totalProgress1:
          return Text('1/10', style: style, maxLines: 1);
        case ReadTipConfig.timeBatteryPercentage:
          return Text('12:30 80%', style: style, maxLines: 1);
        case ReadTipConfig.batteryPercentage:
          return Text('80%', style: style, maxLines: 1);
        default:
          break;
      }
    }

    switch (tipType) {
      case ReadTipConfig.none:
        return const SizedBox.shrink();

      case ReadTipConfig.chapterTitle:
        // 对应原项目 tvTitle
        return Text(
          textPage.title,
          style: style,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        );

      case ReadTipConfig.time:
        // 对应原项目 tvTime
        // 单行 + 省略号：与翻页动画里的手绘保持一致，也避免长文本换行溢出 20px 行
        return Text(
          _formatTime(DateTime.now()),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );

      case ReadTipConfig.battery:
        // 对应原项目 tvBattery（电池图标模式）
        return BatteryView(battery: battery, isBattery: true, color: tipColor);

      case ReadTipConfig.page:
        // 对应原项目 tvPage
        return Text(
          _getPageText(),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );

      case ReadTipConfig.totalProgress:
        // 对应原项目 tvTotalProgress
        return Text(
          textPage.readProgress,
          style: style,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );

      case ReadTipConfig.pageAndTotal:
        // 对应原项目 tvPageAndTotal
        return Text(
          '${_getPageText()}  ${textPage.readProgress}',
          style: style,
        );

      case ReadTipConfig.bookName:
        // 对应原项目 tvBookName
        return Text(
          ref.watch(readBookProvider).book?.name ?? '',
          style: style,
          overflow: TextOverflow.ellipsis,
          maxLines: 1,
        );

      case ReadTipConfig.timeBattery:
        // 对应原项目 tvTimeBattery（时间+电池图标）
        return BatteryView(
          battery: battery,
          isBattery: true,
          text: _formatTime(DateTime.now()),
          color: tipColor,
        );

      case ReadTipConfig.timeBatteryPercentage:
        // 对应原项目 tvTimeBatteryP（时间+电池百分比）
        return Text('${_formatTime(DateTime.now())} $battery%', style: style);

      case ReadTipConfig.batteryPercentage:
        // 对应原项目 tvBatteryP（电池百分比）
        return Text('$battery%', style: style);

      case ReadTipConfig.totalProgress1:
        // 对应原项目 tvTotalProgress1（章节进度 chapterIndex+1/chapterSize）
        return Text(
          '${textPage.chapterIndex + 1}/${textPage.chapterSize}',
          style: style,
        );

      default:
        return const SizedBox.shrink();
    }
  }

  /// 获取页码文本（对应原项目 setProgress 中 tvPage/tvPageAndTotal 的页码部分）
  String _getPageText() {
    // 对应原项目 textChapter.isCompleted（检查章节是否排版完成）
    if (textPage.textChapter.isCompleted) {
      return '${textPage.index + 1}/${textPage.pageSize}';
    } else {
      final pageSizeInt = textPage.pageSize;
      final pageSize = pageSizeInt <= 0 ? '-' : '~$pageSizeInt';
      return '${textPage.index + 1}/$pageSize';
    }
  }

  /// 获取提示文字颜色（对应原项目 upStyle 中 tipColor 逻辑）
  ///
  /// tipColor == 0 时使用 textColor，否则使用 tipColor
  Color _getTipColor() {
    final tipColorInt = ReadTipConfig.tipColor;
    if (tipColorInt == 0) {
      return Color(ReadBookConfig.instance.textColor);
    }
    return Color(tipColorInt);
  }

  /// 获取分隔线颜色（对应原项目 upStyle 中 tipDividerColor 逻辑）
  ///
  /// tipDividerColor == -1 时使用默认分隔线颜色
  /// tipDividerColor == 0 时使用文字颜色
  /// 其他值直接作为颜色值
  Color _getTipDividerColor() {
    final dividerColorInt = ReadTipConfig.tipDividerColor;
    if (dividerColorInt == -1) {
      // 默认分隔线颜色（对应原项目 R.color.divider）
      return const Color(0x1F000000);
    } else if (dividerColorInt == 0) {
      return Color(ReadBookConfig.instance.textColor);
    }
    return Color(dividerColorInt);
  }

  /// 格式化时间
  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  /// 获取背景颜色（对应原项目 PageView.upBg 的 bgMeanColor 底层）
  ///
  /// 使用 ReadBookConfig.bgMeanColor（由 upBg() 计算，纯色背景为配置颜色，
  /// 图片背景为采样主色）。仿真翻页背面同样使用 bgMeanColor，保证一致。
  Color _getBackgroundColor() {
    final bgMeanColor = ReadBookConfig.bgMeanColor;
    // bgMeanColor 为 0 时表示未初始化，使用白色作为默认值
    return Color(bgMeanColor != 0 ? bgMeanColor : 0xFFFFFFFF);
  }

  /// 构建 CallBack（对应原项目 ContentTextView 需要的回调）
  CallBack _buildCallBack() {
    final cb = _PageViewCallBack(this, pageFactory: pageFactory);
    cb.onSelectedStartChanged = widget.onSelectedStartChanged;
    cb.onSelectedEndChanged = widget.onSelectedEndChanged;
    cb.onImageLongPressCallback = widget.onImageLongPress;
    return cb;
  }
}

/// PageView 的 CallBack 实现
class _PageViewCallBack implements CallBack {
  final PageViewState pageViewState;
  final TextPageFactory _pageFactory;

  void Function(double x, double y, double top)? onSelectedStartChanged;
  void Function(double x, double y)? onSelectedEndChanged;
  void Function(double x, double y, String src)? onImageLongPressCallback;

  _PageViewCallBack(this.pageViewState, {required this._pageFactory});

  @override
  int get headerHeight => pageViewState.headerHeight.toInt();

  @override
  double get visibleHeight {
    // 对应原项目 ChapterProvider.visibleHeight = viewHeight - paddingTop - paddingBottom
    // 这里返回的是内容区域可见高度（供 ContentTextView.scroll 使用）
    // headerHeight 已包含状态栏+提示行高度，footerHeight 是导航栏高度
    // 还需要减去底部提示行高度
    // 与 footerHeight 同源：底部安全区不单独占位，页脚自己控制位置
    const navBarHeight = 0.0;

    final config = ReadBookConfig.instance.config;
    final footerMode = ReadTipConfig.footerMode;
    final showFooter = footerMode != 1;
    final footerRowHeight = showFooter ? 20.0 : 0.0;
    final footerPaddingHeight = showFooter
        ? (config.footerPaddingTop + config.footerPaddingBottom).toDouble()
        : 0.0;
    final footerDividerHeight = (showFooter && config.showFooterLine)
        ? 0.5
        : 0.0;
    final footerTotalHeight =
        footerRowHeight + footerPaddingHeight + footerDividerHeight;

    // headerHeight 已包含状态栏+提示行，不需要再减状态栏
    final screenHeight = MediaQuery.sizeOf(pageViewState.context).height;
    return screenHeight -
        pageViewState.headerHeight -
        footerTotalHeight -
        navBarHeight;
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
  void upSelectedStart(double x, double y, double top) {
    onSelectedStartChanged?.call(x, y, top);
  }

  @override
  void upSelectedEnd(double x, double y) {
    onSelectedEndChanged?.call(x, y);
  }

  @override
  void onImageLongPress(double x, double y, String src) {
    onImageLongPressCallback?.call(x, y, src);
  }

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

    unawaited(
      showMenu<String>(
        context: context,
        position: RelativeRect.fromSize(
          Rect.fromLTWH(
            offset.dx + size.width / 2,
            offset.dy + size.height / 2,
            0,
            0,
          ),
          MediaQuery.sizeOf(context),
        ),
        items: [
          PopupMenuItem(
            value: 'copy',
            child: Text('copy_label'.getString(context)),
          ),
          PopupMenuItem(
            value: 'share',
            child: Text('share'.getString(context)),
          ),
          PopupMenuItem(
            value: 'search',
            child: Text('action_search'.getString(context)),
          ),
        ],
      ).then((value) async {
        if (value == 'copy') {
          // 复制选中的文本到剪贴板（对应原项目 menu_copy -> context.sendToClip）
          final selectedText = getSelectedText();
          if (selectedText.isNotEmpty) {
            await Clipboard.setData(ClipboardData(text: selectedText));
            // 使用预先捕获的 scaffoldMessenger，避免跨 async gap 使用 BuildContext
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text(AppI18n.t('copied_to_clipboard')),
                duration: const Duration(seconds: 1),
              ),
            );
          }
        } else if (value == 'share') {
          // 分享选中文本（对应原项目 menu_share_str -> context.share）
          // 原项目使用 Intent.ACTION_SEND + Intent.createChooser，
          // Flutter 对应实现为 SharePlus.instance.share(ShareParams(text: ...))
          final selectedText = getSelectedText();
          if (selectedText.isNotEmpty) {
            unawaited(
              SharePlus.instance.share(ShareParams(text: selectedText)),
            );
          }
        } else if (value == 'search') {
          // 搜索选中文本（对应原项目 menu_browser）
          // 原项目逻辑：
          //   - 若 selectedText.isAbsUrl() 使用 Intent.ACTION_VIEW 打开 URL
          //   - 否则使用 Intent.ACTION_WEB_SEARCH 调用系统搜索引擎
          // Flutter 无法直接调用 ACTION_WEB_SEARCH，使用 url_launcher 打开外部浏览器搜索
          final selectedText = getSelectedText().trim();
          if (selectedText.isEmpty) return;
          try {
            final Uri url;
            if (_isAbsUrl(selectedText)) {
              // 对应原项目: Intent(Intent.ACTION_VIEW).apply { data = Uri.parse(callBack.selectedText) }
              url = Uri.parse(selectedText);
            } else {
              // 对应原项目: Intent(Intent.ACTION_WEB_SEARCH).apply { putExtra(SearchManager.QUERY, ...) }
              // Flutter 无 ACTION_WEB_SEARCH，使用搜索引擎 URL 替代
              url = Uri.parse(
                'https://www.google.com/search?q=${Uri.encodeComponent(selectedText)}',
              );
            }
            if (await canLaunchUrl(url)) {
              await launchUrl(url, mode: LaunchMode.externalApplication);
            } else {
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Text(AppI18n.t('cannot_open_search')),
                  duration: const Duration(seconds: 1),
                ),
              );
            }
          } catch (e) {
            // 对应原项目: it.printOnDebug(); context.toastOnUi(it.localizedMessage ?: "ERROR")
            scaffoldMessenger.showSnackBar(
              SnackBar(
                content: Text(e.toString()),
                duration: const Duration(seconds: 1),
              ),
            );
          }
        }
      }),
    );
  }

  /// 检查是否为绝对 URL - 对应原项目 isAbsUrl（TextActionMenu.kt Line 219 同款分支）
  ///
  /// 原项目就是 http/https 前缀判断（大小写不敏感），不是校验完整 URL 形状的正则。
  bool _isAbsUrl(String text) => text.isAbsUrl();

  @override
  void onButtonClick() {
    // 显示按钮点击提示（对应原项目 Line 237-240）
    final context = pageViewState.context;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('button_clicked'.getString(context)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  void onReviewClick({int count = 0, int paragraphNum = 0}) {
    // 段评点击（对应原项目 ReadBookActivity.onReviewClick）
    final context = pageViewState.context;
    if (paragraphNum != -1 && paragraphNum <= 0) return;
    if (count <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppI18n.t('review_empty')),
          duration: const Duration(seconds: 1),
        ),
      );
      return;
    }
    final readState = pageViewState.ref.read(readBookProvider);
    final source = readState.bookSource;
    if (source == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('review_rule_missing'))));
      return;
    }
    final rule = source.ruleReview;
    if (rule == null || !rule.enabled) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(AppI18n.t('review_rule_missing'))));
      return;
    }
    if ((rule.reviewDetailUrl ?? '').trim().isEmpty) {
      AppToast.showMessage(AppI18n.t('review_detail_url_missing'));
      return;
    }
    if ((rule.detailListRule ?? '').trim().isEmpty ||
        (rule.detailContentRule ?? '').trim().isEmpty) {
      AppToast.showMessage(AppI18n.t('review_detail_rule_missing'));
      return;
    }
    final book = readState.book;
    final chapter = readState.curTextChapter?.chapter;
    if (book == null || chapter == null) return;
    unawaited(
      showDialog(
        context: context,
        builder: (dialogContext) => ReviewDetailDialog(
          book: book,
          source: source,
          chapter: chapter,
          paragraphNum: paragraphNum,
          totalCount: count,
        ),
      ),
    );
  }

  /// 图片自带链接点击（对应上游 clickImgWay == '2' 的 clickImg）
  @override
  void onImageLinkClick(String url) {
    unawaited(
      AppNavigator.instance?.showOpenUrlConfirm(
            uri: url,
            mimeType: '',
            sourceOrigin: '',
            sourceName: '',
            sourceType: 1,
          ) ??
          Future<void>.value(),
    );
  }

  @override
  void onImageClick(String imageUrl) {
    // 显示图片预览对话框（对应原项目 PhotoDialog）
    unawaited(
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
                // 限制解码尺寸为屏幕宽度×DPR×3，保留 InteractiveViewer 缩放质量
                // 同时避免超高清图全分辨率解码浪费内存（对应原项目 Glide 降采样）
                cacheWidth:
                    (MediaQuery.sizeOf(context).width *
                            MediaQuery.devicePixelRatioOf(context) *
                            3)
                        .round(),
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
  int get pageIndex => ref.read(readBookProvider).durPageIndex;

  @override
  void setPageIndex(int index) {
    // 预览模式：绝不改动正在读的书的页码/记录器
    if (pageViewState.widget.previewMode) return;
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
    // 与 ReadView 的 DataSource 保持一致：以阅读状态里的当前章节为准。
    //
    // 不能依赖 `pageViewState.textPage.textChapter`：页面在切章、重新排版、
    // 显示加载页的瞬间可能仍指向旧章节（或空章节），此时滚动翻页会把
    // 下一章当成"当前章的下一页"，页码和偏移都会错位。
    return ref.read(readBookProvider).curTextChapter;
  }

  @override
  TextChapter? get prevChapter {
    // 对应原项目 ReadView.prevChapter Line 732-735
    // 原项目: return if (callBack.isInitFinish) ReadBook.textChapter(-1) else null
    return ref.read(readBookProvider).prevTextChapter;
  }

  @override
  TextChapter? get nextChapter {
    // 对应原项目 ReadView.nextChapter Line 727-730
    // 原项目: return if (callBack.isInitFinish) ReadBook.textChapter(1) else null
    return ref.read(readBookProvider).nextTextChapter;
  }

  @override
  String? get msg => ref.read(readBookProvider).msg;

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
    // 异步切换到下一章
    // 原项目：moveToNextChapter 会将 nextTextChapter 提升为 curTextChapter
    // 如果 nextTextChapter 为 null，则异步加载
    // 加载完成后通过回调 upContent 刷新视图
    unawaited(
      ref.read(readBookProvider.notifier).moveToNextChapter(false).then((_) {
        // 章节加载完成后刷新内容（对应原项目 loadContentAwait 中的 upContent 回调）
        if (upContent) {
          this.upContent(resetPageOffset: false);
        }
      }),
    );
  }

  @override
  void moveToPrevChapter({
    required bool upContent,
    required bool upContentInPlace,
  }) {
    // 对应原项目 ReadBook.moveToPrevChapter Line 393-420
    // 异步切换到上一章
    unawaited(
      ref.read(readBookProvider.notifier).moveToPrevChapter(false).then((_) {
        if (upContent) {
          this.upContent(resetPageOffset: false);
        }
      }),
    );
  }

  @override
  void upContent({required bool resetPageOffset}) {
    // 对应原项目 ReadView.upContent Line 565-587
    // 更新页面内容：从 readBookProvider 获取最新的 curTextChapter 和 pageIndex
    final readState = ref.read(readBookProvider);
    final curChapter = readState.curTextChapter;
    if (curChapter != null) {
      final pageIndex = readState.durPageIndex;
      final page =
          curChapter.getPage(pageIndex) ?? TextPage(title: curChapter.title)
            ..textChapter = curChapter
            ..format();
      pageViewState.setContent(page, resetPageOffset: resetPageOffset);
    } else {
      // 章节未加载完成，显示加载中
      final page = pageViewState.pageFactory.curPage;
      pageViewState.setContent(page, resetPageOffset: resetPageOffset);
    }
  }
}
