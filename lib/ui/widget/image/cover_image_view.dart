/// 封面图片视图 - 对应原 Android 项目的 CoverImageView.kt (255行)
///
/// 功能：
/// - 显示书籍封面（网络/本地文件/资产）
/// - 5:7 宽高比（对应原项目 onMeasure: height = width * 7 / 5）
/// - 10f 圆角（对应原项目 filletPath）
/// - 默认封面占位图（使用 BookCover.defaultDrawable）
/// - 加载失败时显示默认封面并绘制书名/作者（drawNameAuthor）
/// - AppConfig.useDefaultCover 为 true 时强制使用默认封面（含书名/作者绘制）
library;

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:legava/constants/app_pattern.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/image_loader.dart'; // RustNetworkImageProvider
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/models/book_cover.dart';
import 'package:legava/utils/network_utils.dart';
import 'package:legava/utils/font_loader_service.dart';

import 'cover_text_style.dart';
import 'cover_load_policy.dart';

/// 封面图片视图组件
///
/// 对齐原项目 CoverImageView.kt：
/// - [load] 方法对应 load(path, name, author, loadOnlyWifi, sourceOrigin)
/// - [_defaultCover] 跟踪当前是否显示默认封面
/// - 当显示默认封面且 BookCover.drawBookName 为 true 时，调用 drawNameAuthor 绘制书名/作者
class CoverImageView extends StatefulWidget {
  /// 封面路径（网络 URL / 本地文件路径 / 资产路径）
  final String? imageUrl;

  /// 书名（用于默认封面绘制，对应原项目 name 字段）
  final String? name;

  /// 作者（用于默认封面绘制，对应原项目 author 字段）
  final String? author;

  /// 是否仅在 WiFi 下加载（对应原项目 loadOnlyWifi 参数）
  final bool loadOnlyWifi;

  /// 来源 URL，用作 Referer 请求头（对应原项目 sourceOrigin 参数）
  final String? sourceOrigin;

  /// 宽度（对应原项目 layoutParams.width）
  final double? width;

  /// 高度（对应原项目 layoutParams.height）
  /// 不指定时按 5:7 宽高比从 width 计算
  final double? height;

  /// 填充模式
  final BoxFit fit;

  /// 圆角半径（对应原项目 filletPath 的 10f）
  final double radius;

  const CoverImageView({
    super.key,
    this.imageUrl,
    this.name,
    this.author,
    this.loadOnlyWifi = false,
    this.sourceOrigin,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 10,
  });

  @override
  State<CoverImageView> createState() => CoverImageViewState();
}

/// 公开 State 类，允许外部通过 GlobalKey 调用 [reload] 方法（功能增强）
class CoverImageViewState extends State<CoverImageView> {
  /// 当前是否显示默认封面（对应原项目 defaultCover 字段）
  bool _defaultCover = true;

  /// 清理后的书名（去除标点，对应原项目 name?.replace(AppPattern.bdRegex, "")?.trim()）
  String? _name;

  /// 清理后的作者
  String? _author;

  /// 图片流监听器（用于跟踪加载成功/失败）
  ImageStream? _imageStream;
  ImageStreamListener? _imageStreamListener;

  /// 加载失败后的重试计时器
  Timer? _retryTimer;

  /// 已重试次数
  int _retryCount = 0;

  /// 最多重试次数
  ///
  /// 图片下载走**串行**的 SyncHttpWorker，漫画阅读器渲染大图时会把它占满，
  /// 封面请求只能排队。退避总时长约 15 秒，足够等队列排空。
  static const int _maxRetry = 5;

