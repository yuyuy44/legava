import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart'; // WidgetsBinding
import 'package:legava/constants/app_log.dart';
import 'package:legava/constants/app_pattern.dart'; // AppPattern
// AppLog
import 'package:legava/constants/event_bus.dart'; // EventBus, postEvent
import 'package:legava/data/app_database.dart'; // appDb
import 'package:legava/data/entities/book.dart';
import 'package:legava/data/entities/book_chapter.dart';
import 'package:legava/data/entities/book_highlight.dart'; // BookHighlight
import 'package:legava/helpers/book/book_content.dart'; // BookContent
import 'package:legava/helpers/config/app_config.dart'; // AppConfig
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart'; // rangesForLine
import 'package:legava/helpers/highlight/highlight_rule_loader.dart'; // HighlightRuleLoader
import 'package:legava/helpers/highlight/highlight_rule_matcher.dart'; // HighlightRuleMatcher
import 'package:legava/helpers/highlight/highlight_style.dart'; // HighlightUnderlineKind
import 'package:legava/models/image_provider.dart'; // ImageProviderManager
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/helpers/read/hanging_punctuation.dart'; // HangingPunctuation
import 'package:legava/helpers/read/review_icon_loader.dart'; // 段评 SVG 图标
import 'package:legava/helpers/read/ink_bounds.dart'; // InkBoundsMeasurer
import 'package:legava/helpers/read/punctuation_compress_rule.dart'; // PunctuationCompressMode / Rule
import 'package:legava/helpers/read/punctuation_compressor.dart'; // PunctuationCompressor
import 'package:legava/view_models/read/page/provider/width_layout.dart'; // WidthLayout
import 'package:legava/utils/font_loader_service.dart'; // FontLoaderService
import 'package:legava/utils/system_utils.dart'; // SystemUtils

import 'package:legava/view_models/read/page/entities/column/base_column.dart'; // BaseColumn
import 'package:legava/view_models/read/page/entities/column/image_column.dart'; // ImageColumn
import 'package:legava/view_models/read/page/entities/column/review_column.dart'; // ReviewColumn
import 'package:legava/view_models/read/page/provider/chapter_title_parser.dart'; // ChapterTitleParser
import 'package:legava/view_models/read/page/entities/column/text_column.dart'; // TextColumn
import 'package:legava/view_models/read/page/entities/text_chapter.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';
import 'package:legava/view_models/read/page/entities/font_metrics.dart'; // 导入 FontMetrics
import 'package:legava/view_models/read/page/provider/text_measure.dart'; // TextMeasure
import 'package:legava/view_models/read/page/provider/zh_layout.dart';

/// 章节提供者 - 对应原 Android 项目的 ChapterProvider.kt
///
/// 负责解析内容生成章节和页面
class ChapterProvider {
  // 用于图片字的替换
  static const String srcReplaceChar = "▩";

  // 用于评论按钮的替换
  static const String reviewChar = "▨";

  static const String indentChar = "\u3000";

  // ==================== 段评计数（对应原项目 ChapterProvider reviewCountProvider）====================

  /// 段落评论数（reviewId -> count；标题段 reviewId 为 -1）
  static final Map<int, int> _reviewCounts = {};

  /// 段落评论数据键（reviewId -> paraData）
  static final Map<int, String> _reviewKeys = {};

  /// 计数对应的章节索引（-1 表示无数据）
  static int _reviewChapterIndex = -1;

  /// 设置当前章节的段评计数（对应原项目 setReviewProviders）
  static void setReviewCounts(
    int chapterIndex,
    Map<int, int> counts,
    Map<int, String> keys,
  ) {
    _reviewCounts
      ..clear()
      ..addAll(counts);
    _reviewKeys
      ..clear()
      ..addAll(keys);
    _reviewChapterIndex = chapterIndex;
  }

  /// 清除段评计数（对应原项目 clearReviewProviders）
  static void clearReviewCounts() {
    _reviewCounts.clear();
    _reviewKeys.clear();
    _reviewChapterIndex = -1;
  }

  /// 指定章节是否有段评计数（对应原项目 hasReviewCountProvider）
  static bool hasReviewCounts(int chapterIndex) =>
      _reviewChapterIndex == chapterIndex && _reviewCounts.isNotEmpty;

  /// 获取段落评论数（对应原项目 getReviewCount）
  ///
  /// [paragraphNum] 段落序号（正文从 1 开始）；[isTitle] 为标题段时取 -1 键。
  static int getReviewCount(int paragraphNum, {bool isTitle = false}) {
    if (_reviewChapterIndex < 0) return 0;
    if (isTitle) return _reviewCounts[-1] ?? 0;
    return _reviewCounts[paragraphNum] ?? 0;
  }

  /// 获取段落评论数据键（对应原项目 getReviewKeyById）
  static String? getReviewKeyById(int paragraphNum) {
    if (_reviewChapterIndex < 0) return null;
    final key = _reviewKeys[paragraphNum]?.trim();
    return (key == null || key.isEmpty) ? null : key;
  }

  /// 段落结束时如该段有评论，则在行尾追加评论列（对应原项目 appendReviewColumnIfNeeded）
  static void appendReviewColumnIfNeeded(
    TextLine line, {
    required int paragraphNum,
    required bool isTitle,
  }) {
    final count = getReviewCount(paragraphNum, isTitle: isTitle);
    if (count <= 0) return;
    if (line.columns.any((c) => c is ReviewColumn)) return;
    // 评论列宽度：上游 getReviewWidth = 字号×缩放/100 × 0.9 × SVG 宽高比，
    // 且不超过页宽一半；自定义 SVG 图标时需要按真实比例留位。
    final fontSize = isTitle
        ? (titlePaint?.text?.style?.fontSize ?? 16.0)
        : (contentPaint?.text?.style?.fontSize ?? 16.0);
    final width = ReviewIconLoader.width(fontSize, viewWidth);
    final start = line.columns.isNotEmpty ? line.columns.last.end : line.startX;
    line.addColumn(
      ReviewColumn(start: start, end: start + width, count: count),
    );
  }

  // 视图尺寸
  static int viewWidth = 0;
  static int viewHeight = 0;

  /// 文本缩放因子（对应原项目 sp 单位中的 fontScale）
  /// 原项目使用 spToPx() = sp * scaledDensity = sp * density * fontScale
  /// Flutter 中 fontSize 已包含 density（通过 devicePixelRatio），但不含 fontScale
  /// 此字段补偿 fontScale，使文本大小与原项目一致
  static double textScaleFactor = 1.0;

  /// 平台缩放因子
  /// 原项目 Android 中 1sp = 1/160 英寸（fontScale=1 时）
  /// Flutter 桌面端 1 逻辑像素 = 1/96 英寸，理论上需乘 96/160=0.6 匹配物理尺寸
  /// 但 0.6 实测偏小（桌面端 textScaleFactor 可能 >1，且窗口物理尺寸与手机不同）
  /// 0.8 为经验折中值：补偿桌面端逻辑像素偏大，同时不至于过小
  /// 移动端（Android/iOS）Flutter 与原生 density 处理一致，因子为 1.0
  /// 供阅读样式预览等 UI 复用，保证字号与排版同源
  static final double platformScaleFactor = SystemUtils.isMobile ? 1.0 : 0.8;

  /// 样式版本号（用于触发 ContentTextPainter 重绘）
  /// 每次 upStyle() 递增，shouldRepaint 检查此值判断是否需要重绘
  /// 解决字重切换不生效问题：upStyle 更新静态 painters 后，
  /// textPage 对象未变导致 shouldRepaint 返回 false
  static int styleVersion = 0;

  /// 朗读高亮版本号（用于触发 ContentTextPainter 重绘）
  ///
  /// 与 styleVersion 同理：朗读高亮通过 upPageAloudSpan **原地修改** TextPage
  /// 上的 isReadAloud 标记，TextPage 引用不变，shouldRepaint 会返回 false，
  /// 表现为旧段落的高亮不清除、新段落的高亮不出现。
  /// 每次施加高亮后递增本值即可强制重绘。
  static int aloudVersion = 0;

  // 边距
  static int paddingLeft = 0;
  static int paddingTop = 0;
  static int paddingRight = 0;
  static int paddingBottom = 0;

  // 可见区域
  static int visibleWidth = 0;
  static int visibleHeight = 0;
  static int visibleRight = 0;
  static int visibleBottom = 0;

  // 双页模式下列居中偏移量（当列宽超过 maxVisibleWidth 时，文本居中显示）
  static int columnOffset = 0;

  // 双页模式最大可见宽度（超过此值时限制列宽并居中显示）
  // 原项目面向手机横屏（约800dp），每列约370dp。
  // Flutter 面向桌面，屏幕更宽，需要限制列宽以保证可读性。
  static const double maxVisibleWidth = 600.0;

  // 间距
  static double lineSpacingExtra = 0.0;

  /// 标题行距系数（对应原项目 ChapterProvider.titleLineSpacingExtra）
  ///
  /// = (100 + ReadBookConfig.titleLineSpacingExtra.coerceIn(-20, 30)) / 100，
  /// 即 0.8 ~ 1.3，默认 1.0。只在标题行推进时使用，正文仍用 [lineSpacingExtra]。
  static double titleLineSpacingFactor = 1.0;
  static int paragraphSpacing = 0;
  static int titleTopSpacing = 0;
  static int titleBottomSpacing = 0;

  /// 章节编号行下边距（对应上游 ReadBookConfig.titleNumberSpacing.dpToPx()）
  ///
  /// 只在「章节编号与标题分行」开启、且当前行为编号行时追加。
  static int titleNumberSpacing = 0;

  // 缩进字符宽度
  static double indentCharWidth = 0.0;

  // 文本高度
  static double titlePaintTextHeight = 0.0;
  static double contentPaintTextHeight = 0.0;

  // FontMetrics
  static FontMetrics? titlePaintFontMetrics;
  static FontMetrics? contentPaintFontMetrics;

  // TextMeasure - 用于测量字符宽度
  static TextMeasure? textMeasure;

  // TextMeasure - 用于标题字符宽度测量
  static TextMeasure? titleTextMeasure;

  // ===== 章节编号（第三套样式，对应上游 ChapterProvider.titleNumberPaint）=====
  // 上游用 TextPaint(titlePaint) 复制标题画笔，再覆盖颜色与字号；
  // Flutter 这里同样复用标题的字体/字重，只把字号与颜色换成编号专用值。
  static double titleNumberPaintTextHeight = 0.0;
  static FontMetrics? titleNumberPaintFontMetrics;
  static TextMeasure? titleNumberTextMeasure;

  /// 标点墨迹边界测量器（离屏渲染 + 像素扫描）
  ///
  /// 字体变化后由 [_measureInkBounds] 重建并预热，排版时同步读缓存。
  static InkBoundsMeasurer? _inkBounds;

  /// 建立 [_inkBounds] 时用的样式，用于判断字体/字号变化后是否需要重测
  static TextStyle? _inkBoundsStyle;

  // Paint
  static TextPainter? titlePaint;
  static TextPainter? contentPaint;
  static TextPainter? reviewPaint;

  /// 章节编号画笔（对应上游 ChapterProvider.titleNumberPaint）
  static TextPainter? titleNumberPaint;

  // ==================== 自定义字体 ====================

  /// 正文字体家族名（对应原项目 getTypeface(ReadBookConfig.textFont) 的结果）
  ///
  /// 由 [upStyle] 异步加载后写入；为空表示使用系统默认字体。
  static String? textFontFamily;

  /// 标题字体家族名（对应原项目 getTypeface(ReadBookConfig.resolvedTitleFont)）
  ///
  /// 标题字体未配置（跟随正文）时与 [textFontFamily] 相同。
  static String? titleFontFamily;

  // 是否双页
  static bool doublePage = false;

  /// 下划线需要在行高里额外预留的高度（px）
  ///
  /// 行的几何是 `lineBase = lineBottom - descent`，即 `baseline + descent`
  /// 恒等于行盒下边界。下划线画在那里必然有一半在盒外，页面底部那行会被
  /// clipRect 裁掉。因此必须在**行高**里预留出来——这正是上游
  /// HighlightSpacing 用 PaddingSpan 撑大 fm.descent/fm.bottom 的目的。
  ///
  /// 由 [getTextChapter] 在排版前按规则算出。
  static double underlineReserve = 0.0;

