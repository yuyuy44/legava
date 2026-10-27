import 'package:flutter/material.dart';

import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/read_tip_config.dart';
import 'package:legava/view_models/read/page/entities/page_direction.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'page_delegate.dart';

/// 水平翻页代理基类 - 对应原 Android 项目的 HorizontalPageDelegate.kt
///
/// 这是所有水平翻页效果的基类，包含通用功能
abstract class HorizontalPageDelegate extends PageDelegate {
  HorizontalPageDelegate(super.readView);

  /// 背景色 Paint 缓存（避免每帧创建新 Paint 对象）
  /// color 依赖 ReadBookConfig.backgroundColor，每次绘制只更新 color
  /// 对应原项目 PaintPool 的复用思想（Flutter 优化方案：实例字段缓存）
  final Paint _bgPaint = Paint();

  // ---- 全页渲染 Paint 缓存（对应原项目 PageView 中 tip/divider/battery 的画笔复用）----
  // 分隔线 Paint（stroke 模式，color 每次更新）
  final Paint _tipDividerPaint = Paint()
    ..strokeWidth = 0.5
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke;
  // 电池外框 Paint（stroke 模式，color 每次更新）
  final Paint _batteryFramePaint = Paint()
    ..strokeWidth = 1.0
    ..isAntiAlias = true
    ..style = PaintingStyle.stroke;
  // 电池电极 Paint（fill 模式，color 每次更新）
  final Paint _batteryElectrodePaint = Paint()
    ..isAntiAlias = true
    ..style = PaintingStyle.fill;
  // 全页渲染 tip 文字 TextStyle 缓存（fontSize/color，color 每次更新）
  /// 页眉/页脚提示文字样式
  ///
  /// 必须与 PageView._buildTipWidget 用同一份样式（DefaultTextStyle 合并后的
  /// 基准样式，见 PageViewState.tipDefaultStyle）。此前这里是裸的
  /// TextStyle(fontSize: 12)，与真实 Text 的行高/字距/字体族都不一致，
  /// 动画起停切换图层时文字会跳一下（真机反馈的页眉页脚抖动）。
  TextStyle get _tipTextStyle {
    final base = readView.curPage?.tipDefaultStyle ?? const TextStyle();
    var style = base.merge(const TextStyle(fontSize: 12));
    // Text 会自动应用系统「粗体文本」开关，手绘侧必须一样
    if (readView.curPage?.tipBoldText == true) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return style;
  }

  /// 电池提示文字样式：跟随 DefaultTextStyle 字号 + number 字体族
  /// （对应 BatteryView 里 TextStyle(color, fontFamily: 'number') 的继承结果）
  TextStyle get _tipBatteryTextStyle {
    final base = readView.curPage?.tipDefaultStyle ?? const TextStyle();
    var style = base.copyWith(fontFamily: 'number');
    if (readView.curPage?.tipBoldText == true) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    return style;
  }

  /// 与真实 `Text` 一致的 locale（字体回退依赖它，中文/日文汉字字形不同）
  Locale? get _tipLocale => readView.curPage?.tipLocale;

  /// 与真实 `Text` 一致的 textHeightBehavior（影响首末行行高分配）
  TextHeightBehavior? get _tipTextHeightBehavior =>
      readView.curPage?.tipTextHeightBehavior;

  /// 获取当前页 TextPage
  TextPage? get curTextPage => readView.pageFactory.curPage;

  /// 获取下一页 TextPage
  TextPage? get nextTextPage => readView.pageFactory.nextPage;

  /// 获取上一页 TextPage
  TextPage? get prevTextPage => readView.pageFactory.prevPage;