  @override
  void initState() {
    super.initState();
    _applyWidgetData();
    unawaited(_ensureCoverFont());
    // 延迟到首帧回调中解析图片：_resolveImage 内调用
    // createLocalImageConfiguration(context) 会访问 MediaQuery（inherited widget），
    // initState 中 context 尚未与 InheritedWidget 关联，直接调用会抛
    // "dependOnInheritedWidgetOfExactType<MediaQuery>() called before initState completed"
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resolveImage();
    });
  }

  /// 预加载自定义封面字体（异步），完成后重建 painter。
  /// 配置页选择字体时会先 loadFont 再 notifyChanged，因此这里的
  /// getFontFamily 同步取值在切换后总能命中缓存。
  Future<void> _ensureCoverFont() async {
    final path = AppConfig.instance.coverFont;
    if (path.isEmpty) return;
    final family = await FontLoaderService().loadFont(path);
    if (family != null && mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant CoverImageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.name != widget.name ||
        oldWidget.author != widget.author ||
        oldWidget.loadOnlyWifi != widget.loadOnlyWifi ||
        oldWidget.sourceOrigin != widget.sourceOrigin) {
      _removeImageListener();
      _applyWidgetData();
      _resolveImage();
    }
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    _removeImageListener();
    super.dispose();
  }

  /// 应用 widget 数据（对应原项目 load() 方法前半部分：设置 name/author/defaultCover）
  void _applyWidgetData() {
    // 对应上游 normalizeCoverText(value, keepPunctuation)：
    // 默认去掉所有标点（`\p{P}`），打开「保留标点」后按原样绘制
    final keepPunctuation = AppConfig.instance.coverKeepPunctuation;
    _name = keepPunctuation
        ? widget.name?.trim()
        : widget.name?.replaceAll(AppPattern.bdRegex, '').trim();
    _author = keepPunctuation
        ? widget.author?.trim()
        : widget.author?.replaceAll(AppPattern.bdRegex, '').trim();
    _defaultCover = true;
    _retryCount = 0;
    _retryTimer?.cancel();
  }

  /// 重新加载封面（功能增强：供外部通过 GlobalKey 调用）
  ///
  /// 用途：书籍详情页点击刷新按钮时，强制重新加载封面。
  /// - 清除图片缓存（网络图片重新下载，本地图片重新读取）
  /// - 重新应用 name/author（本地书籍重新绘制封面文字）
  /// - 重置 _defaultCover 并重新解析图片
  Future<void> reload() async {
    _removeImageListener();
    // 清除图片缓存，确保网络图片重新下载、本地图片重新读取
    final path = widget.imageUrl;
    if (path != null && path.isNotEmpty) {
      if (path.startsWith('http://') || path.startsWith('https://')) {
        await RustNetworkImageProvider(
          path,
          headers: widget.sourceOrigin != null
              ? {'Referer': widget.sourceOrigin!}
              : null,
        ).evict();
      } else {
        // 本地/资产图片：清除 PaintingBinding 缓存
        final provider = _getImageProvider(path, widget.sourceOrigin);
        await provider.evict();
      }
    }
    if (!mounted) return;
    setState(() {
      _applyWidgetData();
      _resolveImage();
    });
  }

  /// 解析图片，跟踪加载成功/失败状态
  ///
  /// 对应原项目 load() 方法后半部分：
  /// - AppConfig.useDefaultCover 为 true 时不解析（直接显示默认封面）
  /// - 路径为空时不解析
  /// - loadOnlyWifi 且非 WiFi 时不解析
  /// - 否则解析图片，成功时 _defaultCover = false，失败时 _defaultCover = true
  void _resolveImage() {
    if (AppConfig.instance.useDefaultCover) return;
    final path = widget.imageUrl;
    if (path == null || path.isEmpty) return;
    if (!shouldLoadCoverImage(
      widgetOnlyWifi: widget.loadOnlyWifi,
      configOnlyWifi: AppConfig.instance.loadCoverOnlyWifi,
      isWifi: NetworkUtils.isWifiConnectSync,
    )) {
      return;
    }

    final provider = _getImageProvider(path, widget.sourceOrigin);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    _imageStream = stream;
    _imageStreamListener = ImageStreamListener(
      (info, synchronousCall) {
        _retryCount = 0;
        if (mounted && _defaultCover) {
          setState(() => _defaultCover = false);
        }
      },
      onError: (exception, stackTrace) {
        if (mounted && !_defaultCover) {
          setState(() => _defaultCover = true);
        }
        // Flutter 的 ImageCache 会把**失败**也缓存下来：同一 URL 之后直接复用
        // 这个错误、不再发请求，表现就是「封面失败一次就再也不出现」。
        // 图片下载走串行 worker，漫画阅读器渲染大图时会把它占满，
        // 封面请求排队超时——退出阅读后本应恢复，却卡在这个错误缓存上。
        // 这里清掉缓存条目并延迟重试。
        _scheduleRetry();
      },
    );
    stream.addListener(_imageStreamListener!);
  }

  /// 清掉失败的图片缓存并延迟重试
  ///
  /// 退避间隔：0.8s / 1.6s / 2.4s / 4s / 6s（合计约 15 秒），最多 [_maxRetry] 次。
  /// 退出阅读页后串行 HTTP worker 里可能还压着几张漫画大图，等它们排空即可恢复。
  void _scheduleRetry() {
    if (!mounted) return;
    if (_retryCount >= _maxRetry) return;
    _retryCount++;
    const delaysMs = [800, 1600, 2400, 4000, 6000];
    final delay = Duration(
      milliseconds: delaysMs[(_retryCount - 1).clamp(0, delaysMs.length - 1)],
    );
    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () async {
      if (!mounted) return;
      final path = widget.imageUrl;
      if (path == null || path.isEmpty) return;
      try {
        await _getImageProvider(path, widget.sourceOrigin).evict();
      } catch (_) {
        // 清缓存失败也照样重试
      }
      if (!mounted) return;
      _removeImageListener();
      _resolveImage();
    });
  }

  void _removeImageListener() {
    if (_imageStream != null && _imageStreamListener != null) {
      _imageStream!.removeListener(_imageStreamListener!);
    }
    _imageStream = null;
    _imageStreamListener = null;
  }

  /// 获取图片 ImageProvider（对应原项目 ImageLoader.load(context, path) 自动识别路径类型）
  ImageProvider _getImageProvider(String path, String? sourceOrigin) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      // 与本地封面一样限制解码尺寸；网络封面之前按原图解码（常见 800×1200），
      // 十几张就能把 ImageCache 挤爆，滚动回去要反复重解码。
      // UA / Referer 的兜底在 RustNetworkImageProvider 里统一补，
      // 这里只把书源地址传进去用于生成 Referer。
      return ResizeImage(
        RustNetworkImageProvider(path, sourceOrigin: sourceOrigin),
        width: 360,
      );
    } else if (path.startsWith('/')) {
      // ResizeImage 限制解码尺寸，对齐原项目 Glide 自动降采样（封面缩略图固定 360px）
      return ResizeImage(FileImage(File(path)), width: 360);
    } else {
      return ResizeImage(AssetImage(path), width: 360);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 计算尺寸（对应原项目 onMeasure: height = width * 7 / 5, MeasureSpec.EXACTLY）
    // 原项目无论 layout XML 如何设置 height，onMeasure 都会强制 height = measuredWidth * 7 / 5
    final width = widget.width;
    double? height = widget.height;
    if (height == null && width != null) {
      height = width * 7 / 5;
    }
    // 若仅提供 height，反推 width（保持 5:7 比例）
    if (width == null && height != null) {
      height = height; // 保持原值，width 由 AspectRatio 计算
    }

    // 内容：默认封面 或 实际图片
    Widget content;
    if (AppConfig.instance.useDefaultCover ||
        widget.imageUrl == null ||
        widget.imageUrl!.isEmpty) {
      // 强制使用默认封面 或 无路径：显示默认封面（_defaultCover 保持 true）
      content = _buildDefaultImage();
    } else if (_defaultCover) {
      // 加载中或加载失败：显示默认封面（底层），同时尝试加载实际图片（透明覆盖触发加载）
      content = Stack(
        fit: StackFit.expand,
        children: [_buildDefaultImage(), _buildActualImage()],
      );
    } else {
      // 加载成功：显示实际图片
      content = _buildActualImage();
    }

    // 默认封面上绘制书名/作者（对应原项目 onDraw -> drawNameAuthor）
    if (_defaultCover) {
      content = Stack(
        fit: StackFit.expand,
        children: [
          content,
          ValueListenableBuilder<int>(
            valueListenable: CoverTextStyle.revision,
            builder: (context, _, _) {
              final fontPath = AppConfig.instance.coverFont;
              final fontFamily = fontPath.isEmpty
                  ? null
                  : FontLoaderService().getFontFamily(fontPath);
              return CustomPaint(
                painter: _NameAuthorPainter(
                  name: _name,
                  author: _author,
                  drawName: BookCover.drawBookName,
                  drawAuthor: BookCover.drawBookAuthor,
                  accentColor: Color(ThemeConfig.getAccentColor()),
                  style: CoverTextStyle.current(),
                  fontFamily: fontFamily,
                ),
              );
            },
          ),
        ],
      );
    }

    // 对应原项目 CoverImageView.onMeasure: 强制 5:7 宽高比
    // 原项目无论父布局约束如何，都会将 height 设为 width * 7 / 5 (EXACTLY)
    // Flutter 适配：
    // - 显式 width/height 提供时使用 SizedBox
    // - 仅提供 height 时使用 AspectRatio（由 height 反推 width）
    // - 都未提供时使用 AspectRatio（由父布局 width 推算 height）
    Widget sizedContent;
    if (width != null) {
      // 显式 width（可能含显式 height 或由 width 计算 height）
      sizedContent = SizedBox(width: width, height: height, child: content);
    } else {
      // 无显式 width：使用 AspectRatio 强制 5:7（对应原项目 onMeasure 行为）
      sizedContent = AspectRatio(aspectRatio: 5 / 7, child: content);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: sizedContent,
    );
  }

  /// 构建默认封面图片（对应原项目 BookCover.defaultDrawable）
  Widget _buildDefaultImage() {
    return Image(
      image: BookCover.getDefaultCoverProvider(),
      fit: widget.fit,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) {
        final theme = Theme.of(context);
        return Container(
          color: theme.colorScheme.surfaceContainerHighest,
          child: Center(
            child: Icon(
              Icons.book,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );
      },
    );
  }

  /// 构建实际图片（对应原项目 ImageLoader.load(context, path).into(this)）
  Widget _buildActualImage() {
    final path = widget.imageUrl!;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      final headers = widget.sourceOrigin != null
          ? {'Referer': widget.sourceOrigin!}
          : null;
      return Image(
        image: RustNetworkImageProvider(path, headers: headers),
        fit: widget.fit,
        gaplessPlayback: true,
        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
          if (wasSynchronouslyLoaded || frame != null) return child;
          return _buildDefaultImage();
        },
        errorBuilder: (context, error, stackTrace) => _buildDefaultImage(),
      );
    } else if (path.startsWith('/')) {
      return Image(
        // ResizeImage 限制解码尺寸，对齐原项目 Glide 自动降采样
        image: ResizeImage(FileImage(File(path)), width: 360),
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildDefaultImage(),
      );
    } else {
      return Image(
        image: ResizeImage(AssetImage(path), width: 360),
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _buildDefaultImage(),
      );
    }
  }
}