  /// 屏幕像素密度（dp ↔ px）
  static double get density {
    final views = ui.PlatformDispatcher.instance.views;
    if (views.isEmpty) return 1.0;
    final dpr = views.first.devicePixelRatio;
    return dpr > 0 ? dpr : 1.0;
  }

  /// 下划线所需的额外行高：最低点（distance + extent）超出 descent 的部分
  ///
  /// extent 的口径与上游 HighlightGeometry.underlineRenderBottom 一致：
  /// 波浪按 1.5 倍线宽、双线多留一条的间距、其余按半线宽。
  /// 文字与下划线之间的最小间隙（dp）
  ///
  /// 只用于画在行盒**下方**的线型（波浪/双线）。实线画在 descent 区域里，
  /// 与字底本就隔着整个 descent，不需要额外间隙。
  static const double underlineGapDp = 0.5;

  /// 波浪线振幅
  ///
  /// 必须**不小于线宽**：振幅小于线宽时，相邻波峰与波谷的中心距小于线宽，
  /// 描边互相重叠把中间糊死，画出来像「一条粗实线带波浪边」——这正是波浪线
  /// 看起来异常的原因。
  ///
  /// 绘制端与排版端共用此函数，避免两处算出不同的振幅。
  static double underlineAmplitudeOf(HighlightUnderline u) {
    if (u.kind != HighlightUnderlineKind.wavy) return 0.0;
    // 对应原项目 drawWave：paint.strokeWidth.coerceAtLeast(1f.dpToPx())
    // 下限是 1dp，不是 0.8dp
    final sw = u.width * density;
    final amp = 1.0 * density;
    return amp > sw ? amp : sw;
  }

  /// 下划线的纵向几何
  ///
  /// 返回 `(offsetBelow, reserve)`：
  /// - `offsetBelow`：线中心相对**行盒下边界**的偏移（可为负，表示画在行盒内）
  /// - `reserve`：需要在行盒下方预留的高度（0 表示不需要预留）
  ///
  /// 线型的取舍是**行距优先**：
  /// - 实线（默认样式）画在行盒内 —— 不占用行距，绝大多数用户看不到行距变化
  /// - 波浪/双线需要的高度远超 descent，只能画在行盒下方，由排版预留
  ///
  /// 绘制端与排版端**必须共用**这个函数：以前两处各算一套，出现过预留算得
  /// 比实际占用小、末行被裁的情况。
  static (double, double) underlineGeometryOf(HighlightUnderline u) {
    final sw = u.width * density;
    final gap = underlineGapDp * density;
    final amplitude = underlineAmplitudeOf(u);

    // 双线：对应原项目 separation = width + 1f.dpToPx()，两条线画在
    // y ± separation/2（**以 y 为中心**），不是从 y 往下排两条。
    if (u.kind == HighlightUnderlineKind.double) {
      final half = (sw + density) / 2 + sw / 2;
      return (gap + half, gap + half + half);
    }

    // 实线：主体放进 descent 区域（不占行距），只把线的**下沿**探出行盒
    // gap 那么多，让线与字底之间再宽出一点。
    //
    // 之前实线完全塞进行盒（线中心 = 行盒下边界 - 半个线宽），descent 减去
    // 线宽后只剩不到 1px，线几乎贴着字——这就是「间距不足」的来源。代价是
    // 行距多 0.5dp，基本看不出来。
    if (u.kind == HighlightUnderlineKind.solid) {
      return (-sw / 2 + gap, gap);
    }

    // 线中心以上的外扩量 / 以下的外扩量
    // 点线是圆点，半径 = width/2，上下外扩量都是 sw/2（此处 amplitude 为 0）
    final above = amplitude + sw / 2;
    final below = amplitude + sw / 2;
    // 让线的上沿落在「行盒下边界 + gap」，下沿即 行盒下边界 + gap + above + below
    return (gap + above, gap + above + below);
  }

  /// 按**样式**算下划线需要预留的行高（取最大值）
  ///
  /// 抽成「按样式」而不是「按规则」，是为了让**手动标注**也能复用：标注不是
  /// 规则（没有 HighlightMatchRule），但同样带下划线样式，画上后一样会超出
  /// 行盒、不预留就会被末行裁掉。
  static double underlineReserveOfStyles(Iterable<HighlightStyle> styles) {
    var need = 0.0;
    for (final style in styles) {
      final value = reserveForStyle(style);
      if (value > need) need = value;
    }
    return need < 0 ? 0.0 : need;
  }

  static double underlineReserveOf(List<HighlightMatchRule> rules) =>
      underlineReserveOfStyles(rules.map((r) => r.style));

  /// 这一行需要预留多少下划线行高（对应上游 PaddingSpan 只作用于命中范围）
  ///
  /// 上游把 PaddingSpan `setSpan` 到**命中范围**上，因此只有命中的行被撑高。
  /// legava 用的是全局预留，此前无条件加到每一行 —— 只要有一条带下划线的
  /// 规则，整章行距都会变大，分页随之剧变。
  ///
  /// 这里按行匹配：只有命中了「带下划线」样式的行才返回 [underlineReserve]，
  /// 其余返回 0，让未命中行的行距回到正常。
  static double _underlineReserveForLine(
    String lineText,
    bool isTitle,
    List<HighlightMatchRule> matchRules,
  ) {
    if (matchRules.isEmpty || lineText.isEmpty) return 0;

    // 参与匹配的规则必须**可能改变行高**，否则每行都跑一遍正则纯属浪费：
    // - underline：线画在行盒下方，要往下占空间
    // - resolvedFontSize 大于全局字号：字本身变高（对应上游 changesTextMetrics
    //   触发的 Insets.textAscent / textDescent）。少了这条，高亮设了大字号但
    //   行距不变，文字会与上下行重叠。
    final globalSize = ReadBookConfig.durConfig.textSize.toDouble();
    final relevant = matchRules.where((r) {
      if (r.style.underline != null) return true;
      final size = r.style.resolvedFontSize;
      return size != null && size > globalSize;
    }).toList();
    if (relevant.isEmpty) return 0;

    final result = HighlightRuleMatcher.matchDetailed(
      lineText,
      relevant,
      // 标题行：整行都算标题段，让规则的 applyToTitle 生效
      titleLength: isTitle ? lineText.length : 0,
    );
    if (result.matches.isEmpty) return 0;

    var need = 0.0;
    for (final m in result.matches) {
      final r = reserveForStyle(m.style);
      if (r > need) need = r;
    }
    return need;
  }

  /// 某条样式命中时需要额外预留的行高（下划线占用 + 字号变大）
  ///
  /// 抽成可测的静态函数是因为这两者都会让行变高，缺一条就会出问题：
  /// - 少了下划线 → 末行的线被 page clipRect 裁掉（此前修过）
  /// - 少了字号 → 高亮字号变大但行距不变，文字与相邻行重叠
  static double reserveForStyle(HighlightStyle style) {
    var need = 0.0;
    final u = style.underline;
    if (u != null) {
      // 按**该样式自己的**线型 / 线宽 / 距离算，而不是用全局上限
      // underlineReserve —— 一行里只命中实线时，不该按波浪线的预留来撑高。
      // 对应上游 highlightUnderlineRenderBottom 逐个样式算再取 max。
      final value = u.distance * density + underlineGeometryOf(u).$2;
      if (value > need) need = value;
    }
    final globalSize = ReadBookConfig.durConfig.textSize.toDouble();
    final size = style.resolvedFontSize;
    if (size != null && size > globalSize) {
      // 多出来的字号按行距系数折算成额外行高
      final extra = (size - globalSize) * lineSpacingExtra;
      if (extra > need) need = extra;
    }
    return need;
  }

  /// 构造标点挤压器；模式为 none 时返回 null（省掉测量开销）
  ///
  /// **测量的平台限制（重要）**：上游用 Android 的 `Paint.getTextBounds` 取逐字
  /// 墨迹矩形，据此决定裁哪一侧、能裁多少。Flutter 没有对应 API —— TextPainter
  /// 只给排版盒，不给墨迹。所以这里只能按标点类别**估计**字形在字框内的位置：
  /// 前置标点（`“（`等）字形偏右、后置标点（`”。`等）偏左，字形约占半个字宽。
  ///
  /// 因此挤压量是**近似值**，不同字体/字号的标点位置有差异，效果会与上游略有
  /// 出入。测量实现可整体替换，见 [InkSpaceMeasurer]。
  static PunctuationCompressor? _makePunctuationCompressor(
    TextMeasure? measure,
  ) {
    final mode = ReadBookConfig().punctuationCompress;
    if (!mode.enabled) return null;
    final em = measure?.chineseCharWidth ?? contentPaintTextHeight;
    return PunctuationCompressor((char) {
      final width = measure?.measureText(char) ?? em;
      // 优先用实测墨迹（离屏渲染 + 像素扫描，见 InkBoundsMeasurer）。
      // 只有拿到真实边界，裁掉的才确确实实是墨迹外的空白——挤压力度可以
      // 放到半宽，同时保证字形不会被压到相邻的字上。
      final ink = _inkBounds?.cached(char);
      if (ink != null) {
        return (width: width, left: ink.left, right: ink.right);
      }
      // 尚未测量完成（首次排版、字体刚切换，或测量失败）：
      // 认定"墨迹占满整个字框"，于是两侧空白为 0 → 不挤压。
      //
      // 这里**不能**退回成估计值：不知道墨迹有多宽就去裁，裁掉的可能是字形
      // 本身，标点就会贴到相邻的字上（用户反馈的【兵 重叠、】（+） 紧贴）。
      // 宁可暂时不挤压，也不能压坏排版。
      return (width: width, left: 0.0, right: width);
    }, em: em);
  }

  // 视图尺寸更新防抖 Timer（对应原项目 upViewSizeRunnable）
  static Timer? _upViewSizeTimer;

  /// 配置主动变更（如状态栏开关）后调用：取消待执行的防抖，
  /// 并让紧随其后的尺寸变化立即重排，避免「新占位 + 旧排版」中间帧抖动。
  static void flushNextViewSize() {
    _upViewSizeTimer?.cancel();
    _upViewSizeTimer = null;
    _flushNextViewSize = true;
  }

  static bool _flushNextViewSize = false;

  /// 更新样式（对应原项目 Line 853-882）
  static void upStyle() {
    // 递增样式版本号，触发 ContentTextPainter.shouldRepaint 返回 true
    // 解决字重切换不生效：upStyle 更新静态 painters 后需强制重绘
    styleVersion++;

    // 字号/段评图标模板或缩放都可能变了，旧位图尺寸不再适用
    // （对应上游 clearReviewIconCache）。
    ReviewIconLoader.clear();

    // 异步加载自定义字体（对应原项目 getTypeface(ReadBookConfig.textFont)）
    //
    // 上游把 Typeface 直接设进 TextPaint，Flutter 只能通过 TextStyle.fontFamily
    // 引用，因此这里加载完成后要把家族名写进静态字段、重建 painters/measures
    // 并整体重新排版，否则「选完字体没有任何变化」。
    unawaited(
      _loadFonts(
        textFontPath: ReadBookConfig().textFont,
        titleFontPath: ReadBookConfig().titleFont,
      ),
    );

    _applyStyleSync();

    // 标点挤压依赖真实墨迹边界：异步预热缓存，完成后会再触发一次重排。
    // 必须走 ensureInkBounds 以和排版侧共享同一次测量——否则两边各起一轮、
    // 互相覆盖测量器，既慢又可能反复触发重排。
    unawaited(ensureInkBounds());

    upLayout();
  }

  /// 样式的同步部分：创建 painters、算间距/字号/缩进。
  /// 供 upStyle 与预览的静默初始化共用。
  static void _applyStyleSync() {
    _createTextPainters();

    // 间距 - 用共享排版感知的 config（shareLayout 关闭时为当前样式配置）
    // Android: lineSpacingExtra = ReadBookConfig.lineSpacingExtra / 10f = 12 / 10 = 1.2
    final config = ReadBookConfig.instance.config;
    lineSpacingExtra = config.lineSpacingExtra / 10.0;
    paragraphSpacing = config.paragraphSpacing;

    // 标题行距偏移（对应原项目 ChapterProvider.upStyle Line 309-310）：
    // titleLineSpacingExtra = (100 + extra.coerceIn(-20, 30)) / 100f
    titleLineSpacingFactor =
        (100 + config.titleLineSpacingExtra.clamp(-20, 30)) / 100.0;

    // 标题间距 - 从 Config 加载（对应原项目 Line 865-866）
    titleTopSpacing = config.titleTopSpacing;
    titleBottomSpacing = config.titleBottomSpacing;
    titleNumberSpacing = config.titleNumberSpacing;

    final bodyIndent = ReadBookConfig().paragraphIndent;
    indentCharWidth = bodyIndent.isNotEmpty
        ? _measureIndentWidth(bodyIndent)
        : 0.0;

    _calculateTextHeight();
  }

