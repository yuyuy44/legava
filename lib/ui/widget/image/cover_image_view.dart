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

import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:legava_flutter/constants/app_pattern.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart';
import 'package:legava_flutter/models/book_cover.dart';
import 'package:legava_flutter/utils/network_utils.dart';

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

  @override
  void initState() {
    super.initState();
    _applyWidgetData();
    // 延迟到首帧回调中解析图片：_resolveImage 内调用
    // createLocalImageConfiguration(context) 会访问 MediaQuery（inherited widget），
    // initState 中 context 尚未与 InheritedWidget 关联，直接调用会抛
    // "dependOnInheritedWidgetOfExactType<MediaQuery>() called before initState completed"
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _resolveImage();
    });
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
    _removeImageListener();
    super.dispose();
  }

  /// 应用 widget 数据（对应原项目 load() 方法前半部分：设置 name/author/defaultCover）
  void _applyWidgetData() {
    _name = widget.name?.replaceAll(AppPattern.bdRegex, '').trim();
    _author = widget.author?.replaceAll(AppPattern.bdRegex, '').trim();
    _defaultCover = true;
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
        await CachedNetworkImageProvider(
          path,
          headers: widget.sourceOrigin != null ? {'Referer': widget.sourceOrigin!} : null,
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
    if (widget.loadOnlyWifi && !NetworkUtils.isWifiConnectSync) return;

    final provider = _getImageProvider(path, widget.sourceOrigin);
    final stream = provider.resolve(createLocalImageConfiguration(context));
    _imageStream = stream;
    _imageStreamListener = ImageStreamListener(
      (info, synchronousCall) {
        if (mounted && _defaultCover) {
          setState(() => _defaultCover = false);
        }
      },
      onError: (exception, stackTrace) {
        if (mounted && !_defaultCover) {
          setState(() => _defaultCover = true);
        }
      },
    );
    stream.addListener(_imageStreamListener!);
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
      final headers = sourceOrigin != null ? {'Referer': sourceOrigin} : null;
      return CachedNetworkImageProvider(path, headers: headers);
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
        children: [
          _buildDefaultImage(),
          _buildActualImage(),
        ],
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
          CustomPaint(
            painter: _NameAuthorPainter(
              name: _name,
              author: _author,
              drawName: BookCover.drawBookName,
              drawAuthor: BookCover.drawBookAuthor,
              accentColor: Color(ThemeConfig.getAccentColor()),
            ),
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
        return Container(
          color: Colors.grey[200],
          child: const Center(
            child: Icon(Icons.book, size: 48, color: Colors.grey),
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
      return CachedNetworkImage(
        imageUrl: path,
        httpHeaders: headers,
        fit: widget.fit,
        placeholder: (context, url) => _buildDefaultImage(),
        errorWidget: (context, url, error) => _buildDefaultImage(),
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
/// - Flutter `TextPainter.paint(canvas, offset)` 中 `offset` 是左上角位置
/// - 转换公式：`topLeftY = baselineY - ascent`，`leftX = centerX - tp.width / 2`
///
/// **字体度量对齐原则**：
/// 原项目 `Paint.textHeight = fontMetrics.descent - fontMetrics.ascent + fontMetrics.leading`
/// = `|ascent| + descent + leading` = 字体自然行高（baseline 到下一个 baseline 的距离）。
/// Flutter 中 `TextPainter.height` 对应字体自然行高（ascent + descent + leading），
/// 与原项目 `textHeight` 等价，用作行间距（baseline 增量）。
///
/// **基线对齐方案**：
/// 描边和填充文字都以填充版本的 ascent 为准定位，确保两者在同一基线上。
/// 描边版本因 strokeWidth 导致宽度增加，但水平方向独立居中，
/// 垂直方向使用填充 ascent 确保基线一致。
class _NameAuthorPainter extends CustomPainter {
  final String? name;
  final String? author;
  final bool drawName;
  final bool drawAuthor;
  final Color accentColor;

  final List<String> _nameChars;
  final List<String> _authorChars;

  _NameAuthorPainter({
    required this.name,
    required this.author,
    required this.drawName,
    required this.drawAuthor,
    required this.accentColor,
  })  : _nameChars = name?.runes.map((r) => String.fromCharCode(r)).toList() ?? const [],
        _authorChars = author?.runes.map((r) => String.fromCharCode(r)).toList() ?? const [];

  @override
  void paint(Canvas canvas, Size size) {
    final viewWidth = size.width;
    final viewHeight = size.height;
    if (viewWidth <= 0 || viewHeight <= 0) return;

    // textHeightBehavior 对齐 Android Canvas.drawText 行为
    //
    // **关键差异**：
    // Android `Canvas.drawText(char, x, y, paint)` 中 `y` 是基线，字符从基线向上延伸
    // |ascent|，不包含任何额外 leading。`Paint.getFontMetrics().ascent` 是字体的自然
    // ascent（负值），不包含 half-leading。
    //
    // Flutter `TextPainter` 默认行为：
    // - `computeLineMetrics().ascent` 包含 half-leading（行框顶部到基线的距离）
    // - `tp.paint(canvas, offset)` 的 `offset` 是行框左上角，不是字符顶部
    // - 行框顶部 = baseline - ascent - half-leading，比 Android 字符顶部更靠上
    //
    // **影响**：
    // 若不设置 textHeightBehavior，`topY = baselineY - ascent` 会让文字位置比 Android
    // 偏上 half-leading 的距离，导致书名第一行超出封面上边缘被裁剪。
    //
    // **修复**：
    // `applyHeightToFirstAscent: false` + `applyHeightToLastDescent: false` 移除行框的
    // half-leading，使：
    // - 行框顶部 = baseline - font_ascent（对齐 Android 字符顶部）
    // - 行框高度 = ascent + descent（不包含 leading，与原项目 textHeight 在
    //   leading=0 时一致，中文字体 leading 通常为 0）
    final textHeightBehavior = const TextHeightBehavior(
      applyHeightToFirstAscent: false,
      applyHeightToLastDescent: false,
    );
    final tpLarge = TextPainter(
      textDirection: TextDirection.ltr,
      textHeightBehavior: textHeightBehavior,
    );
    final tpSmall = TextPainter(
      textDirection: TextDirection.ltr,
      textHeightBehavior: textHeightBehavior,
    );

    try {
      if (drawName && _nameChars.isNotEmpty) {
        _drawName(canvas, tpLarge, tpSmall, viewWidth, viewHeight);
      }
      if (drawAuthor && _authorChars.isNotEmpty) {
        _drawAuthor(canvas, tpSmall, viewWidth, viewHeight);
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
  /// **关键：以填充版本的 ascent 为垂直定位基准**，确保描边和填充
  /// 在完全相同的基线上。水平方向各自独立居中（因描边宽度不同）。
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
    final fillAscent = _getAscent(tp);
    final fillWidth = tp.width;
    final topY = baselineY - fillAscent;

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

  /// 获取 TextPainter 首行 ascent（基线到行框顶部的距离，正值）
  double _getAscent(TextPainter tp) {
    final metrics = tp.computeLineMetrics();
    return metrics.isNotEmpty ? metrics.first.ascent : 0.0;
  }

  /// 获取 TextPainter 首行行高（ascent + descent，不含 half-leading）
  /// 对齐原项目 Paint.textHeight = descent - ascent + leading
  /// 在 leading=0 时等于 ascent + descent
  /// 使用 computeLineMetrics().height 而非 tp.height，确保行高精确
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
  void _drawName(
    Canvas canvas,
    TextPainter tpLarge,
    TextPainter tpSmall,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _nameChars;
    var textSize = viewWidth / 6;
    var isLarge = true;
    final strokeWidth = textSize / 5; // 仅设置一次，对齐原项目

    // 大字体行高（对应原项目 namePaint.textHeight）
    // 使用 computeLineMetrics().height 而非 tp.height，确保行高精确等于
    // ascent + descent（在 textHeightBehavior 移除 half-leading 后），
    // 避免 tp.height 可能残留的额外空间导致 baselineY 计算偏小。
    tpLarge.text = TextSpan(
      text: chars[0],
      style: TextStyle(fontSize: textSize, fontWeight: FontWeight.bold),
    );
    tpLarge.layout();
    var currentTextHeight = _getLineHeight(tpLarge);
    var currentAscent = _getAscent(tpLarge);

    var centerX = viewWidth * 0.2;
    var baselineY = viewHeight * 0.2;

    for (var i = 0; i < chars.length; i++) {
      final char = chars[i];
      final baseStyle = TextStyle(
        fontSize: textSize,
        fontWeight: FontWeight.bold,
      );
      final tp = isLarge ? tpLarge : tpSmall;

      _drawChar(canvas, tp, char, centerX, baselineY, baseStyle, strokeWidth, accentColor);

      baselineY += currentTextHeight;

      // 超过 80% 高度换列
      if (baselineY > viewHeight * 0.8 && i < chars.length - 1) {
        centerX += textSize; // 旧 textSize，对齐原项目
        textSize = viewWidth / 10;
        isLarge = false;
        final remaining = chars.length - i - 1;
        tpSmall.text = TextSpan(
          text: chars[i + 1],
          style: TextStyle(fontSize: textSize, fontWeight: FontWeight.bold),
        );
        tpSmall.layout();
        currentTextHeight = _getLineHeight(tpSmall);
        currentAscent = _getAscent(tpSmall);
        // 剩余字符垂直居中：startY = (viewHeight - remaining * textHeight) / 2
        // 对齐原项目 drawNameAuthor L133:
        //   startY = (viewHeight - (name.size - index - 1) * namePaint.textHeight) / 2
        baselineY = (viewHeight - remaining * currentTextHeight) / 2;
        // 保护：当书名过长导致居中计算后 baselineY 为负数时，限制为当前 ascent，
        // 确保第二列第一个字符的顶部（baselineY - ascent）不小于 0，文字不超出
        // 封面上边缘。原项目 Android Canvas.drawText 在 clipPath 外仍会绘制文字，
        // 但 Flutter 的 ClipRRect 会裁剪超出部分，故需此保护。
        if (baselineY < currentAscent) {
          baselineY = currentAscent;
        }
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
  void _drawAuthor(
    Canvas canvas,
    TextPainter tp,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _authorChars;
    final textSize = viewWidth / 10;
    final strokeWidth = textSize / 5;

    tp.text = TextSpan(
      text: chars[0],
      style: TextStyle(fontSize: textSize),
    );
    tp.layout();
    final lineHeight = _getLineHeight(tp);

    var centerX = viewWidth * 0.8;
    var baselineY = viewHeight * 0.95 - chars.length * lineHeight;
    if (baselineY < viewHeight * 0.3) {
      baselineY = viewHeight * 0.3;
    }

    for (final char in chars) {
      final baseStyle = TextStyle(fontSize: textSize);
      _drawChar(canvas, tp, char, centerX, baselineY, baseStyle, strokeWidth, accentColor);
      baselineY += lineHeight;
      if (baselineY > viewHeight * 0.95) break;
    }
  }

  @override
  bool shouldRepaint(covariant _NameAuthorPainter oldDelegate) {
    return oldDelegate.name != name ||
        oldDelegate.author != author ||
        oldDelegate.drawName != drawName ||
        oldDelegate.drawAuthor != drawAuthor ||
        oldDelegate.accentColor != accentColor;
  }
}