/// 书名/作者绘制器 - 对应原项目 CoverImageView.drawNameAuthor
///
/// 在默认封面上绘制：
/// - 竖排书名（左上角，白色描边 + 强调色填充，字号 = width/6）
/// - 竖排作者（右下角，白色描边 + 强调色填充，字号 = width/10）
///
/// **坐标系差异**：
/// - 原项目 Android `Canvas.drawText(text, x, y, paint)` 中 `y` 是基线位置，
///   `Paint.Align.CENTER` 使字符以 `x` 为中心水平对齐
/// - Flutter `TextPainter.paint(canvas, offset)` 中 `offset` 是行框左上角位置，
///   基线位于 `offset.dy + computeLineMetrics().baseline`
/// - 转换公式：`topLeftY = baselineY - baseline_metric`，`leftX = centerX - tp.width / 2`
///
/// **字体度量对齐原则**：
/// 原项目 `Paint.textHeight = descent - ascent + leading`（见 PaintExtensions.kt）。
/// Android 默认字体 Roboto 的 leading=0，故 textHeight = |ascent| + descent
/// ≈ 1.17 × textSize（NOT 等于 textSize）。
/// Flutter 设置 `TextStyle.height = 1.0` 时，`computeLineMetrics().height` =
/// font_ascent + descent（剥离 leading），对齐 Android 的 textHeight，用作行间距。
///
/// **度量用途分离**：
/// 实机（Windows Segoe UI）debug 确认 height:1.0 时三个度量值：
///   ascent=8.80（纯 font_ascent，剥离 leading）
///   baseline=8.92（font_ascent + top_leading，保留 leading）
///   height=11.00（ascent + descent，剥离 leading）
/// - **定位用 baseline 度量**：`topY = baselineY - baseline`，使基线精确在 baselineY。
/// - **居中用 ascent 度量**：`baselineY = (viewHeight - k*height)/2 + ascent`，
///   使文字块（字形）中心 = viewHeight/2（k = 本列实际容纳字符数）。
/// - **行间距用 height 度量**：对齐 Android textHeight。
///
/// **逐列居中（关键修正，2026-07-28）**：
/// 原项目 `startY = (viewHeight - remaining * textHeight) / 2` 将所有剩余字符
/// 作为整体居中，但每列只显示顶部切片 → 第 2 列从块顶部开始 → 偏上且超出顶部。
/// 修正：迭代计算本列容纳字符数 k，仅对 k 个字符居中，每列独立居中无溢出。
///
/// **基线对齐方案**：
/// 描边和填充文字都以填充版本的 baseline 度量为准定位，确保两者在同一基线上。
/// 描边版本因 strokeWidth 导致宽度增加，但水平方向独立居中，
/// 垂直方向使用填充 baseline 度量确保基线一致。
class _NameAuthorPainter extends CustomPainter {
  final String? name;
  final String? author;
  final bool drawName;
  final bool drawAuthor;
  final Color accentColor;
  final CoverTextStyle style;
  final String? fontFamily;