  /// 绘制页面背景色（对应原项目 PageView.upBg 的 bgMeanColor 底层）
  ///
  /// 动画层直接绘制 TextPage 时，TextPage.drawPage() 只绘制文字不绘制背景色。
  /// 必须先绘制背景色覆盖下方的 curPageWidget，否则动画效果不可见。
  /// 使用 bgMeanColor 与主页面背景、仿真翻页背面保持一致。
  void drawPageBackground(Canvas canvas) {
    // 复用 _bgPaint，仅更新 color（避免每帧创建新 Paint）
    final bgMeanColor = ReadBookConfig.bgMeanColor;
    _bgPaint.color = Color(bgMeanColor != 0 ? bgMeanColor : 0xFFFFFFFF);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, viewWidth.toDouble(), viewHeight.toDouble()),
      _bgPaint,
    );
  }

  // ==================== 全页渲染（header + content + footer）====================
  // 对应原项目 PageView.screenshot() 截取完整 PageView（含 header/footer），
  // PageDelegate 翻页动画使用该截图（Bitmap）进行绘制。
  // Flutter 中无 prevPage/nextPage widget，需在 delegate 中手动绘制全页。

  /// 绘制完整页面（header + content + footer）
  ///
  /// 替代直接调用 [TextPage.draw]，在翻页动画中渲染包含页眉页脚的完整页面。
  /// 背景色由 [drawPageBackground] 或仿真翻页背面的 drawColor 处理，此方法不绘制背景。
  void drawFullPage(Canvas canvas, TextPage? textPage) {
    if (textPage == null) return;

    final config = ReadBookConfig.instance.config;
    final hideStatusBar = ReadBookConfig.instance.hideStatusBar;

    // 计算 showHeader/showFooter（与 PageView.build 一致）
    final headerMode = ReadTipConfig.headerMode;
    final showHeader = headerMode == 1 || (!(headerMode == 2) && hideStatusBar);
    final footerMode = ReadTipConfig.footerMode;
    final showFooter = footerMode != 1;

    final tipColor = _getTipColor();
    final tipDividerColor = _getTipDividerColor();
    const rowHeight = 20.0;

    // ---- 绘制 Header ----
    if (showHeader) {
      final statusBarH = readView.pageStatusBarHeight;
      final tipRowY = statusBarH + config.headerPaddingTop;
      final dividerY = tipRowY + rowHeight + config.headerPaddingBottom;

      _drawTipRow(
        canvas,
        y: tipRowY,
        rowHeight: rowHeight,
        paddingLeft: config.headerPaddingLeft.toDouble(),
        paddingRight: config.headerPaddingRight.toDouble(),
        leftType: ReadTipConfig.tipHeaderLeft,
        middleType: ReadTipConfig.tipHeaderMiddle,
        rightType: ReadTipConfig.tipHeaderRight,
        tipColor: tipColor,
        textPage: textPage,
      );

      if (config.showHeaderLine) {
        _drawDivider(canvas, dividerY, tipDividerColor);
      }
    }

    // ---- 绘制内容 ----
    canvas.save();
    canvas.translate(0, readView.pageContentOffsetY);
    textPage.drawPage(this, canvas);
    canvas.restore();

    // ---- 绘制 Footer ----
    if (showFooter) {
      final navBarH = readView.pageNavBarHeight;
      final footerH = readView.pageFooterHeight;
      final dividerY = viewHeight - navBarH - footerH;
      // divider 高度仅在 showFooterLine 时为 0.5（与 PageView.build 一致）
      // 此前始终加 0.5 导致 showFooter && !showFooterLine 时 footer tipRow Y 偏差 0.5px
      final footerDividerH = config.showFooterLine ? 0.5 : 0.0;
      final tipRowY = dividerY + footerDividerH + config.footerPaddingTop;

      if (config.showFooterLine) {
        _drawDivider(canvas, dividerY, tipDividerColor);
      }

      _drawTipRow(
        canvas,
        y: tipRowY,
        rowHeight: rowHeight,
        paddingLeft: config.footerPaddingLeft.toDouble(),
        paddingRight: config.footerPaddingRight.toDouble(),
        leftType: ReadTipConfig.tipFooterLeft,
        middleType: ReadTipConfig.tipFooterMiddle,
        rightType: ReadTipConfig.tipFooterRight,
        tipColor: tipColor,
        textPage: textPage,
      );
    }
  }

  /// 绘制提示行（左/中/右三栏布局，对应 PageView._buildTipRow）
  void _drawTipRow(
    Canvas canvas, {
    required double y,
    required double rowHeight,
    required double paddingLeft,
    required double paddingRight,
    required int leftType,
    required int middleType,
    required int rightType,
    required Color tipColor,
    required TextPage textPage,
  }) {
    final viewW = viewWidth.toDouble();

    // 左侧（左对齐，垂直居中）
    if (leftType != ReadTipConfig.none) {
      _drawTipWidget(
        canvas,
        tipType: leftType,
        x: paddingLeft,
        y: y,
        rowHeight: rowHeight,
        maxRight: viewW / 2,
        tipColor: tipColor,
        textPage: textPage,
      );
    }

    // 右侧（右对齐，垂直居中，marginLeft=3 已由 Expanded 吸收）
    if (rightType != ReadTipConfig.none) {
      _drawTipWidget(
        canvas,
        tipType: rightType,
        x: 0, // 由 _drawTipWidget 内部计算右对齐位置
        y: y,
        rowHeight: rowHeight,
        maxRight: viewW - paddingRight,
        tipColor: tipColor,
        textPage: textPage,
        alignRight: true,
      );
    }

    // 中间（水平居中）
    if (middleType != ReadTipConfig.none) {
      _drawTipWidget(
        canvas,
        tipType: middleType,
        x: 0, // 由 _drawTipWidget 内部计算居中位置
        y: y,
        rowHeight: rowHeight,
        maxRight: viewW,
        tipColor: tipColor,
        textPage: textPage,
        alignCenter: true,
      );
    }
  }

  /// 绘制单个提示组件（对应 PageView._buildTipWidget）
  ///
  /// 三种对齐方式：
  /// - [alignRight]=false, [alignCenter]=false: 左对齐于 x
  /// - [alignRight]=true: 右对齐于 maxRight
  /// - [alignCenter]=true: 水平居中于 maxRight
  void _drawTipWidget(
    Canvas canvas, {
    required int tipType,
    required double x,
    required double y,
    required double rowHeight,
    required double maxRight,
    required Color tipColor,
    required TextPage textPage,
    bool alignRight = false,
    bool alignCenter = false,
  }) {
    // 电池类型需特殊处理（图标+文字）
    if (tipType == ReadTipConfig.battery ||
        tipType == ReadTipConfig.timeBattery) {
      final battery = readView.pageBattery;
      final beforeText = tipType == ReadTipConfig.timeBattery
          ? _formatTime(DateTime.now())
          : null;
      // 先测量宽高以确定对齐位置与垂直居中
      final (w, h) = _measureBatteryWidget(beforeText, battery);
      double widgetX;
      if (alignCenter) {
        widgetX = (maxRight - w) / 2;
      } else if (alignRight) {
        widgetX = maxRight - w;
      } else {
        widgetX = x;
      }
      // 用测量出的真实高度居中：此前写死 16，系统字体放大时与真实
      // BatteryView 差几像素，翻页时看起来就是页眉页脚「跳一下」
      final ty = y + (rowHeight - h) / 2;
      _drawBatteryWidget(
        canvas,
        x: widgetX,
        y: ty,
        beforeText: beforeText,
        battery: battery,
        color: tipColor,
      );
      return;
    }

    // 普通文字类型
    final text = _createTipText(tipType, textPage);
    if (text.isEmpty) return;

    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: _tipTextStyle.copyWith(color: tipColor),
      ),
      textDirection: TextDirection.ltr,
      // 与真实 Widget 使用同一 TextScaler（系统字体大小），否则翻页时文字会抖
      textScaler: readView.textScaler,
      // 与真实 Text 一致：locale 决定字体回退（中文/日文字形不同），
      // textHeightBehavior 决定首末行行高分配
      locale: _tipLocale,
      textHeightBehavior: _tipTextHeightBehavior,
      maxLines: 1,
      // 与 PageView._buildTipWidget 的 overflow: ellipsis 一致
      ellipsis: '…',
    )..layout();

    double tx;
    if (alignCenter) {
      tx = (maxRight - tp.width) / 2;
    } else if (alignRight) {
      tx = maxRight - tp.width;
    } else {
      tx = x;
    }
    final ty = y + (rowHeight - tp.height) / 2;
    tp.paint(canvas, Offset(tx, ty));
  }

  /// 创建提示文字（对应 PageView._buildTipWidget 中各类型的文字内容）
  String _createTipText(int tipType, TextPage textPage) {
    switch (tipType) {
      case ReadTipConfig.none:
        return '';
      case ReadTipConfig.chapterTitle:
        return textPage.title;
      case ReadTipConfig.time:
        return _formatTime(DateTime.now());
      case ReadTipConfig.page:
        return _getPageText(textPage);
      case ReadTipConfig.totalProgress:
        return textPage.readProgress;
      case ReadTipConfig.pageAndTotal:
        return '${_getPageText(textPage)}  ${textPage.readProgress}';
      case ReadTipConfig.bookName:
        return readView.book?.name ?? '';
      case ReadTipConfig.batteryPercentage:
        return '${readView.pageBattery}%';
      case ReadTipConfig.timeBatteryPercentage:
        return '${_formatTime(DateTime.now())} ${readView.pageBattery}%';
      case ReadTipConfig.totalProgress1:
        return '${textPage.chapterIndex + 1}/${textPage.chapterSize}';
      default:
        return '';
    }
  }

  /// 测量电池组件宽度（对应 BatteryView 的 CustomPaint + Text 布局）
  (double width, double textHeight) _measureBatteryWidget(
    String? beforeText,
    int battery,
  ) {
    final batteryStr = battery.toString();
    final displayText = beforeText != null
        ? '$beforeText  $batteryStr'
        : batteryStr;

    final tp = TextPainter(
      text: TextSpan(
        text: displayText,
        style: _tipBatteryTextStyle,
      ),
      textDirection: TextDirection.ltr,
      // 与真实 Widget 使用同一 TextScaler（系统字体大小），否则翻页时文字会抖
      textScaler: readView.textScaler,
      // 与真实 Text 一致：locale 决定字体回退（中文/日文字形不同），
      // textHeightBehavior 决定首末行行高分配
      locale: _tipLocale,
      textHeightBehavior: _tipTextHeightBehavior,
    )..layout();

    // BatteryView 的 padding(4,3,6,3) + 电池框右侧 +2（电极）
    return (tp.width + 4 + 6 + 2, tp.height + 3 + 3);
  }

  /// 绘制电池组件（对应 BatteryView + _BatteryPainter）
  ///
  /// 结构：[beforeText  ] [batteryNum] [电极]
  /// 其中 [batteryNum] 外有外框矩形，右侧有电极小矩形
  void _drawBatteryWidget(
    Canvas canvas, {
    required double x,
    required double y,
    required String? beforeText,
    required int battery,
    required Color color,
  }) {
    final batteryStr = battery.toString();
    final displayText = beforeText != null
        ? '$beforeText  $batteryStr'
        : batteryStr;

    // 布局完整文本（'number' 字体）
    final displayTp = TextPainter(
      text: TextSpan(
        text: displayText,
        style: _tipBatteryTextStyle.copyWith(color: color),
      ),
      textDirection: TextDirection.ltr,
      // 与真实 Widget 使用同一 TextScaler（系统字体大小），否则翻页时文字会抖
      textScaler: readView.textScaler,
      // 与真实 Text 一致：locale 决定字体回退（中文/日文字形不同），
      // textHeightBehavior 决定首末行行高分配
      locale: _tipLocale,
      textHeightBehavior: _tipTextHeightBehavior,
    )..layout();

    // 布局前缀文本（用于计算电池框起始位置）
    final beforeStr = beforeText ?? '';
    final beforeTp = TextPainter(
      text: TextSpan(
        text: beforeStr,
        style: _tipBatteryTextStyle,
      ),
      textDirection: TextDirection.ltr,
      // 与真实 Widget 使用同一 TextScaler（系统字体大小），否则翻页时文字会抖
      textScaler: readView.textScaler,
      // 与真实 Text 一致：locale 决定字体回退（中文/日文字形不同），
      // textHeightBehavior 决定首末行行高分配
      locale: _tipLocale,
      textHeightBehavior: _tipTextHeightBehavior,
    )..layout();

    // 布局数字文本（用于计算电池框宽度）
    final numberTp = TextPainter(
      text: TextSpan(
        text: batteryStr,
        style: _tipBatteryTextStyle,
      ),
      textDirection: TextDirection.ltr,
      // 与真实 Widget 使用同一 TextScaler（系统字体大小），否则翻页时文字会抖
      textScaler: readView.textScaler,
      // 与真实 Text 一致：locale 决定字体回退（中文/日文字形不同），
      // textHeightBehavior 决定首末行行高分配
      locale: _tipLocale,
      textHeightBehavior: _tipTextHeightBehavior,
    )..layout();

    // 绘制文字（含 padding 4,3,6,3）
    final textX = x + 4;
    final textY = y + 3;
    displayTp.paint(canvas, Offset(textX, textY));

    // 计算电池外框位置（对应 _BatteryPainter.paint）
    final batteryStart = textX + beforeTp.width + 2;
    final batteryEnd = batteryStart + numberTp.width + 4;
    final frameTop = textY + 2;
    final frameBottom = textY + displayTp.height - 2;

    // 绘制电池外框（stroke）
    _batteryFramePaint.color = color;
    canvas.drawRect(
      Rect.fromLTRB(batteryStart, frameTop, batteryEnd, frameBottom),
      _batteryFramePaint,
    );

    // 绘制电极（fill）
    final dj = (frameBottom - frameTop) / 3;
    _batteryElectrodePaint.color = color;
    canvas.drawRect(
      Rect.fromLTRB(
        batteryEnd,
        frameTop + dj,
        batteryEnd + 2,
        frameBottom - dj,
      ),
      _batteryElectrodePaint,
    );
  }

  /// 绘制分隔线（对应 PageView 中 Divider(height:0.5, thickness:0.5)）
  void _drawDivider(Canvas canvas, double y, Color color) {
    _tipDividerPaint.color = color;
    canvas.drawLine(
      Offset(0, y),
      Offset(viewWidth.toDouble(), y),
      _tipDividerPaint,
    );
  }

  /// 获取提示文字颜色（对应 PageView._getTipColor）
  ///
  /// tipColor == 0 时使用 textColor，否则使用 tipColor
  Color _getTipColor() {
    final tipColorInt = ReadTipConfig.tipColor;
    if (tipColorInt == 0) {
      return Color(ReadBookConfig.instance.textColor);
    }
    return Color(tipColorInt);
  }

  /// 获取分隔线颜色（对应 PageView._getTipDividerColor）
  ///
  /// tipDividerColor == -1: 默认分隔线颜色
  /// tipDividerColor == 0: 跟随文字颜色
  /// 其他: 直接作为颜色值
  Color _getTipDividerColor() {
    final dividerColorInt = ReadTipConfig.tipDividerColor;
    if (dividerColorInt == -1) {
      return const Color(0x1F000000);
    } else if (dividerColorInt == 0) {
      return Color(ReadBookConfig.instance.textColor);
    }
    return Color(dividerColorInt);
  }

  /// 获取页码文本（对应 PageView._getPageText）
  ///
  /// 检查 textChapter.isCompleted（章节排版完成）决定显示 n/n 或 n/~n
  String _getPageText(TextPage textPage) {
    if (textPage.textChapter.isCompleted) {
      return '${textPage.index + 1}/${textPage.pageSize}';
    } else {
      final pageSizeInt = textPage.pageSize;
      final pageSize = pageSizeInt <= 0 ? '-' : '~$pageSizeInt';
      return '${textPage.index + 1}/$pageSize';
    }
  }

  /// 格式化时间（对应 PageView._formatTime）
  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  @override
  void abortAnim() {
    isStarted = false;
    isMoved = false;
    isRunning = false;
    if (scroller != null && scroller!.isAnimating) {
      readView.isAbortAnim = true;
      scroller!.stop();
      if (!isCancel) {
        readView.fillPage(mDirection);
        readView.invalidate();
      }
    } else {
      readView.isAbortAnim = false;
    }
  }

  @override
  void onDraw(Canvas canvas) {
    // 子类必须实现具体的绘制逻辑
  }

  @override
  void onAnimStop() {
    if (!isCancel) {
      readView.fillPage(mDirection);
    }
  }

  @override
  void nextPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasNext()) return;
    // 先设置起始点，再设置方向，确保 setDirection 中使用正确的 startX
    final y = startY > viewHeight / 2 ? viewHeight.toDouble() * 0.9 : 1.0;
    readView.setStartPoint(viewWidth.toDouble() * 0.9, y, invalidate: false);
    setDirection(PageDirection.next);
    onAnimStart(animationSpeed);
  }

  @override
  void prevPageByAnim(int animationSpeed) {
    abortAnim();
    if (!hasPrev()) return;
    // 先设置起始点，再设置方向，确保 setDirection 中使用正确的 startX
    readView.setStartPoint(0.0, viewHeight.toDouble(), invalidate: false);
    setDirection(PageDirection.prev);
    onAnimStart(animationSpeed);
  }

  @override
  void onTouch(dynamic event) {
    // 对应原项目 HorizontalPageDelegate.onTouch Line 46-60
    // event 可以是 Map<String, dynamic> 或 Offset

    if (event is Map<String, dynamic>) {
      final action = event['action'] as String?;

      switch (action) {
        case 'down':
          // ACTION_DOWN - 中止动画（对应原项目 Line 48-50）
          abortAnim();
          break;

        case 'move':
          // ACTION_MOVE - 处理滚动（对应原项目 Line 52-54）
          final x = event['x'] as double? ?? 0.0;
          final y = event['y'] as double? ?? 0.0;
          _onScroll(x, y);
          break;

        case 'up':
        case 'cancel':
          // 对应原项目 Line 56-58: onAnimStart(defaultAnimationSpeed)
          // 原项目 UP 时直接启动动画，不检查 isMoved
          // 因为即使没有移动，也需要执行回弹/停止动画
          //
          // 边界修复（首页继续前翻 / 末页继续后翻 / 被拦后反向拖过起点）：
          // 下面三种情况都不该启动动画，否则会以「已翻过去」的位置收尾，
          // 而那一页根本不存在 → 停在空白页：
          //   1. mDirection 仍是 none（_onScroll 在 !hasPrev/!hasNext 时提前返回）；
          //   2. 手指在反方向（offsetX 与方向相反，说明用户拖回并越过了起点）；
          //   3. 相邻页不存在（数据未就绪/章节交界）。
          if (!_canStartPageAnim()) {
            isMoved = false;
            isRunning = false;
            isStarted = false;
            noNext = false;
            setDirection(PageDirection.none);
            // 让静态层重画当前页，避免残留上一次的半透明帧
            readView.invalidate();
            return;
          }
          onAnimStart(300);
          break;
      }
    }
  }

  /// 处理滚动事件（对应原项目 HorizontalPageDelegate.onScroll Line 62-110）
  void _onScroll(double x, double y) {
    // 判断是否移动了（对应原项目 Line 80-84）
    if (!isMoved) {
      final deltaX = (x - startX).toInt();
      final deltaY = (y - startY).toInt();
      final distance = deltaX * deltaX + deltaY * deltaY;
      // 翻页是**横向**手势：只有横向分量占主导才算翻页。
      //
      // 原项目用 distance（含 deltaY²）判定 isMoved，方向又只看 x 符号 ——
      // 纯纵向移动（下拉书签、纵向滚动）会被误判成 next/prev 翻页，用户看到的
      // 就是「下拉却翻了页」。这里加横向主导判定：纵向主导的移动不触发翻页，
      // 交给 read_view 的下拉书签 / 滚动逻辑处理。
      isMoved = distance > readView.slopSquare2 && deltaX.abs() > deltaY.abs();

      if (isMoved) {
        // 判断翻页方向（对应原项目 Line 86-100）
        if (x - startX > 0) {
          // 向右滑动 → 上一页
          if (!hasPrev()) {
            noNext = true;
            // 边界：本次手势内先「顶到墙」。复位 isMoved，
            // 这样同一次按住里反向滑回来还能正常翻页
            //（否则整段手势都被吞掉，甚至停在空白帧）。
            isMoved = false;
            return;
          }
          setDirection(PageDirection.prev);
        } else {
          // 向左滑动 → 下一页
          if (!hasNext()) {
            noNext = true;
            isMoved = false;
            return;
          }
          setDirection(PageDirection.next);
        }

        // 已找到有效方向：解除「无下一页」锁，否则后面的 setTouchPoint
        // 会被 `if (isMoved && !noNext)` 拦掉，手指移动不再跟随
        noNext = false;

        // 更新起始点（对应原项目 Line 101）
        readView.setStartPoint(x, y, invalidate: false);

        // 对应原项目 Line 102-105: isCancel 和 isRunning 立即设置
        isCancel = (mDirection == PageDirection.next)
            ? (x > lastX)
            : (x < lastX);
        isRunning = true;
        readView.setTouchPoint(x, y);
        return;
      }
    }

    if (isMoved && !noNext) {
      // 判断是否取消（对应原项目 Line 105）
      isCancel = (mDirection == PageDirection.next) ? (x > lastX) : (x < lastX);
      isRunning = true;

      // 设置触摸点（对应原项目 Line 108）
      //
      // 位移不允许越过起点：手指反向拖回超过起点时，页面停在起始位置
      // 不再继续反方向移动。否则 offsetX 会与方向相反，绘制层只能画背景
      // （否则两页会叠在一起），用户看到的就是「空白」。
      readView.setTouchPoint(_clampToDirectionSide(x), y);
    }
  }

  /// 松手时是否具备启动翻页动画的条件
  ///
  /// 三个必要条件缺一不可，缺了就复位（见 `up` 分支）：
  /// - 已经判定出方向（none 表示本次手势根本没翻成）；
  /// - 位移仍在方向允许的一侧（反向越过起点时 offsetX 会与方向相反）；
  /// - 该方向的相邻页存在。
  bool _canStartPageAnim() {
    if (mDirection == PageDirection.none) return false;
    final offsetX = touchX - startX;
    switch (mDirection) {
      case PageDirection.next:
        if (offsetX > 0) return false;
        return nextTextPage != null;
      case PageDirection.prev:
        if (offsetX < 0) return false;
        return prevTextPage != null;
      default:
        return false;
    }
  }

  /// 把 [x] 钳制在「当前方向允许的一侧」，避免反向后越过起点
  double _clampToDirectionSide(double x) {
    switch (mDirection) {
      case PageDirection.next:
        // next = 向左拖，touchX 不能大于起点
        return x > startX ? startX : x;
      case PageDirection.prev:
        // prev = 向右拖，touchX 不能小于起点
        return x < startX ? startX : x;
      default:
        return x;
    }
  }
}