  /// 为样式预览做静默初始化：只在排版引擎尚未初始化时执行。
  ///
  /// 与 upStyle 的区别：不发事件、不加载字体、不做异步墨迹预热，
  /// 也不触碰正在阅读的书的排版状态（已初始化时直接返回）。
  static void ensureInitializedForPreview(
    int width,
    int height, {
    required double textScaleFactor,
  }) {
    if (contentPaint != null && viewWidth > 0 && viewHeight > 0) return;
    if (width <= 0 || height <= 0) return;
    ChapterProvider.textScaleFactor = textScaleFactor;
    viewWidth = width;
    viewHeight = height;
    _applyStyleSync();
    upLayout();
  }

  /// 异步测量标点的墨迹边界并在就绪后重排
  ///
  /// 排版是同步的、拿不到异步测量结果，所以走"预热 + 重排"：首次排版时缓存
  /// 为空，挤压回退到保守假设；测量完成后重排一次，让挤压用上真实边界。
  /// 确保标点墨迹已测量完成
  ///
  /// 排版入口会先 await 这里再排版。否则首次排版用的是回退值、测完再重排，
  /// 中间那一帧的间距与最终不一致，肉眼就是"先紧贴一下再恢复"的闪烁。
  /// 已完成后立即返回，不影响后续排版性能。
  /// 进行中的测量（并发调用共享，避免每次排版都重新启动一轮）
  static Future<void>? _inkMeasuring;

  static Future<void> ensureInkBounds() async {
    // 没启用标点挤压时墨迹边界没有用途：不测、也不等。否则未开挤压的读者
    // 也要为几十次离屏光栅化买单，代价就是进入阅读界面时的卡顿。
    if (!ReadBookConfig().punctuationCompress.enabled) return;
    final current = _inkBounds;
    if (current != null && current.isComplete) return;
    // 并发调用共享同一次测量：否则每次排版都会新建测量器重测一遍，
    // 越排越慢
    final future = _inkMeasuring ??= _measureInkBounds().whenComplete(
      () => _inkMeasuring = null,
    );
    try {
      // 首次测量要做多次离屏光栅化，可能明显偏慢甚至迟迟不返回；
      // 排版若一直 await 它，就会表现为"首次进入后持续卡顿、直到退出重进"
      // （重进时缓存已 complete）。所以这里只等一个有上限的时间：
      // 超时后先按回退值排版，测量在后台继续，完成后触发一次重排修正。
      await future.timeout(const Duration(milliseconds: 600));
    } on TimeoutException {
      // 测量仍在后台进行，这里放弃等待，避免阻塞排版
    }
  }

  static Future<void> _measureInkBounds() async {
    // 与 ensureInkBounds 一致：未启用挤压就不做这个开销
    if (!ReadBookConfig().punctuationCompress.enabled) return;
    final style = contentPaint?.text?.style;
    if (style == null) return;
    // 字体与字号都没变且已测完：直接复用，不必重测
    final current = _inkBounds;
    if (current != null && current.isComplete && _inkBoundsStyle == style) {
      return;
    }
    final measurer = InkBoundsMeasurer(style);
    _inkBounds = measurer;
    _inkBoundsStyle = style;
    // 全并行测量：串行测 38 个约 118ms，并行后明显更快（实测卡顿改善）。
    // 极端情况（个别光栅化迟迟不返回）由调用方的等待上限兜底。
    final results = await Future.wait([
      for (var i = 0; i < PunctuationCompressRule.size; i++)
        measurer.measure(PunctuationCompressRule.charAt(i)),
    ]);
    final measured = results.any((b) => b != null);
    measurer.isComplete = true;
    // 通知重排（正常情况下排版入口已 await，不会出现中间态）
    if (measured) {
      styleVersion++;
      postEvent(EventBus.upConfig, [2, 10]);
    }
  }

  /// 加载正文字体与标题字体（对应原项目 upStyle 里对两个 typeface 的获取）
  ///
  /// 两个路径相同（标题跟随正文）时只加载一次。加载完成后必须重建
  /// painters / measures 并重新排版，否则字体不生效。
  static Future<void> _loadFonts({
    required String textFontPath,
    required String titleFontPath,
  }) async {
    final textFamily = textFontPath.isEmpty
        ? null
        : await FontLoaderService().loadFont(textFontPath);
    // 标题未配置时与正文相同；相同路径只加载一次
    final titleFamily = titleFontPath.isEmpty || titleFontPath == textFontPath
        ? textFamily
        : await FontLoaderService().loadFont(titleFontPath);

    if (textFontFamily == textFamily && titleFontFamily == titleFamily) {
      // 字体没有变化（含两侧都未配置自定义字体的常见情况）：
      // 不重建、不发事件，避免每次 upStyle 都触发一次无意义重排
      return;
    }

    textFontFamily = textFamily;
    titleFontFamily = titleFamily;

    // 字体加载完成后，需要重新创建 TextPainter 以应用新字体
    _createTextPainters();
    // 必须重新计算文本高度和样式，否则新 painters 的 text/style 为空
    // 导致 TextColumn.draw() 读取 fontWeight 为 null，字重不生效
    _calculateTextHeight();
    upLayout();
    // 递增版本号触发重绘
    styleVersion++;
    // 字体加载是异步的，styleVersion++ 不会自动触发重绘
    // 需发送事件触发 readView.upContent() 刷新当前页面显示
    postEvent(EventBus.upConfig, [6]);
  }

  /// 加载高亮自定义字体（对应原项目 ChapterProvider.getHighlightTypeface）
  ///
  /// 上游用 `LruCache(8)` 同步取 typeface；legava 的字体只能异步加载
  /// （`ui.loadFontFromList`），所以改成"先触发加载，加载完再重排"——
  /// 与 [_loadFonts] 同一套路，否则会出现"选完高亮字体没变化"。
  ///
  /// 字体未变化时不重建、不发事件，避免每次排版都触发无意义重排。
  static Future<void> _loadHighlightFonts(Iterable<String> fontPaths) async {
    var changed = false;
    for (final path in fontPaths.toSet()) {
      if (path.isEmpty) continue;
      final before = FontLoaderService().getFontFamily(path);
      final family = await FontLoaderService().loadFont(path);
      if (family != null && before != family) changed = true;
    }
    if (!changed) return;

    // 与 _loadFonts 一致：新字体必须重建 painters/measures 并重排才生效
    _createTextPainters();
    _calculateTextHeight();
    upLayout();
    styleVersion++;
    postEvent(EventBus.upConfig, [6]);
  }

  /// 标题字重（对应原项目 getPaints 的 titleFont 分支）
  ///
  /// [titleBold] 取值来自 [ReadBookConfig.titleBold]：
  /// -1 → 跟随 legacy 效果（由 textBold 派生）；0/1/2 → 正常/粗体/细体。
  static FontWeight titleFontWeightOf(int titleBold, int textBold) {
    switch (titleBold) {
      case 0:
        return FontWeight.normal;
      case 1:
        return FontWeight.bold;
      case 2:
        return FontWeight.w300;
      default:
        // legacy：与上游 getPaints 的 (legacyTitleFont, textFont) 一致
        return switch (textBold) {
          1 => FontWeight.w900,
          2 => FontWeight.normal,
          _ => FontWeight.bold,
        };
    }
  }

  /// 正文字重（对应原项目 getPaints 的 textFont 分支）
  static FontWeight textFontWeightOf(int textBold) {
    switch (textBold) {
      case 1:
        return FontWeight.bold;
      case 2:
        return FontWeight.w300;
      default:
        return FontWeight.normal;
    }
  }

  /// 创建 TextPainter（对应原项目 getPaints）
  static void _createTextPainters() {
    // 标题 TextPainter
    titlePaint = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
    );