  final List<String> _nameChars;
  final List<String> _authorChars;

  _NameAuthorPainter({
    required this.name,
    required this.author,
    required this.drawName,
    required this.drawAuthor,
    required this.accentColor,
    required this.style,
    this.fontFamily,
  }) : _nameChars =
           name?.runes.map((r) => String.fromCharCode(r)).toList() ?? const [],
       _authorChars =
           author?.runes.map((r) => String.fromCharCode(r)).toList() ??
           const [];

  @override
  void paint(Canvas canvas, Size size) {
    final viewWidth = size.width;
    final viewHeight = size.height;
    if (viewWidth <= 0 || viewHeight <= 0) return;

    // TextPainter 坐标系对齐 Android Canvas.drawText
    //
    // **根因分析（2026-07-28 通过实机 debug + 字体度量测试确认）**：
    // Android `Canvas.drawText(char, x, y, paint)` 中 `y` 是基线。
    // `Paint.textHeight` = descent - ascent + leading（见 PaintExtensions.kt）。
    // Android 默认字体 Roboto 的 leading=0，故 textHeight = |ascent| + descent
    // ≈ 1.17 × textSize（NOT 等于 textSize）。
    //
    // Flutter `TextPainter` 设置 `TextStyle.height = 1.0` 时：
    // - `computeLineMetrics().height` = font_ascent + descent（剥离 leading）
    //   = 对齐 Android 的 textHeight（leading=0 时）✓ 用作行间距
    // - `computeLineMetrics().baseline` = font_ascent + top_leading（保留 leading）
    //   `tp.paint(canvas, offset)` 基线位置 = offset.dy + baseline_metric
    // - `computeLineMetrics().ascent` = font_ascent（剥离 leading）
    //   用于垂直居中补偿（计算文字块中心需用纯 ascent）
    //
    // **度量用途分离**：定位用 baseline 度量，居中用 ascent 度量，行间距用 height 度量。
    //
    // **实机 debug 数据（Windows Segoe UI, textSize=11, height:1.0）**：
    //   ascent=8.80 baseline=8.92 height=11.00
    // baseline 比 ascent 大 ~0.12（top_leading 残留），用 baseline 定位更精确。
    final tpLarge = TextPainter(textDirection: TextDirection.ltr);
    final tpSmall = TextPainter(textDirection: TextDirection.ltr);

    try {
      if (style.horizontal) {
        _drawHorizontal(canvas, tpLarge, tpSmall, viewWidth, viewHeight);
      } else {
        if (drawName && _nameChars.isNotEmpty) {
          _drawName(canvas, tpLarge, tpSmall, viewWidth, viewHeight);
        }
        if (drawAuthor && _authorChars.isNotEmpty) {
          _drawAuthor(canvas, tpSmall, viewWidth, viewHeight);
        }
      }
    } finally {
      tpLarge.dispose();
      tpSmall.dispose();
    }
  }

  /// 绘制单个字符（白色描边 + 强调色填充）
  ///
  /// 对齐原项目：
  /// ```kotlin
  /// namePaint.color = Color.WHITE
  /// namePaint.style = Paint.Style.STROKE
  /// canvas.drawText(char, startX, startY, namePaint)
  /// namePaint.color = context.accentColor
  /// namePaint.style = Paint.Style.FILL
  /// canvas.drawText(char, startX, startY, namePaint)
  /// ```
  ///
  /// **关键：以填充版本的 baseline 度量为垂直定位基准**，确保描边和填充
  /// 在完全相同的基线上。水平方向各自独立居中（因描边宽度不同）。
  ///
  /// 使用 `computeLineMetrics().baseline`（行框顶部到基线的距离）而非 `ascent`：
  /// `tp.paint(canvas, offset)` 将行框左上角放在 offset，基线在 offset.dy + baseline。
  /// 因此 `topY = baselineY - baseline_metric` 精确将基线放在 baselineY。
  void _drawChar(
    Canvas canvas,
    TextPainter tp,
    String char,
    double centerX,
    double baselineY,
    TextStyle baseStyle,
    double strokeWidth,
    Color fillColor,
  ) {
    final fillStyle = baseStyle.copyWith(color: fillColor);
    tp.text = TextSpan(text: char, style: fillStyle);
    tp.layout();
    final fillBaseline = _getBaseline(tp);
    final fillWidth = tp.width;
    final topY = baselineY - fillBaseline;

    // 描边底层（白色）
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = Colors.white
      ..strokeJoin = StrokeJoin.round;
    final strokeStyle = baseStyle.copyWith(foreground: strokePaint);
    tp.text = TextSpan(text: char, style: strokeStyle);
    tp.layout();
    final strokeX = centerX - tp.width / 2;
    tp.paint(canvas, Offset(strokeX, topY));

    // 填充顶层（强调色）
    tp.text = TextSpan(text: char, style: fillStyle);
    tp.layout();
    final fillX = centerX - fillWidth / 2;
    tp.paint(canvas, Offset(fillX, topY));
  }