    // 正文 TextPainter
    contentPaint = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
    );

    // 章节编号 TextPainter（对应上游 TextPaint(titlePaint)）
    titleNumberPaint = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.left,
    );

    // 评论按钮 TextPainter
    reviewPaint = TextPainter(
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    );
  }

  /// 计算文本高度
  static void _calculateTextHeight() {
    final layoutConfig = ReadBookConfig.instance.config;
    final letterSpacing = layoutConfig.letterSpacing;
    final titleSize = layoutConfig.titleSize;
    // 对应原项目 cPaint.textSize = ReadBookConfig.textSize.toFloat().spToPx()
    // spToPx() = sp * scaledDensity = sp * density * fontScale
    // Flutter 中 fontSize 已包含 density（通过 devicePixelRatio），需手动补偿 fontScale
    // 桌面端额外乘 platformScaleFactor (96/160)，使字号物理尺寸与 Android 一致
    final textSize =
        ReadBookConfig().textSize.toDouble() *
        textScaleFactor *
        platformScaleFactor;
    final titleFontSize =
        (textSize + titleSize * textScaleFactor * platformScaleFactor)
            .toInt()
            .toDouble();
    // 章节编号字号：上游 titleNumberPaint.textSize = textSize + titleNumberSize
    // （相对正文字号的 sp 偏移），不是相对标题字号。
    final titleNumberFontSize =
        (textSize +
                layoutConfig.titleNumberSize *
                    textScaleFactor *
                    platformScaleFactor)
            .toInt()
            .toDouble();

    // 根据 textBold / titleBold 配置选择标题和正文的 FontWeight
    // （对应原项目 getPaints Line 658-692：标题字重优先由 titleBold 决定，
    // -1 时保持原有「随正文变化」的效果）
    final textBold = ReadBookConfig.instance.config.textBold;
    final titleBold = ReadBookConfig().titleBold;
    final titleFontWeight = titleFontWeightOf(titleBold, textBold);
    final contentFontWeight = textFontWeightOf(textBold);

    // 自定义字体（对应原项目 typeface / titleTypeface）
    // family 为空时 TextStyle.fontFamily 传 null，使用系统默认字体
    final textFamily = textFontFamily;
    final titleFamily = titleFontFamily;

    if (contentPaint != null) {
      textMeasure = TextMeasure(
        TextStyle(
          fontSize: textSize,
          fontWeight: contentFontWeight,
          fontFamily: textFamily,
          letterSpacing: letterSpacing,
        ),
      );
    }

    if (contentPaint != null) {
      titleTextMeasure = TextMeasure(
        TextStyle(
          fontSize: titleFontSize,
          fontWeight: titleFontWeight,
          fontFamily: titleFamily,
          letterSpacing: letterSpacing,
        ),
      );
    }

    if (titlePaint != null) {
      titlePaint!.text = TextSpan(
        text: '测',
        style: TextStyle(
          fontSize: titleFontSize,
          fontWeight: titleFontWeight,
          fontFamily: titleFamily,
          letterSpacing: letterSpacing,
        ),
      );
      titlePaint!.layout();
      titlePaintTextHeight = titlePaint!.preferredLineHeight;
      final titleMetrics = titlePaint!.computeLineMetrics();
      if (titleMetrics.isNotEmpty) {
        titlePaintFontMetrics = FontMetrics(
          ascent: -titleMetrics.first.ascent,
          descent: titleMetrics.first.descent,
          top: -titleMetrics.first.ascent,
          bottom: titleMetrics.first.descent,
        );
      } else {
        titlePaintFontMetrics = FontMetrics();
      }
    }

    // 章节编号：复制标题的字体/字重，只替换字号（对应上游 TextPaint(titlePaint)）
    if (titleNumberPaint != null) {
      final numberStyle = TextStyle(
        fontSize: titleNumberFontSize,
        fontWeight: titleFontWeight,
        fontFamily: titleFamily,
        letterSpacing: letterSpacing,
      );
      titleNumberTextMeasure = TextMeasure(numberStyle);
      titleNumberPaint!.text = TextSpan(text: '测', style: numberStyle);
      titleNumberPaint!.layout();
      titleNumberPaintTextHeight = titleNumberPaint!.preferredLineHeight;
      final numberMetrics = titleNumberPaint!.computeLineMetrics();
      if (numberMetrics.isNotEmpty) {
        titleNumberPaintFontMetrics = FontMetrics(
          ascent: -numberMetrics.first.ascent,
          descent: numberMetrics.first.descent,
          top: -numberMetrics.first.ascent,
          bottom: numberMetrics.first.descent,
        );
      } else {
        titleNumberPaintFontMetrics = FontMetrics();
      }
    }

    if (contentPaint != null) {
      contentPaint!.text = TextSpan(
        text: '测',
        style: TextStyle(
          fontSize: textSize,
          fontWeight: contentFontWeight,
          fontFamily: textFamily,
          letterSpacing: letterSpacing,
        ),
      );
      contentPaint!.layout();
      contentPaintTextHeight = contentPaint!.preferredLineHeight;
      final contentMetrics = contentPaint!.computeLineMetrics();
      if (contentMetrics.isNotEmpty) {
        contentPaintFontMetrics = FontMetrics(
          ascent: -contentMetrics.first.ascent,
          descent: contentMetrics.first.descent,
          top: -contentMetrics.first.ascent,
          bottom: contentMetrics.first.descent,
        );
      } else {
        contentPaintFontMetrics = FontMetrics();
      }
    }
  }

  /// 测量缩进宽度
  static double _measureIndentWidth(String bodyIndent) {
    final letterSpacing = ReadBookConfig.instance.config.letterSpacing;
    // 对应原项目 spToPx() 补偿 fontScale，桌面端额外补偿平台缩放
    final textSize =
        ReadBookConfig().textSize.toDouble() *
        textScaleFactor *
        platformScaleFactor;
    final painter = TextPainter(
      text: TextSpan(
        text: bodyIndent,
        // 用正文的字体/字重测量（对应原项目 StaticLayout.getDesiredWidth
        // 传入的 contentPaint）
        style: TextStyle(
          fontSize: textSize,
          fontWeight: textFontWeightOf(ReadBookConfig.instance.config.textBold),
          fontFamily: textFontFamily,
          letterSpacing: letterSpacing,
        ),
      ),
      textDirection: TextDirection.ltr,
    );
    painter.layout();
    return painter.width / bodyIndent.length;
  }

  /// 更新布局尺寸（对应原项目 Line 990-1035）
  static void upLayout() {
    if (viewWidth <= 0 || viewHeight <= 0) {
      return;
    }

    // 边距 - 先设置边距，后续双列判断需要用到（对应原项目 Line 1009-1012）
    final layoutConfig = ReadBookConfig.instance.config;
    paddingLeft = layoutConfig.paddingLeft;
    paddingTop = layoutConfig.paddingTop;
    paddingRight = layoutConfig.paddingRight;
    paddingBottom = layoutConfig.paddingBottom;

    // 判断是否双页（对应原项目 Line 991-1003）
    // Flutter 优化：原项目用 viewWidth > viewHeight 判断横屏，
    // 但桌面窗口始终横屏，简单判断会导致小窗口也启用双列。
    // 改用宽高比阈值（>= 1.4）动态判断，窗口调整时自动切换单/双列。
    // 同时保留原项目的 pageAnim != 3 检查（滚动模式不支持双列）。
    const double aspectRatioThreshold = 1.4; // 宽高比阈值
    const double minColumnWidth = 300.0; // 双列时每列最小可读宽度（dp）
    final isScrollMode = ReadBookConfig.durConfig.curPageAnim() == 3;

    final doublePageMode = AppConfig.instance.doublePageHorizontal;
    switch (doublePageMode) {
      case "0":
        doublePage = false;
        break;
      case "1":
        doublePage = !isScrollMode;
        break;
      case "2":
        // 横屏时自动双页：宽高比达标 + 非滚动模式 + 每列宽度足够
        final aspectRatio = viewWidth / viewHeight;
        final columnWidth =
            (viewWidth - paddingLeft - paddingRight) / 2 - paddingRight;
        doublePage =
            aspectRatio >= aspectRatioThreshold &&
            !isScrollMode &&
            columnWidth >= minColumnWidth;
        break;
      case "3":
        // 横屏或平板时自动双页
        final aspectRatio = viewWidth / viewHeight;
        final isPad = SystemUtils.isTablet(
          viewWidth.toDouble(),
          viewHeight.toDouble(),
        );
        final columnWidth =
            (viewWidth - paddingLeft - paddingRight) / 2 - paddingRight;
        doublePage =
            (aspectRatio >= aspectRatioThreshold || isPad) &&
            !isScrollMode &&
            columnWidth >= minColumnWidth;
        break;
      default:
        doublePage = false;
    }

    // 双页模式：限制最大列宽，超出时居中显示
    if (doublePage) {
      final columnFullWidth = viewWidth ~/ 2 - paddingLeft - paddingRight;
      if (columnFullWidth > maxVisibleWidth) {
        visibleWidth = maxVisibleWidth.toInt();
        columnOffset = (columnFullWidth - visibleWidth) ~/ 2;
      } else {
        visibleWidth = columnFullWidth;
        columnOffset = 0;
      }
    } else {
      visibleWidth = viewWidth - paddingLeft - paddingRight;
      columnOffset = 0;
    }

    // 留1dp画最后一行下划线
    visibleHeight = viewHeight - paddingTop - paddingBottom;
    visibleRight = viewWidth - paddingRight;
    visibleBottom = paddingTop + visibleHeight;

    if (paddingLeft >= visibleRight || paddingTop >= visibleBottom) {
      // 对应原项目 AppLog.put("边距设置过大，请重新设置", toast = true)
      AppLog().put(AppI18n.t('padding_too_large'), toast: true);
      setFallbackLayout();
    }
  }

  /// 设置备用布局（对应原项目 Line 1037-1051）
  static void setFallbackLayout() {
    paddingLeft = 20;
    paddingTop = 5;
    paddingRight = 20;
    paddingBottom = 5;

    // 双页模式：限制最大列宽，超出时居中显示
    if (doublePage) {
      final columnFullWidth = viewWidth ~/ 2 - paddingLeft - paddingRight;
      if (columnFullWidth > maxVisibleWidth) {
        visibleWidth = maxVisibleWidth.toInt();
        columnOffset = (columnFullWidth - visibleWidth) ~/ 2;
      } else {
        visibleWidth = columnFullWidth;
        columnOffset = 0;
      }
    } else {
      visibleWidth = viewWidth - paddingLeft - paddingRight;
      columnOffset = 0;
    }

    visibleHeight = viewHeight - paddingTop - paddingBottom;
    visibleRight = viewWidth - paddingRight;
    visibleBottom = paddingTop + visibleHeight;
  }

  /// 更新视图尺寸（对应原项目 Line 961-978）
  ///
  /// 仅高度变化时延迟 300ms 更新，防止频繁重排；
  /// 宽度变化时立即更新；尺寸未变但有待执行的延迟任务时取消它。
  static void upViewSize(int width, int height) {
    if (width <= 0 || height <= 0) {
      return;
    }

    if (width != viewWidth || height != viewHeight) {
      // 配置主动变更后的首次尺寸变化立即重排，避免可见抖动
      if (_flushNextViewSize) {
        _flushNextViewSize = false;
        notifyViewSizeChange(width, height);
      } else if (width == viewWidth) {
        // 仅高度变化，延迟 300ms 更新（对应原项目 handler.postDelayed(300)）
        _upViewSizeTimer?.cancel();
        _upViewSizeTimer = Timer(const Duration(milliseconds: 300), () {
          _upViewSizeTimer = null;
          notifyViewSizeChange(width, height);
        });
      } else {
        // 宽度变化，立即更新
        notifyViewSizeChange(width, height);
      }
    } else if (_upViewSizeTimer != null) {
      // 尺寸未变但有待执行的延迟任务，取消它
      _upViewSizeTimer!.cancel();
      _upViewSizeTimer = null;
    }
  }

  /// 通知视图尺寸变化（对应原项目 Line 980-985）
  static void notifyViewSizeChange(int width, int height) {
    viewWidth = width;
    viewHeight = height;
    // 确保 TextPainter 已初始化（首次进入阅读页时 upStyle 尚未被调用）
    if (contentPaint == null) {
      upStyle();
    }
    upLayout();
    postEvent(EventBus.upConfig, [5]);
  }

  /// 获取拆分完的章节数据（对应原项目 Line 163-316）
  ///
  /// 功能：
  /// - 处理标题排版（支持 titleMode 配置）
  /// - 处理正文排版（支持段评功能）
  /// - 设置页面信息和布局
  static Future<TextChapter> getTextChapter({
    required Book book,
    required BookChapter bookChapter,
    required String displayTitle,
    required BookContent bookContent,
    required int chapterSize,
  }) async {
    final contents = bookContent.textList;
    final textPages = <TextPage>[];
    final stringBuilder = StringBuffer();

    // 标点墨迹边界也要在排版之前就绪：否则会先用回退值排一遍、测完再重排，
    // 中间那一帧的间距和最终不一致，看起来就是"先紧贴一下再恢复"的闪烁。
    await ensureInkBounds();

    // 高亮规则必须在排版**之前**加载：下划线要占用行高，排版时就得知道
    // 需要预留多少，事后才知道就来不及了（会把线画到行盒外被裁掉）。
    final matchRules = await _loadMatchRules(book);
    // 手动标注同样要提前加载：预设样式里有带下划线的（波浪线 / 实线），标注
    // 画上下划线后一样会超出行盒，不预留的话末行照样被裁。标注用布局坐标、
    // 不依赖 titleLength，所以能提前到这里；顺带让排版后复用，省一次查库。
    final manual = await _loadManualMatches(
      bookUrl: book.bookUrl,
      chapterIndex: bookChapter.index,
    );
    final ruleReserve = underlineReserveOf(matchRules);
    final manualReserve = underlineReserveOfStyles(
      manual.$1.map((m) => m.style),
    );
    underlineReserve = ruleReserve > manualReserve
        ? ruleReserve
        : manualReserve;

    // 高亮自定义字体：异步加载，加载完成后会重建 painters 并重排（见
    // _loadHighlightFonts）。绘制时再从 FontLoaderService 同步取 family。
    unawaited(
      _loadHighlightFonts([
        ...matchRules.map((r) => r.style.fontPath),
        ...manual.$2.map((h) => h.styleObj().fontPath),
      ]),
    );

    var absStartX = paddingLeft + columnOffset;
    var durY = 0.0;

    textPages.add(TextPage());

    // 标题处理（对应原项目 Line 176）
    //
    // titleMode 语义取自原项目 ReadBookConfig.kt Line 293-295：
    //   0 = 居左，1 = 居中，2 = 隐藏
    //（居中判定见 isMiddleTitle：titleMode == 1）
    // 因此「排版标题」的条件是「非隐藏」，卷标题即使隐藏模式也要排版。
    final layoutConfig = ReadBookConfig.instance.config;
    final titleMode = layoutConfig.titleMode;
    final splitTitle = ChapterTitleParser.split(
      displayTitle,
      enabled: layoutConfig.splitChapterTitle,
      isVolume: bookChapter.isVolume,
    );
    // 正文在整章文本中的起点（标题及其后换行之后）。
    // 高亮规则靠它在「标题段 / 正文段」之间切分：标题也被排成了行，因此
    // chapterPosition 与整章文本下标是同一坐标系，两者可以直接对上。
    var titleLength = 0;
    if (titleMode != 2 || bookChapter.isVolume) {
      // 章节编号与标题分行时，编号段用第三套样式（对应上游
      // TextChapterLayout 的 `listOf(it.first to true, it.second to false)`）。
      final titles = splitTitle == null
          ? displayTitle
              .split('\n')
              .where((t) => t.trim().isNotEmpty)
              .map((t) => (text: t, isTitleNumber: false))
              .toList()
          : <({String text, bool isTitleNumber})>[
              (text: splitTitle.prefix, isTitleNumber: true),
              (text: splitTitle.name, isTitleNumber: false),
            ];

      for (final title in titles) {
        final result = await _setTypeText(
          matchRules: matchRules,
          book: book,
          x: absStartX,
          y: durY,
          // 段评评论列不再内嵌在文本中，改为段尾追加（对应上游新版 TextChapterLayout）
          text: title.text,
          textPages: textPages,
          stringBuilder: stringBuilder,
          isTitle: true,
          isTitleNumber: title.isTitleNumber,
          emptyContent: contents.isEmpty,
          isVolumeTitle: bookChapter.isVolume,
          textHeight: title.isTitleNumber
              ? titleNumberPaintTextHeight
              : titlePaintTextHeight,
          fontMetrics: title.isTitleNumber
              ? titleNumberPaintFontMetrics
              : titlePaintFontMetrics,
          measureForLayout: title.isTitleNumber
              ? titleNumberTextMeasure
              : titleTextMeasure,
        );

        absStartX = result.$1;
        durY = result.$2;
        // 上游 TextChapterLayout Line 423：编号行之后追加 titleNumberSpacing。
        if (title.isTitleNumber) durY += titleNumberSpacing;
      }

      if (textPages.last.lines.isNotEmpty) {
        final titleLine = textPages.last.lines.last;
        titleLine.isParagraphEnd = true;
        // 标题段评论列（reviewId = -1，对应上游 appendReviewColumnIfNeeded）
        appendReviewColumnIfNeeded(titleLine, paragraphNum: 0, isTitle: true);
      }
      stringBuilder.write('\n');
      titleLength = stringBuilder.length;
      durY += titleBottomSpacing;
    }

    // 正文处理（对应原项目 Line 199-285）
    for (var contentIndex = 0; contentIndex < contents.length; contentIndex++) {
      final content = contents[contentIndex];
      // 正文段序号从 1 开始（对应上游 paragraphNum）
      final paragraphNum = contentIndex + 1;
      final imageStyle = book.getImageStyle();

      // 如果图片样式为文字嵌入类型（对应原项目 Line 200-228）
      if (imageStyle == Book.imgStyleText) {
        // 将图片替换为特殊字符，收集图片 URL 列表
        var processedText = content.replaceAll(srcReplaceChar, '▣');
        final srcList = <String>[];
        final sb = StringBuffer();

        final matcher = AppPattern.imgPattern.allMatches(processedText);
        var lastEnd = 0;

        for (final match in matcher) {
          // 添加匹配前的文本
          sb.write(processedText.substring(lastEnd, match.start));

          // 提取图片 URL
          final src = match.group(1);
          if (src != null && src.isNotEmpty) {
            srcList.add(src);
            // 替换为特殊字符
            sb.write(srcReplaceChar);
          }

          lastEnd = match.end;
        }

        // 添加剩余文本
        sb.write(processedText.substring(lastEnd));
        processedText = sb.toString();

        // 调用 _setTypeText，传入 srcList
        final result = await _setTypeText(
          matchRules: matchRules,
          book: book,
          x: absStartX,
          y: durY,
          text: processedText,
          textPages: textPages,
          stringBuilder: stringBuilder,
          isTitle: false,
          srcList: srcList.isEmpty ? null : srcList,
        );

        absStartX = result.$1;
        durY = result.$2;
      } else {
        // 其他图片样式：分别处理文本和图片（对应原项目 Line 229-282）
        final matcher = AppPattern.imgPattern.allMatches(content);
        var start = 0;

        for (final match in matcher) {
          // 处理图片前的文本
          final textBefore = content.substring(start, match.start);
          if (textBefore.isNotEmpty) {
            final result = await _setTypeText(
              matchRules: matchRules,
              book: book,
              x: absStartX,
              y: durY,
              text: textBefore,
              textPages: textPages,
              stringBuilder: stringBuilder,
              isTitle: false,
            );

            absStartX = result.$1;
            durY = result.$2;
          }

          // 处理图片（对应原项目 Line 250-262）
          final src = match.group(1);
          if (src != null && src.isNotEmpty) {
            final result = await _setTypeImage(
              book: book,
              src: src,
              x: absStartX,
              y: durY,
              textPages: textPages,
              textHeight: contentPaintTextHeight,
              stringBuilder: stringBuilder,
              imageStyle: imageStyle,
            );

            absStartX = result.$1;
            durY = result.$2;
          }

          start = match.end;
        }

        // 处理图片后的文本（对应原项目 Line 265-281）
        if (start < content.length) {
          final textAfter = content.substring(start);
          if (textAfter.isNotEmpty) {
            final result = await _setTypeText(
              matchRules: matchRules,
              book: book,
              x: absStartX,
              y: durY,
              text: textAfter,
              textPages: textPages,
              stringBuilder: stringBuilder,
              isTitle: false,
            );

            absStartX = result.$1;
            durY = result.$2;
          }
        }
      }

      if (textPages.last.lines.isNotEmpty) {
        final lastLine = textPages.last.lines.last;
        lastLine.isParagraphEnd = true;
        // 正文段评论列（对应上游 appendReviewColumnIfNeeded）
        appendReviewColumnIfNeeded(
          lastLine,
          paragraphNum: paragraphNum,
          isTitle: false,
        );
      }
      stringBuilder.write('\n');
    }

    // 设置最后一页高度
    final textPage = textPages.last;
    const endPadding = 20.0;
    final durYPadding = durY + endPadding;

    if (textPage.height < durYPadding) {
      textPage.height = durYPadding;
    } else {
      textPage.height += endPadding;
    }

    textPage.text = stringBuilder.toString();

    // 正文高亮：整章排完版后统一映射
    //
    // 必须放在所有行生成之后——chapterPosition 是跨页累加的，只有此时才确定。
    // manual 复用排版前已加载的结果（见本函数开头），不再重复查库。
    await _applyHighlights(
      textPages: textPages,
      titleLength: titleLength,
      matchRules: matchRules,
      manualMatches: manual.$1,
      manualItems: manual.$2,
    );

    // 排版后一页正文行都没有时补一个可见提示页。
    //
    // 典型场景：正文本身为空、正文只有与标题重复的一行被去除、或替换规则
    // 清空了正文，同时用户开启了“隐藏标题”。此时如果直接返回空 TextPage，
    // ContentTextPainter 画不出任何内容，只剩 PageView 的页脚章节标题，
    // 看起来就是正文丢失。消息页会按 visibleHeight 居中显示提示。
    if (textPages.every((page) => page.lines.isEmpty)) {
      for (final page in textPages) {
        page.text = AppI18n.t('content_empty_brackets');
        page.isMsgPage = true;
        page.format();
      }
    }

    for (var index = 0; index < textPages.length; index++) {
      final item = textPages[index];
      item.index = index;
      item.chapterIndex = bookChapter.index;
      item.chapterSize = chapterSize;
      item.title = displayTitle;
      item.doublePage = doublePage;
      item.paddingTop = paddingTop.toDouble();
      item.upLinesPosition();
    }

    return TextChapter(
      chapter: bookChapter,
      position: bookChapter.index,
      title: displayTitle,
      chaptersSize: chapterSize,
      sameTitleRemoved:
          bookContent.sameTitleRemoved, // 从 bookContent 获取（对应原项目 Line 311）
      isVip: bookChapter.isVip,
      isPay: bookChapter.isPay,
      effectiveReplaceRules:
          bookContent.effectiveReplaceRules ??
          [], // 从 bookContent 获取（对应原项目 Line 314）
      layoutTitleLength: titleLength,
      textPages: textPages,
    );
  }

  /// 加载本书适用的高亮规则
  ///
  /// 失败时返回空列表（静默降级为无高亮）：排版不能因为读规则失败就中断。
  static Future<List<HighlightMatchRule>> _loadMatchRules(Book book) async {
    try {
      return await HighlightRuleLoader.forBook(book);
    } catch (e) {
      AppLog().put('高亮：加载规则失败\n$e');
      return const <HighlightMatchRule>[];
    }
  }

  /// 加载本章的手动标注，换算成**整章坐标**的命中区间
  ///
  /// 坐标系是这里最容易错的地方，必须三处一致：
  /// - `BookHighlight.chapterPos`：布局坐标，**含标题**（= 整章下标）
  /// - `TextPage.chapterPosition`（即 [TextChapter.getReadLength]）：整章下标
  /// - `TextLine.chapterPosition`：整章下标
  ///
  /// 三者都是整章坐标，因此**不能**用 bodyStart/bodyEnd 去减标题长度——
  /// 那样会让标注整体偏移 titleLength，表现为"高亮画在别处、字数也不对"。
  ///
  /// 失败时返回空列表（静默降级）：读标注失败不该让整章打不开。
  ///
  /// 同时返回**标注本身**：渲染只需要样式，但点击/长按命中要能知道"点中的是
  /// 哪一条"，否则无法在阅读页直接编辑。两者下标一一对应。
  static Future<(List<RuleMatch>, List<BookHighlight>)> _loadManualMatches({
    required String bookUrl,
    required int chapterIndex,
  }) async {
    try {
      final list = await appDb.highlightDao.getByBook(bookUrl);
      final matches = <RuleMatch>[];
      final items = <BookHighlight>[];
      for (final h in list) {
        if (h.chapterIndex != chapterIndex) continue;
        // 直接用布局坐标（含标题），与 TextPage.chapterPosition 同一坐标系
        final start = h.chapterPos;
        final end = h.chapterPosEnd;
        // 标题长度变化时可能算成空区间或反向，丢弃
        if (end <= start) continue;
        items.add(h);
        matches.add(
          RuleMatch(
            start: start,
            end: end,
            // 手动标注没有规则归属，ruleId 用固定负值以便与规则命中区分
            ruleId: -1,
            style: h.styleObj(),
            applyToTitle: false,
            applyToBody: true,
          ),
        );
      }
      return (matches, items);
    } catch (e) {
      AppLog().put('高亮：加载标注失败\n$e');
      return (const <RuleMatch>[], const <BookHighlight>[]);
    }
  }

  /// 把高亮命中映射到每一行（排版完成后调用）
  ///
  /// 失败时**静默降级为无高亮**：排版在主线程路径上，不能因为读规则失败
  /// 就让整章打不开。规则有问题的后果只是"没高亮"，不影响阅读。
  /// [matchRules] 由 [getTextChapter] 在排版前加载后传入
  /// [manualMatches] 手动标注，坐标系与 [matchRules] 的命中一致（正文坐标）
  static Future<void> _applyHighlights({
    required List<TextPage> textPages,
    required int titleLength,
    required List<HighlightMatchRule> matchRules,
    List<RuleMatch> manualMatches = const <RuleMatch>[],
    List<BookHighlight> manualItems = const <BookHighlight>[],
  }) async {
    // 没有适用规则也没有标注是常态（大多数书都没配），不记日志
    if (textPages.isEmpty) return;
    if (matchRules.isEmpty && manualMatches.isEmpty) return;

    try {
      for (var pageIndex = 0; pageIndex < textPages.length; pageIndex++) {
        final pageText = textPages[pageIndex].text;
        if (pageText.isEmpty) continue;

        // 必须**按页**匹配：stringBuilder 在每页写完后被 clear()，
        // 所以 page.text 只是本页文本，pagePosition 是**页内**偏移——两者
        // 刚好配套。若拿「整章文本」去匹配，后面几页会全部算错。
        // 标题只排在第一页，因此只有第一页需要传 titleLength。
        final matches = <RuleMatch>[];
        if (matchRules.isNotEmpty) {
          matches.addAll(
            HighlightRuleMatcher.matchDetailed(
              pageText,
              matchRules,
              titleLength: pageIndex == 0 ? titleLength : 0,
            ).matches,
          );
        }

        // 手动标注是**整章**坐标，而本页匹配与行映射用的是**页内**坐标，
        // 因此要减掉本页在章内的起始偏移。
        final pageBase = textPages[pageIndex].chapterPosition;
        if (manualMatches.isNotEmpty) {
          for (final m in manualMatches) {
            matches.add(
              RuleMatch(
                start: m.start - pageBase,
                end: m.end - pageBase,
                ruleId: m.ruleId,
                style: m.style,
                applyToTitle: m.applyToTitle,
                applyToBody: m.applyToBody,
              ),
            );
          }
        }

        for (final line in textPages[pageIndex].lines) {
          // pagePosition 在该行文本写入前取得，就是本页内的起始下标
          line.highlightRanges = rangesForLine(
            matches,
            line.pagePosition,
            line.charSize,
          );
          // 手动标注的**身份**也要逐行记录：命中测试需要知道"点中的是哪一条"
          line.manualHighlights = manualRangesForLine(
            manualMatches,
            manualItems,
            // 标注是整章坐标，行的 pagePosition 是页内坐标，相加得章内坐标
            line.pagePosition + pageBase,
            line.charSize,
          );
        }
      }
    } catch (e) {
      // 匹配失败同样降级，绝不影响正文显示
      AppLog().put('高亮：匹配失败\n$e');
    }
  }

  /// 排版文字（对应原项目 Line 468-612）
  ///
  /// 实现完整的文本断行、对齐、缩进等逻辑
  static Future<(int, double)> _setTypeText({
    required List<HighlightMatchRule> matchRules,
    required Book book,
    required int x,
    required double y,
    required String text,
    required List<TextPage> textPages,
    required StringBuffer stringBuilder,
    required bool isTitle,

    /// 是否为「章节编号」行（splitChapterTitle 开启时的第一段）
    bool isTitleNumber = false,
    bool emptyContent = false,
    bool isVolumeTitle = false,
    List<String>? srcList,
    double? textHeight,
    FontMetrics? fontMetrics,
    TextMeasure? measureForLayout,
  }) async {
    var absStartX = x;

    final effectiveTextHeight = textHeight ?? contentPaintTextHeight;
    final effectiveFontMetrics = fontMetrics ?? contentPaintFontMetrics;
    final effectiveMeasure = measureForLayout ?? textMeasure;
    // 标题行使用独立的行距系数；编号行虽然 isTitle=true，但上游按正文行距处理
    // （TextChapterLayout Line 1149: if (isTitle && !isTitleNumber) ... else ...）
    final effectiveLineSpacing = isTitle && !isTitleNumber
        ? titleLineSpacingFactor
        : lineSpacingExtra;

    final useZhLayout = ReadBookConfig().useZhLayout;
    final cnCharWidth = effectiveMeasure?.chineseCharWidth ?? 0.0;
    final words = _splitWords(text);
    final widths = _measureWidthsWith(text, effectiveMeasure);

    // 标点挤压必须在断行**之前**改写字宽：让出的宽度要能被断行用上（一行因此
    // 多排下一个字），否则挤压只影响列排布、起不到"多排字"的效果。
    final compressor = _makePunctuationCompressor(effectiveMeasure);
    compressor?.beginParagraph(
      text,
      widths,
      ReadBookConfig().punctuationCompress,
    );

    // 段首标点悬挂宽度（对应上游 hangingPunctuationWidth）
    //
    // 悬挂标点排在缩进内、不占行宽，因此首行可以**多排**一个悬挂宽度；
    // 列排布阶段再把它画进缩进里（见 _addCharsToLineFirst/Natural）。
    // 另一条断行路径 _layoutWithTextPainter 用 Flutter 原生 TextPainter，
    // 没有逐行缩进（上游靠 StaticLayout 的 rightIndents 实现），
    // 改为"首行用放宽宽度、其余行用版心宽度"两次排版来等价。
    // 注意：标点挤压仍只在中文排版下生效——TextPainter 按字体原生字宽断行，
    // 不接受自定义字宽数组（上游 StaticLayout 接受 textWidths），这是平台差异。
    final bodyIndent = ReadBookConfig().paragraphIndent;
    final hangingWidth =
        (!isTitle &&
            ReadBookConfig().hangingPunctuation &&
            HangingPunctuation.shouldHang(text, bodyIndent))
        ? HangingPunctuation.hangingWidth(
            widths: widths,
            indentLength: bodyIndent.length,
            indentCharWidth: indentCharWidth,
          )
        : 0.0;

    // 非中文排版路径默认用 TextPainter 引擎断行，但它不接受自定义字宽数组
    // （上游 StaticLayout 接受 textWidths）。需要自定义字宽时（标点挤压或
    // 段首悬挂）改用逐字累加断行，这样这两个功能就不必依赖
    // 「使用自定义中文分行」开关——读中文但不换断行引擎也能调。
    final needsCustomWidths = compressor != null || hangingWidth > 0.0;

    final layout = useZhLayout
        ? ZhLayout.layout(
            text,
            words,
            widths,
            visibleWidth.toDouble(),
            bodyIndent.length,
            cnCharWidth,
            hangingWidth,
          )
        : needsCustomWidths
        ? WidthLayout.layout(
            words,
            widths,
            visibleWidth.toDouble(),
            hangingWidth: hangingWidth,
          )
        : _layoutWithTextPainter(
            text,
            visibleWidth.toDouble(),
            isTitleNumber
                ? titleNumberPaint!
                : isTitle
                    ? titlePaint!
                    : contentPaint!,
            widths: widths,
          );

    var durY = y;

    // 标题垂直居中处理
    if (emptyContent && textPages.length == 1) {
      final textPage = textPages.last;
      if (textPage.lines.isEmpty) {
        final ty = (visibleHeight - layout.length * effectiveTextHeight) / 2;
        durY = ty > titleTopSpacing ? ty : titleTopSpacing.toDouble();
      } else {
        // 调整已有行的位置（对应原项目 Line 500-511）
        var textLayoutHeight = layout.length * effectiveTextHeight;
        final firstLine = textPage.lines.first;

        if (firstLine.lineTop < textLayoutHeight + titleTopSpacing) {
          textLayoutHeight = firstLine.lineTop - titleTopSpacing;
        }

        // 遍历所有已有行，调整它们的位置
        for (final line in textPage.lines) {
          line.lineTop -= textLayoutHeight;
          line.lineBase -= textLayoutHeight;
          line.lineBottom -= textLayoutHeight;
        }

        durY = y - textLayoutHeight;
      }
    } else if (isTitle &&
        textPages.length == 1 &&
        textPages.last.lines.isEmpty) {
      durY = y + titleTopSpacing;
    }

    // 外层已测量的逐字数据（widths 已被标点挤压就地改写）。
    // 逐行处理优先切片复用它，避免重新测量丢掉挤压结果。
    final paraWords = words;
    final paraWidths = widths;

    // 逐行处理（对应原项目 Line 519-609）
    for (var lineIndex = 0; lineIndex < layout.length; lineIndex++) {
      final textLine = TextLine(
        isTitle: isTitle,
        isTitleNumber: isTitleNumber,
      );
      final breakResult = layout[lineIndex];

      // 检查是否需要换页（对应原项目 Line 521-542）
      // 必须把下划线的预留量算进断行判定：裁剪线是 visibleBottom = paddingTop +
      // visibleHeight，若只按 effectiveTextHeight 判定，最后一行会被放进
      // "行高塞得下、但下划线塞不下"的位置，页底那条线就会被切掉。
      if (durY + effectiveTextHeight + underlineReserve > visibleHeight) {
        final textPage = textPages.last;

        if (doublePage && absStartX < viewWidth ~/ 2) {
          // 当前页面左列结束
          textPage.leftLineSize = textPage.lines.length;
          absStartX = viewWidth ~/ 2 + paddingLeft + columnOffset;
        } else {
          // 当前页面结束
          if (textPage.leftLineSize == 0) {
            textPage.leftLineSize = textPage.lines.length;
          }

          textPage.text = stringBuilder.toString();
          textPages.add(TextPage());
          stringBuilder.clear();
          absStartX = paddingLeft + columnOffset;
        }

        if (textPage.height < durY) {
          textPage.height = durY;
        }

        durY = 0.0;
      }

      // 获取行文本（对应原项目 Line 543-547）
      final lineStart = breakResult.lineStart;
      final lineEnd = lineIndex + 1 < layout.length
          ? layout[lineIndex + 1].lineStart
          : text.length;
      final lineText = text.substring(lineStart, lineEnd);

      // 行内逐字数据优先复用外层的（外层 widths 已被标点挤压改写）：
      // 重新测量会丢掉挤压结果，列宽仍是原始字宽，标点空档因此不会收窄
      // —— 挤压就只剩字形内移，等于没生效。
      //
      // 外层按码点切分，只有不含代理对（emoji 等）时下标才与 text 一致，
      // 所以长度不等时回退为重新测量，保证不越界、不错位。
      final canSlice =
          paraWords.length == text.length && paraWidths.length == text.length;
      final words = canSlice
          ? paraWords.sublist(lineStart, lineEnd)
          : _splitWords(lineText);
      final widths = canSlice
          ? paraWidths.sublist(lineStart, lineEnd)
          : _measureWidthsWith(lineText, effectiveMeasure);

      // 行尾标点挤压（对应上游 Line 1223-1229）：只压**非末行** ——
      // 末行的行尾就是段尾，压了只会让右边界无故缩进。
      // 必须在 desiredWidth 之前：挤压会就地改写字宽，行宽要按挤压后的算。
      if (compressor != null &&
          ReadBookConfig().punctuationCompress.compressLineEnd &&
          lineIndex + 1 < layout.length) {
        compressor.compressLineEnd(words, widths, lineStart);
      }

      final desiredWidth = widths.fold(0.0, (sum, w) => sum + w);

      // 挤压过的列窄于字宽，须记下每个字的绘制偏移并退回逐列绘制
      // （对应上游 Line 1230-1234）
      final drawOffsets = compressor?.lineDrawOffsets(words, lineStart);
      if (drawOffsets != null) {
        textLine.compressedPunctuation = true;
      }

      // 根据行类型添加字符到行（对应原项目 Line 548-596）
      if (lineIndex == 0 && layout.length > 1 && !isTitle) {
        // 第一行 非标题（对应原项目 Line 549-556）
        textLine.text = lineText;
        _addCharsToLineFirst(
          book: book,
          absStartX: absStartX,
          textLine: textLine,
          words: words,
          desiredWidth: desiredWidth,
          widths: widths,
          srcList: srcList,
          drawOffsets: drawOffsets,
          hangingWidth: hangingWidth,
        );
      } else if (lineIndex == layout.length - 1) {
        // 最后一行（对应原项目 Line 558-574）
        textLine.text = lineText;

        // 标题 x 轴：右对齐 > 居中 > 左对齐（对应上游 isRightTitle/isMiddleTitle）
        final startX = _titleStartX(
          isTitle: isTitle,
          desiredWidth: desiredWidth,
          emptyContent: emptyContent,
          isVolumeTitle: isVolumeTitle,
        );

        _addCharsToLineNatural(
          book: book,
          absStartX: absStartX,
          textLine: textLine,
          words: words,
          startX: startX,
          hasIndent: !isTitle && lineIndex == 0,
          widths: widths,
          srcList: srcList,
          drawOffsets: drawOffsets,
          // 只有段落首行悬挂（单行段落也走这条分支）
          hangingWidth: lineIndex == 0 ? hangingWidth : 0.0,
        );
      } else {
        // 中间行（对应原项目 Line 576-595）
        if (isTitle &&
            (ReadBookConfig().isMiddleTitle ||
                ReadBookConfig().isRightTitle ||
                emptyContent ||
                isVolumeTitle)) {
          final startX = _titleStartX(
            isTitle: isTitle,
            desiredWidth: desiredWidth,
            emptyContent: emptyContent,
            isVolumeTitle: isVolumeTitle,
          );
          _addCharsToLineNatural(
            book: book,
            absStartX: absStartX,
            textLine: textLine,
            words: words,
            startX: startX,
            hasIndent: false,
            widths: widths,
            srcList: srcList,
            drawOffsets: drawOffsets,
          );
        } else {
          // 中间行两端对齐
          textLine.text = lineText;
          _addCharsToLineMiddle(
            book: book,
            absStartX: absStartX,
            textLine: textLine,
            words: words,
            desiredWidth: desiredWidth,
            startX: 0.0,
            widths: widths,
            srcList: srcList,
            drawOffsets: drawOffsets,
          );
        }
      }

      // 双页模式：判断是否为左列（对应原项目 Line 597-599）
      if (doublePage) {
        textLine.isLeftLine = absStartX < viewWidth ~/ 2;
      }

      // 只有**命中了带下划线高亮**的行才需要预留行高（对应上游 PaddingSpan
      // 只挂在命中范围上）。此前给每一行都加，导致整章行距变大、分页随之剧变
      // —— 表现为「开了波浪线规则后底部内容跑到下一页」。
      final lineReserve = _underlineReserveForLine(
        lineText,
        textLine.isTitle,
        matchRules,
      );

      // 计算行位置（对应原项目 Line 600）
      _calcTextLinePosition(textPages, textLine, stringBuilder.length);

      // 添加到字符串缓冲区（对应原项目 Line 601）
      stringBuilder.write(lineText);

      // 设置行的上下位置（对应原项目 Line 602）
      textLine.upTopBottom(durY, effectiveTextHeight, effectiveFontMetrics);

      // 添加到页面（对应原项目 Line 603-604）
      final textPage = textPages.last;
      textPage.addLine(textLine);

      // 加上下划线的预留高度：既撑开了行间距，也让页面断行判定留出空间，
      // 否则最后一行仍会被裁（线画在行盒边界上，一半在盒外）
      //
      // 标题行用 titleLineSpacingFactor（默认 1.0），正文与章节编号行用
      // lineSpacingExtra（默认 1.2）——对应原项目 TextChapterLayout 的
      // `val lineSpacing = if (isTitle && !isTitleNumber) titleLineSpacingExtra
      //  else lineSpacingExtra`。
      durY += effectiveTextHeight * effectiveLineSpacing + lineReserve;

      if (textPage.height < durY) {
        textPage.height = durY;
      }
    }

    durY += effectiveTextHeight * paragraphSpacing / 10.0;

    return (absStartX, durY);
  }

  /// 计算文本行位置（对应原项目 Line 614-634）
  static void _calcTextLinePosition(
    List<TextPage> textPages,
    TextLine textLine,
    int sbLength,
  ) {
    // 查找上一段的最后一行
    TextLine? lastLine;

    for (var i = textPages.length - 1; i >= 0; i--) {
      final page = textPages[i];
      for (var j = page.lines.length - 1; j >= 0; j--) {
        final line = page.lines[j];
        if (line.paragraphNum > 0) {
          lastLine = line;
          break;
        }
      }
      if (lastLine != null) break;
    }

    final paragraphNum = lastLine == null
        ? 1
        : lastLine.isParagraphEnd
        ? lastLine.paragraphNum + 1
        : lastLine.paragraphNum;

    textLine.paragraphNum = paragraphNum;

    // 计算章节位置
    final prevPageLastLine = textPages.length > 1
        ? textPages[textPages.length - 2].lines.lastOrNull
        : null;

    textLine.chapterPosition =
        (prevPageLastLine?.chapterPosition ?? 0) +
        (prevPageLastLine?.charSize ?? 0) +
        (prevPageLastLine?.isParagraphEnd == true ? 1 : 0) +
        sbLength;

    textLine.pagePosition = sbLength;
  }

  /// 分割文本为单词列表
  static List<String> _splitWords(String text) {
    final result = <String>[];
    final runes = text.runes;
    for (final rune in runes) {
      result.add(String.fromCharCode(rune));
    }
    return result;
  }

  static List<double> _measureWidthsWith(String text, TextMeasure? measure) {
    if (measure == null) {
      return List.filled(text.length, contentPaintTextHeight);
    }
    final result = measure.measureTextSplit(text);
    return result.second;
  }

  /// 排版图片（对应原项目 Line 345-463）
  static Future<(int, double)> _setTypeImage({
    required Book book,
    required String src,
    required int x,
    required double y,
    required List<TextPage> textPages,
    required double textHeight,
    required StringBuffer stringBuilder,
    required String? imageStyle,
  }) async {
    var absStartX = x;
    var durY = y;

    // 获取图片尺寸（对应原项目 Line 357）
    final rawSize = await ImageProviderManager.getImageSize(book, src, null);
    // 取不到尺寸（下载失败/解码失败）时用占位尺寸，不要整张跳过：
    // 上游这里画的是错误占位图，图仍在版面上；直接跳过会让
    // 「图集」类书源只剩几行文字（实测现象）。
    final size = (rawSize.width <= 0 || rawSize.height <= 0)
        ? Size(visibleWidth.toDouble(), visibleWidth * 0.75)
        : rawSize;

    if (size.width > 0 && size.height > 0) {
      // 检查是否需要换页（对应原项目 Line 359-368）
      if (durY > visibleHeight) {
        final textPage = textPages.last;
        if (textPage.height < durY) {
          textPage.height = durY;
        }
        textPage.text = stringBuilder.toString().isEmpty
            ? AppI18n.t('no_text_in_page')
            : stringBuilder.toString();
        stringBuilder.clear();
        textPages.add(TextPage());
        durY = 0.0;
      }

      var height = size.height;
      var width = size.width;

      // 根据图片样式处理（对应原项目 Line 371-443）
      final style = imageStyle?.toUpperCase();
      if (style == Book.imgStyleFull) {
        // 全屏模式：宽度填满可见区域
        width = visibleWidth.toDouble();
        height = size.height * visibleWidth / size.width;
      } else if (style == Book.imgStyleSingle) {
        // 单页模式：宽度填满可见区域，高度不超过可见高度
        width = visibleWidth.toDouble();
        height = size.height * visibleWidth / size.width;
        if (height > visibleHeight) {
          width = width * visibleHeight / height;
          height = visibleHeight.toDouble();
        }

        // 如果当前有内容，需要换页（对应原项目 Line 384-404）
        if (durY > 0) {
          final textPage = textPages.last;
          if (doublePage && absStartX < viewWidth / 2) {
            // 双页模式：左列结束
            textPage.leftLineSize = textPage.lines.length;
            absStartX = viewWidth ~/ 2 + paddingLeft + columnOffset;
          } else {
            // 当前页面结束
            if (textPage.leftLineSize == 0) {
              textPage.leftLineSize = textPage.lines.length;
            }
            textPage.text = stringBuilder.toString().isEmpty
                ? AppI18n.t('no_text_in_page')
                : stringBuilder.toString();
            stringBuilder.clear();
            textPages.add(TextPage());
          }
          if (textPage.height < durY) {
            textPage.height = durY;
          }
          durY = 0.0;
        }

        // 图片竖直方向居中（对应原项目 Line 406-410）
        if (height < visibleHeight) {
          final adjustHeight = (visibleHeight - height) / 2;
          durY = adjustHeight;
        }
      } else {
        // 默认模式：自适应大小
        if (size.width > visibleWidth) {
          height = size.height * visibleWidth / size.width;
          width = visibleWidth.toDouble();
        }
        if (height > visibleHeight) {
          width = width * visibleHeight / height;
          height = visibleHeight.toDouble();
        }

        // 检查是否需要换页（对应原项目 Line 422-442）
        if (durY + height > visibleHeight) {
          final textPage = textPages.last;
          if (doublePage && absStartX < viewWidth / 2) {
            // 双页模式：左列结束
            textPage.leftLineSize = textPage.lines.length;
            absStartX = viewWidth ~/ 2 + paddingLeft + columnOffset;
          } else {
            // 当前页面结束
            if (textPage.leftLineSize == 0) {
              textPage.leftLineSize = textPage.lines.length;
            }
            textPage.text = stringBuilder.toString().isEmpty
                ? AppI18n.t('no_text_in_page')
                : stringBuilder.toString();
            stringBuilder.clear();
            textPages.add(TextPage());
          }
          if (textPage.height < durY) {
            textPage.height = durY;
          }
          durY = 0.0;
        }
      }

      // 创建图片行（对应原项目 Line 445-460）
      final textLine = TextLine(isImage: true);
      textLine.lineTop = durY + paddingTop;
      durY += height;
      textLine.lineBottom = durY + paddingTop;

      // 计算图片水平位置（对应原项目 Line 449-454）
      final (start, end) = visibleWidth > width
          ? ((visibleWidth - width) / 2, (visibleWidth - width) / 2 + width)
          : (0.0, width);

      textLine.addColumn(
        ImageColumn(
          start: x.toDouble() + start,
          end: x.toDouble() + end,
          imageUrl: src,
        ),
      );

      _calcTextLinePosition(textPages, textLine, stringBuilder.length);
      stringBuilder.write(' '); // 确保翻页时索引计算正确
      textPages.last.addLine(textLine);
    }

    return (absStartX, durY + textHeight * paragraphSpacing / 10);
  }

  /// 标题起始 x：右对齐 > 居中 > 左对齐
  /// 空内容/卷标题沿用原项目的居中规则，不受 titleMode 影响。
  static double _titleStartX({
    required bool isTitle,
    required double desiredWidth,
    required bool emptyContent,
    required bool isVolumeTitle,
  }) {
    if (!isTitle) return 0.0;
    if (ReadBookConfig().isRightTitle && !emptyContent && !isVolumeTitle) {
      return (visibleWidth - desiredWidth).clamp(0.0, visibleWidth).toDouble();
    }
    if (ReadBookConfig().isMiddleTitle || emptyContent || isVolumeTitle) {
      return (visibleWidth - desiredWidth) / 2;
    }
    return 0.0;
  }

  /// 自然排列（对应原项目 Line 742-765）
  static void _addCharsToLineNatural({
    required Book book,
    required int absStartX,
    required TextLine textLine,
    required List<String> words,
    required double startX,
    required bool hasIndent,
    required List<double> widths,
    List<String>? srcList,

    /// 标点挤压后每个字的绘制偏移，与 words 同下标（对应原项目 drawOffsets）
    List<double>? drawOffsets,

    /// 段首标点悬挂宽度：大于 0 时缩进后的首个标点挂进缩进内
    double hangingWidth = 0.0,
  }) {
    final indentLength = ReadBookConfig().paragraphIndent.length;
    var x = startX;
    // 对应原项目 TextChapterLayout.addCharsToLineNatural Line 683
    // fastDrawTextLine 使用 textLine.startX 定位整行文本，未设置时默认 0.0
    // 会导致双页模式右页文本绘制在左页边缘，右侧页空白
    textLine.startX = absStartX.toDouble() + startX;

    // 段首标点悬挂：缩进后的首个标点画进缩进区，正文首字因此与其他段落对齐
    final hanging =
        hasIndent && hangingWidth > 0.0 && words.length > indentLength;
    var hangingStart = double.infinity;
    if (hanging) {
      var indentEnd = startX;
      for (var i = 0; i < indentLength && i < widths.length; i++) {
        indentEnd += widths[i];
      }
      // 自然排列按逐字测量的宽度排布，悬挂宽度取本行的列宽
      hangingStart = indentEnd - widths[indentLength];
    }

    for (var index = 0; index < words.length; index++) {
      final char = words[index];
      final cw = widths[index];
      final x1 = x + cw;

      if (hanging && index == indentLength) {
        // 悬挂列占 [hangingStart, x)，且不推进 x ——
        // 正文首字仍从缩进结束处起排，于是与其他段落对齐
        textLine.hangingPunctuation = true;
        _addCharToLine(
          book: book,
          absStartX: absStartX,
          textLine: textLine,
          char: char,
          xStart: hangingStart,
          xEnd: x,
          isLineEnd: index + 1 == words.length,
          srcList: srcList,
          drawOffset: drawOffsets?[index] ?? 0.0,
        );
        continue;
      }

      // 缩进列被悬挂标点覆盖的部分同步收缩，避免点击区域重叠
      final isIndent = hasIndent && index < indentLength;
      _addCharToLine(
        book: book,
        absStartX: absStartX,
        textLine: textLine,
        char: char,
        xStart: isIndent ? math.min(x, hangingStart) : x,
        xEnd: isIndent ? math.min(x1, hangingStart) : x1,
        isLineEnd: index + 1 == words.length,
        srcList: srcList,
        drawOffset: drawOffsets?[index] ?? 0.0,
      );

      x = x1;

      if (hasIndent && index == indentLength - 1) {
        // 悬挂标点是正文的一部分，下划线要盖住它
        textLine.indentWidth = hanging ? hangingStart : x;
      }
    }

    // 超出边界处理
    _exceed(absStartX, textLine, words);
  }

  /// 有缩进，两端对齐（对应原项目 Line 639-678）
  static void _addCharsToLineFirst({
    required Book book,
    required int absStartX,
    required TextLine textLine,
    required List<String> words,
    required double desiredWidth,
    required List<double> widths,
    List<String>? srcList,

    /// 标点挤压后每个字的绘制偏移，与 words 同下标（对应原项目 drawOffsets）
    List<double>? drawOffsets,

    /// 段首标点悬挂宽度：大于 0 时缩进后的首个标点挂进缩进内
    double hangingWidth = 0.0,
  }) {
    var x = 0.0;

    if (!ReadBookConfig().textFullJustify) {
      // 如果未启用全文本两端对齐，则使用自然排列
      _addCharsToLineNatural(
        book: book,
        absStartX: absStartX,
        textLine: textLine,
        words: words,
        startX: x,
        hasIndent: true,
        widths: widths,
        srcList: srcList,
        drawOffsets: drawOffsets,
        hangingWidth: hangingWidth,
      );
      return;
    }

    final bodyIndent = ReadBookConfig().paragraphIndent;
    final indentLength = bodyIndent.length;

    // 段首标点悬挂（对应上游 LineColumnLayout.justifiedFirst）
    //
    // 悬挂标点画在缩进结束位置往前推一个悬挂宽度处，正文首字仍从缩进
    // 结束处起排，于是与其他段落的首字对齐。
    final hanging = hangingWidth > 0.0 && words.length > indentLength;
    var hangingStart = double.infinity;
    if (hanging) {
      var indentEnd = 0.0;
      for (var i = 0; i < indentLength; i++) {
        indentEnd += indentCharWidth;
      }
      hangingStart = indentEnd - hangingWidth;
    }

    // 添加缩进字符（对应原项目 Line 658-669）
    for (var i = 0; i < indentLength; i++) {
      final x1 = x + indentCharWidth;
      textLine.addColumn(
        TextColumn(
          charData: indentChar,
          // 缩进列被悬挂标点覆盖的部分同步收缩，避免点击区域重叠
          start: absStartX.toDouble() + math.min(x, hangingStart),
          end: absStartX.toDouble() + math.min(x1, hangingStart),
        ),
      );
      x = x1;
    }
    // 悬挂标点是正文的一部分，下划线要盖住它
    textLine.indentWidth = hanging ? hangingStart : x;
    // 对应原项目 TextChapterLayout.addCharsToLineFirst Line 593
    // fastDrawTextLine 使用 indentSize 跳过缩进字符，避免缩进字符被重复绘制
    // 未设置时默认 0，会导致整段文本（含缩进）绘制在 startX 位置，与缩进列重叠
    textLine.indentSize = indentLength;

    var wordStart = indentLength;
    if (hanging) {
      // 段首标点悬挂到缩进内，正文首字与其他段落对齐
      textLine.hangingPunctuation = true;
      _addCharToLine(
        book: book,
        absStartX: absStartX,
        textLine: textLine,
        char: words[wordStart],
        xStart: hangingStart,
        xEnd: x,
        isLineEnd: wordStart + 1 == words.length,
        srcList: srcList,
        drawOffset: drawOffsets?[wordStart] ?? 0.0,
      );
      wordStart++;
    }

    // 处理剩余文本（对应原项目 Line 670-677）
    if (words.length > wordStart) {
      final text1 = words.sublist(wordStart);
      final textWidths1 = widths.sublist(wordStart);
      // words/widths 都跳过了缩进与悬挂标点，drawOffsets 必须同步跳过，
      // 否则 Middle 里的 drawOffsets[index] 与 text1[index] 错位。
      final textDrawOffsets1 = drawOffsets?.sublist(wordStart);
      _addCharsToLineMiddle(
        book: book,
        absStartX: absStartX,
        textLine: textLine,
        words: text1,
        // 悬挂标点不再占用行内宽度
        desiredWidth: desiredWidth - hangingWidth,
        startX: x,
        widths: textWidths1,
        srcList: srcList,
        drawOffsets: textDrawOffsets1,
      );
    }
  }

  /// 无缩进，两端对齐（对应原项目 Line 683-737）
  static void _addCharsToLineMiddle({
    required Book book,
    required int absStartX,
    required TextLine textLine,
    required List<String> words,
    required double desiredWidth,
    required double startX,
    required List<double> widths,
    List<String>? srcList,

    /// 标点挤压后每个字的绘制偏移，与 words 同下标（对应原项目 drawOffsets）
    List<double>? drawOffsets,
  }) {
    if (!ReadBookConfig().textFullJustify) {
      // 如果未启用全文本两端对齐，则使用自然排列
      _addCharsToLineNatural(
        book: book,
        absStartX: absStartX,
        textLine: textLine,
        words: words,
        startX: startX,
        hasIndent: false,
        widths: widths,
        srcList: srcList,
        drawOffsets: drawOffsets,
      );
      return;
    }

    final residualWidth = visibleWidth.toDouble() - desiredWidth;
    final spaceSize = words.where((w) => w == " ").length;
    // 对应原项目 TextChapterLayout.addCharsToLineMiddle Line 629
    // fastDrawTextLine 使用 textLine.startX 定位整行文本，未设置时默认 0.0
    // 会导致双页模式右页文本绘制在左页边缘，右侧页空白
    textLine.startX = absStartX.toDouble() + startX;

    if (spaceSize > 1) {
      // 有空格的情况：均匀分配剩余宽度到空格
      final d = residualWidth / spaceSize;
      // 对应原项目 TextChapterLayout.addCharsToLineMiddle Line 632
      // fastDrawTextLine 中通过 TextStyle.wordSpacing 应用到整行文本绘制
      // 未设置时双页模式两端对齐文本的字间距会与列位置不匹配
      textLine.wordSpacing = d;
      var x = startX;

      for (var index = 0; index < words.length; index++) {
        final char = words[index];
        final cw = widths[index];
        final x1 = char == " "
            ? (index != words.length - 1 ? (x + cw + d) : (x + cw))
            : (x + cw);

        _addCharToLine(
          book: book,
          absStartX: absStartX,
          textLine: textLine,
          char: char,
          xStart: x,
          xEnd: x1,
          isLineEnd: index + 1 == words.length,
          srcList: srcList,
          drawOffset: drawOffsets?[index] ?? 0.0,
        );

        x = x1;
      }
    } else {
      // 无空格或只有一个空格：均匀分配到所有字符间隙
      final gapCount = words.length - 1;
      // 对应原项目 TextChapterLayout.addCharsToLineMiddle Line 650
      // 防止除零：单字符行 gapCount 为 0
      final d = gapCount > 0 ? residualWidth / gapCount : 0.0;
      // 对应原项目 TextChapterLayout.addCharsToLineMiddle Line 651-652
      // fastDrawTextLine 中 letterSpacing 会引入额外字间距，需通过 offsetX 补偿
      // extraLetterSpacing 用于 fastDrawTextLine 的 TextStyle.letterSpacing
      textLine.extraLetterSpacingOffsetX = -d / 2;
      final textSize = textLine.isTitle
          ? ChapterProvider.titlePaint?.text?.style?.fontSize ?? 16.0
          : ChapterProvider.contentPaint?.text?.style?.fontSize ?? 16.0;
      textLine.extraLetterSpacing = textSize > 0 ? d / textSize : 0.0;
      var x = startX;

      for (var index = 0; index < words.length; index++) {
        final char = words[index];
        final cw = widths[index];
        final x1 = index != words.length - 1 ? (x + cw + d) : (x + cw);

        _addCharToLine(
          book: book,
          absStartX: absStartX,
          textLine: textLine,
          char: char,
          xStart: x,
          xEnd: x1,
          isLineEnd: index + 1 == words.length,
          srcList: srcList,
          drawOffset: drawOffsets?[index] ?? 0.0,
        );

        x = x1;
      }
    }

    // 超出边界处理
    _exceed(absStartX, textLine, words);
  }

  /// 添加字符到行（对应原项目 Line 770-808）
  ///
  /// 如果 srcList 不为空且字符为 srcReplaceChar，则创建 ImageColumn
  static void _addCharToLine({
    required Book book,
    required int absStartX,
    required TextLine textLine,
    required String char,
    required double xStart,
    required double xEnd,
    required bool isLineEnd,
    List<String>? srcList,

    /// 标点挤压后字形在列内的绘制偏移（对应原项目 drawOffsets[index]）
    double drawOffset = 0.0,
  }) {
    BaseColumn column;

    if (srcList != null && srcList.isNotEmpty && char == srcReplaceChar) {
      // 从列表中取出第一个 URL，创建 ImageColumn
      final src = srcList.removeAt(0);

      // 注意：Flutter 的图片缓存在渲染阶段进行（ImageColumn.imageUrl）
      // 不需要在排版阶段调用 cacheImage（与原项目实现方式不同，但功能一致）

      column = ImageColumn(
        start: absStartX.toDouble() + xStart,
        end: absStartX.toDouble() + xEnd,
        imageUrl: src,
      );
    } else if (isLineEnd && char == reviewChar) {
      // 创建评论按钮列（对应原项目 Line 791-796）
      // 注意：原项目也是硬编码 count = 100，评论功能尚未完全实现
      // 未来扩展：需要从 BookChapterReviewDao 获取实际评论数量
      column = ReviewColumn(
        start: absStartX.toDouble() + xStart,
        end: absStartX.toDouble() + xEnd,
        count: 100, // 硬编码占位符，原项目也是如此
      );
    } else {
      // 普通文本字符
      column = TextColumn(
        start: absStartX.toDouble() + xStart,
        end: absStartX.toDouble() + xEnd,
        charData: char,
        drawOffset: drawOffset,
      );
    }

    textLine.addColumn(column);
  }

  /// 使用 TextPainter 进行文本断行（对应原项目 StaticLayout）
  ///
  /// 当 useZhLayout 为 false 时，使用 Flutter 的 TextPainter 进行标准断行
  static List<BreakResult> _layoutWithTextPainter(
    String text,
    double lineWidth,
    TextPainter painter, {

    /// 逐字宽度（标点挤压后就地改写过）
    ///
    /// 列排布按它排字，行宽也必须按它累加，否则两端对齐的间隙
    /// （visibleWidth - desiredWidth）按未挤压宽度算，行尾会对不齐。
    List<double>? widths,
  }) {
    // 注：段首标点悬挂不再走这里——TextPainter 不接受自定义字宽，悬挂与挤压
    // 已统一改由 WidthLayout 逐字累加断行（见 needsCustomWidths），
    // 因此这条路径只在不需要自定义字宽时使用。
    return _lineBreaksOf(text, lineWidth, painter, 0, widths);
  }

  /// 用 TextPainter 按 [maxWidth] 断行
  ///
  /// [offsetBase] 用于把行下标映射回原文（切分剩余文本后重排时非 0）。
  static List<BreakResult> _lineBreaksOf(
    String text,
    double maxWidth,
    TextPainter painter,
    int offsetBase,
    List<double>? widths,
  ) {
    final results = <BreakResult>[];

    final textStyle = painter.text?.style;
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout(maxWidth: maxWidth);

    final lineCount = textPainter.computeLineMetrics().length;
    if (lineCount == 0) return results;

    // 使用 getLineBoundary 获取每行的精确字符范围
    var currentOffset = 0;
    for (var lineIndex = 0; lineIndex < lineCount; lineIndex++) {
      final boundary = textPainter.getLineBoundary(
        TextPosition(offset: currentOffset),
      );
      final lineStart = boundary.start;
      final lineEnd = boundary.end;

      final lineText = text.substring(lineStart, lineEnd);
      double lineW;
      if (widths != null && lineEnd <= widths.length) {
        // 按（挤压后的）逐字宽度累加，与列排布所用的宽度保持一致；
        // 否则两端对齐的间隙按未挤压宽度算，行尾会对不齐。
        lineW = 0.0;
        for (var i = lineStart; i < lineEnd; i++) {
          lineW += widths[i];
        }
      } else {
        lineW = lineText.isNotEmpty
            ? (textMeasure?.measureText(lineText) ?? 0.0)
            : 0.0;
      }

      results.add(
        BreakResult(
          // 切分剩余文本后重排时，行下标要映射回原文
          lineStart: offsetBase + lineStart,
          lineWidth: lineW,
          breakCharCount: 0,
          offset: 0.0,
        ),
      );

      currentOffset = lineEnd;
      if (currentOffset >= text.length) break;
    }

    return results;
  }

  /// 超出边界处理（对应原项目 TextChapterLayout.exceed Line 743-768）
  static void _exceed(int absStartX, TextLine textLine, List<String> words) {
    var size = words.length;
    // 对应原项目 Line 745: 少于 2 个字符无法压缩
    if (size < 2) return;
    final visibleEnd = absStartX.toDouble() + visibleWidth.toDouble();
    final columns = textLine.columns;
    var offset = 0;
    // 对应原项目 Line 749-755: 末尾为空格时不参与压缩，使用倒数第二个列作为终点
    final endColumn = words.last == ' '
        ? (() {
            size--;
            offset++;
            return columns[columns.length - 2];
          })()
        : columns.last;
    final endX = endColumn.end.round();
    if (endX > visibleEnd) {
      // 对应原项目 Line 758: 设置 exceed 标志，checkFastDraw 据此禁用 fastDrawTextLine
      // 未设置时 fastDrawTextLine 会使用未压缩的 startX 绘制，导致文本超出可见区域
      textLine.exceed = true;
      final cc = (endX - visibleEnd) / size;
      for (var i = 0; i < size; i++) {
        final column = textLine.getColumnReverseAt(i, offset: offset);
        final py = cc * (size - i);
        column.start -= py;
        column.end -= py;
      }
    }
  }
}