  /// 获取 TextPainter 首行 baseline 度量（行框顶部到基线的距离，含 top leading）
  ///
  /// **用途：垂直定位**。`tp.paint(canvas, offset)` 将行框左上角放在 offset，
  /// 基线在 offset.dy + baseline_metric。因此 `topY = baselineY - _getBaseline(tp)`
  /// 精确将基线放在 baselineY。
  ///
  /// **前提**：TextStyle 必须设置 `height: 1.0`。此时 baseline = font_ascent + top_leading
  /// （保留 leading），与 ascent（剥离 leading）不同。用 baseline 定位才能对齐 tp.paint 实际基线。
  double _getBaseline(TextPainter tp) {
    final metrics = tp.computeLineMetrics();
    return metrics.isNotEmpty ? metrics.first.baseline : 0.0;
  }

  /// 获取 TextPainter 首行 ascent 度量（纯 font_ascent，剥离 leading）
  ///
  /// **用途：垂直居中补偿**。计算文字块（字形）中心时需用纯 ascent：
  ///   文字块中心 = topY + top_leading + remaining*lineHeight/2
  ///   = (baselineY - baseline) + (baseline - ascent) + remaining*lineHeight/2
  ///   = baselineY - ascent + remaining*lineHeight/2
  ///   代入 baselineY = (viewHeight - remaining*lineHeight)/2 + ascent 得 viewHeight/2 ✓
  ///
  /// **前提**：TextStyle 必须设置 `height: 1.0`。此时 ascent = font_ascent（剥离 leading）。
  double _getAscent(TextPainter tp) {
    final metrics = tp.computeLineMetrics();
    return metrics.isNotEmpty ? metrics.first.ascent : 0.0;
  }

  /// 获取 TextPainter 首行行高（ascent + descent，剥离 leading）
  ///
  /// **前提**：TextStyle 必须设置 `height: 1.0`。此时
  /// `computeLineMetrics().height` = font_ascent + descent（剥离 leading）。
  ///
  /// 对齐原项目 Android 的 `Paint.textHeight` = `descent - ascent + leading`
  /// （见 PaintExtensions.kt）。Android Roboto 的 leading=0，故
  /// textHeight = |ascent| + descent ≈ 1.17 × textSize（NOT 等于 textSize）。
  /// Flutter 的 height 度量（ascent + descent）与之一致，用作行间距。
  double _getLineHeight(TextPainter tp) {
    final metrics = tp.computeLineMetrics();
    return metrics.isNotEmpty ? metrics.first.height : tp.height;
  }

  /// 绘制书名（对应原项目 drawNameAuthor 前半部分 CoverImageView.kt L115-136）
  ///
  /// 原项目逻辑：
  /// - `namePaint.textSize = viewWidth / 6`（初始）
  /// - `namePaint.strokeWidth = namePaint.textSize / 5`（仅设置一次）
  /// - `startX = width * 0.2f`, `startY = viewHeight * 0.2f`（基线 Y）
  /// - 每字符：`startY += namePaint.textHeight`（字体自然行高 = baseline 增量）
  /// - 超 80% 换列：`startX += namePaint.textSize`（旧 size）,
  ///   `namePaint.textSize = viewWidth / 10`（新 size）,
  ///   `startY = (viewHeight - remaining * newTextHeight) / 2`（新列居中）
  ///
  /// strokeWidth 在换列后保持原值（viewWidth/30 ≈ 3.33 对小字号来说描边较粗，
  /// 这是原项目的既定行为，严格对齐不做修改）。
  ///
  /// **行高对齐（关键修正，2026-07-28）**：
  /// 原项目 `Paint.textHeight` = `descent - ascent + leading`（见 PaintExtensions.kt），
  /// 即字体的**自然行高**（|ascent| + descent + leading）。
  /// 注意：Roboto 的 textHeight ≈ 1.17 × textSize（NOT 等于 textSize，之前的记忆有误）。
  ///
  /// Flutter 等价物：`computeLineMetrics().height` = `ascent + descent`（TextStyle.height=1.0
  /// 剥离 leading 后）。这与 Android 的 `textHeight`（leading=0 时）一致。
  /// 因此行间距使用 `_getLineHeight(tp)`（height 度量），而非 `textSize`。
  ///
  /// **逐列居中（关键修正，2026-07-28）**：
  /// 原项目 `startY = (viewHeight - remaining * textHeight) / 2` 将**所有剩余字符**
  /// 作为整体居中。但每列只显示该块从顶部开始的一个切片（超 80% 换列），
  /// 导致第 2 列从 18 字符块的顶部开始——位于视图上方——表现为"偏上且超出顶部"。
  ///
  /// **修正方案**：迭代计算本列实际能容纳的字符数 k，然后仅对 k 个字符居中：
  ///   `baselineY = (viewHeight - k * lineHeight) / 2 + ascent`
  /// 使每列的字形块中心 = viewHeight/2，无溢出。
  ///
  /// k 的计算：列从 baselineY 绘制到 0.8*viewHeight 换列，
  ///   `k = floor((0.8*viewHeight - baselineY) / lineHeight) + 1`
  /// 但 baselineY 依赖 k（居中公式），故迭代至收敛。
  void _drawName(
    Canvas canvas,
    TextPainter tpLarge,
    TextPainter tpSmall,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _nameChars;
    var textSize =
        style.titleLargeSize(viewWidth) * style.adaptiveFactor(chars.length);
    var isLarge = true;
    final strokeWidth = textSize / 5; // 仅设置一次，对齐原项目

    // 测量大字体度量（TextStyle.height = 1.0 剥离 half-leading）
    tpLarge.text = TextSpan(
      text: chars[0],
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: textSize,
        fontWeight: FontWeight.bold,
        height: 1.0,
      ),
    );
    tpLarge.layout();

    // 行高 = height 度量（ascent + descent），对齐 Android 的 textHeight
    var lineHeight = _getLineHeight(tpLarge);
    var ascent = _getAscent(tpLarge);

    var centerX = viewWidth * 0.2;
    var baselineY = viewHeight * 0.2; // 第 1 列从 20% 开始（对齐原项目）

    for (var i = 0; i < chars.length; i++) {
      final char = chars[i];
      final baseStyle = TextStyle(
        fontFamily: fontFamily,
        fontSize: textSize,
        fontWeight: FontWeight.bold,
        height: 1.0,
      );
      final tp = isLarge ? tpLarge : tpSmall;

      _drawChar(
        canvas,
        tp,
        char,
        centerX,
        baselineY,
        baseStyle,
        strokeWidth,
        accentColor,
      );

      baselineY += lineHeight;

      // 超过 80% 高度换列（对齐原项目 if (startY > viewHeight * 0.8)）
      if (baselineY > viewHeight * 0.8 && i < chars.length - 1) {
        centerX += textSize; // 旧 textSize（大字号），对齐原项目
        textSize =
            style.titleSmallSize(viewWidth) *
            style.adaptiveFactor(chars.length);
        isLarge = false;
        final remaining = chars.length - i - 1;

        // 测量小字体度量
        tpSmall.text = TextSpan(
          text: chars[i + 1],
          style: TextStyle(
            fontFamily: fontFamily,
            fontSize: textSize,
            fontWeight: FontWeight.bold,
            height: 1.0,
          ),
        );
        tpSmall.layout();
        lineHeight = _getLineHeight(tpSmall);
        ascent = _getAscent(tpSmall);

        // 逐列居中：迭代计算本列容纳字符数 k，然后仅对 k 个字符居中
        // k = floor((0.8*viewHeight - baselineY) / lineHeight) + 1
        // baselineY = (viewHeight - k * lineHeight) / 2 + ascent
        // 两者互依赖，迭代至收敛（收缩映射，最多 10 次）
        var k = remaining;
        for (var iter = 0; iter < 10; iter++) {
          final centeredY = (viewHeight - k * lineHeight) / 2 + ascent;
          var fitCount =
              ((0.8 * viewHeight - centeredY) / lineHeight).floor() + 1;
          if (fitCount < 1) fitCount = 1;
          if (fitCount > remaining) fitCount = remaining;
          if (fitCount == k) break;
          k = fitCount;
        }

        // 居中 k 个字符：字形块中心 = viewHeight/2
        baselineY = (viewHeight - k * lineHeight) / 2 + ascent;
      }
    }
  }

  /// 绘制作者（对应原项目 drawNameAuthor 后半部分 CoverImageView.kt L137-156）
  ///
  /// 原项目逻辑：
  /// - `authorPaint.textSize = viewWidth / 10`
  /// - `authorPaint.strokeWidth = textSize / 5`
  /// - `startX = width * 0.8f` (中心 X)
  /// - `startY = viewHeight * 0.95f - author.size * authorPaint.textHeight` (基线 Y)
  /// - `startY = maxOf(startY, viewHeight * 0.3f)`
  /// - 每字符：`startY += authorPaint.textHeight`，超 95% 停止
  ///
  /// **行高对齐**：使用 `_getLineHeight(tp)`（height 度量 = ascent + descent），
  /// 对齐 Android 的 `textHeight`（详见 _drawName 注释）。
  void _drawAuthor(
    Canvas canvas,
    TextPainter tp,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _authorChars;
    var textSize = style.authorLargeSize(viewWidth);
    // 作者较长时用「作者小字号」，与上游大小字号共用一套缩放一致
    if (chars.length > 6) {
      textSize = style.authorSmallSize(viewWidth);
    }
    final strokeWidth = textSize / 5;

    // 测量字体度量（TextStyle.height = 1.0 剥离 half-leading）
    // 作者字体非粗体（对应原项目 Typeface.DEFAULT）
    tp.text = TextSpan(
      text: chars[0],
      style: TextStyle(fontFamily: fontFamily, fontSize: textSize, height: 1.0),
    );
    tp.layout();

    // 行高 = height 度量（ascent + descent），对齐 Android 的 textHeight
    final lineHeight = _getLineHeight(tp);

    var centerX = viewWidth * 0.8;
    var baselineY = viewHeight * 0.95 - chars.length * lineHeight;
    if (baselineY < viewHeight * 0.3) {
      baselineY = viewHeight * 0.3;
    }

    for (final char in chars) {
      final baseStyle = TextStyle(
        fontFamily: fontFamily,
        fontSize: textSize,
        height: 1.0,
      );
      _drawChar(
        canvas,
        tp,
        char,
        centerX,
        baselineY,
        baseStyle,
        strokeWidth,
        accentColor,
      );
      baselineY += lineHeight;
      if (baselineY > viewHeight * 0.95) break;
    }
  }

  /// 横排模式：书名在上方居中、自动换行，作者在下方居中。
  /// 与竖排共用同一套字号配置与白色描边 + 强调色填充。
  void _drawHorizontal(
    Canvas canvas,
    TextPainter tpLarge,
    TextPainter tpSmall,
    double viewWidth,
    double viewHeight,
  ) {
    final maxWidth = viewWidth * 0.8;
    final left = viewWidth * 0.1;
    if (drawName && _nameChars.isNotEmpty) {
      final size =
          style.titleLargeSize(viewWidth) *
          style.adaptiveFactor(_nameChars.length);
      _drawHorizontalText(
        canvas,
        tpLarge,
        _nameChars.join(),
        size,
        maxWidth,
        Offset(left, viewHeight * 0.16),
        bold: true,
      );
    }
    if (drawAuthor && _authorChars.isNotEmpty) {
      _drawHorizontalText(
        canvas,
        tpSmall,
        _authorChars.join(),
        style.authorLargeSize(viewWidth),
        maxWidth,
        Offset(left, viewHeight * 0.80),
        bold: false,
      );
    }
  }

  void _drawHorizontalText(
    Canvas canvas,
    TextPainter tp,
    String text,
    double fontSize,
    double maxWidth,
    Offset topLeft, {
    required bool bold,
  }) {
    final textStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: fontSize,
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      height: 1.2,
    );
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = fontSize / 8
      ..color = Colors.white
      ..strokeJoin = StrokeJoin.round;
    tp.text = TextSpan(
      text: text,
      style: textStyle.copyWith(foreground: strokePaint),
    );
    tp.layout(maxWidth: maxWidth);
    tp.paint(canvas, topLeft);
    tp.text = TextSpan(
      text: text,
      style: textStyle.copyWith(color: accentColor),
    );
    tp.layout(maxWidth: maxWidth);
    tp.paint(canvas, topLeft);
  }

  @override
  bool shouldRepaint(covariant _NameAuthorPainter oldDelegate) {
    return oldDelegate.name != name ||
        oldDelegate.author != author ||
        oldDelegate.drawName != drawName ||
        oldDelegate.drawAuthor != drawAuthor ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.style != style ||
        oldDelegate.fontFamily != fontFamily;
  }
}
