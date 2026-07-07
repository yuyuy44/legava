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
import 'package:legado_flutter/constants/app_pattern.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/theme_config.dart';
import 'package:legado_flutter/models/book_cover.dart';
import 'package:legado_flutter/utils/network_utils.dart';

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
    _resolveImage();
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
/// **使用字体自然度量（非硬编码，不使用 StrutStyle）**：
/// Flutter 在不同平台使用不同字体（Windows: Segoe UI, Android: Roboto），
/// 字体的 ascent/descent/height 比例各不相同。硬编码 Roboto 比例会导致：
/// - Windows 上字符间距 0.9*textSize < 实际行高 1.0*textSize → 重叠
/// - Windows 上 ascent 0.939 > 硬编码 0.786 → 字符视觉位置偏上
/// 故使用 `tp.height`（字体自然行高）作为行间距，`computeLineMetrics().ascent`
/// 获取实际基线到行框顶部的距离进行定位。
///
/// **不使用 StrutStyle 的原因**：
/// `StrutStyle(forceStrutHeight: true, height: 1.0)` 会强制行高 = fontSize，
/// 但 `computeLineMetrics().ascent` 在 strut 生效后返回的 ascent 可能与
/// 字符实际绘制位置（字体自然 ascent）不一致，导致 baseline→top 转换偏移，
/// 文字视觉位置偏上。改用字体自然度量后，行间距 = tp.height ≥ 字符高度
/// （因 leading ≥ 0），不会出现重叠，且定位准确。
///
/// **垂直居中**：
/// 第一列所有字符可容纳时（末字符基线 < 80% 高度），按行框整体垂直居中。
/// 块高度 = n * lineHeight（n 个行框紧密堆叠），块顶部 = (viewHeight - 块高度) / 2，
/// 首字符基线 = 块顶部 + ascent。超出时使用原项目逻辑（起始 20%，超过 80% 换列，新列居中）。
class _NameAuthorPainter extends CustomPainter {
  final String? name;
  final String? author;
  final bool drawName;
  final bool drawAuthor;
  final Color accentColor;

  // 预计算字符列表（对应原项目 Kotlin for (c in name) 无分配迭代，
  // Dart runes.map().toList() 会分配 List+String，提取到构造函数避免 paint() 重复分配）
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

  /// 获取指定 TextPainter 当前字符的 ascent（基线到行框顶部的距离）
  ///
  /// 调用前必须先 `tp.text = ...; tp.layout();`
  double _getAscent(TextPainter tp) {
    final metrics = tp.computeLineMetrics();
    if (metrics.isNotEmpty) {
      return metrics.first.ascent;
    }
    // 回退：理论上不会执行到这里（layout 后必有 metrics）
    return 0.0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final viewWidth = size.width;
    final viewHeight = size.height;
    if (viewWidth <= 0 || viewHeight <= 0) return;

    // 预创建两个 TextPainter 实例（不使用 StrutStyle，使用字体自然度量）
    // 原项目 namePaint.textHeight = descent - ascent + leading = 字体自然行高
    // 使用 tp.height 获取实际行高作为行间距，跨平台（Segoe UI / Roboto）一致，
    // 且行间距 = tp.height ≥ 字符高度（ascent + descent，因 leading ≥ 0），不会重叠。
    final tpLarge = TextPainter(
      textDirection: TextDirection.ltr,
    );
    final tpSmall = TextPainter(
      textDirection: TextDirection.ltr,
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

  /// 绘制单个字符（描边 + 填充），对应原项目：
  /// ```kotlin
  /// namePaint.color = Color.WHITE
  /// namePaint.style = Paint.Style.STROKE
  /// canvas.drawText(char, centerX, baselineY, namePaint)
  /// namePaint.color = context.accentColor
  /// namePaint.style = Paint.Style.FILL
  /// canvas.drawText(char, centerX, baselineY, namePaint)
  /// ```
  ///
  /// **使用实际字体 ascent 定位**：
  /// 通过 `computeLineMetrics()` 获取当前字体的实际 ascent，
  /// 使基线准确位于 `baselineY`，跨平台（Segoe UI / Roboto）一致。
  void _drawChar(
    Canvas canvas,
    TextPainter tp,
    String char,
    double centerX,
    double baselineY,
    TextStyle baseStyle,
    Paint strokePaint,
    Paint fillPaint,
  ) {
    // 先布局填充版本获取 ascent 和宽度（填充版本宽度更准确，不含描边扩展）
    tp.text = TextSpan(
      text: char,
      style: baseStyle.copyWith(foreground: fillPaint),
    );
    tp.layout();
    final ascent = _getAscent(tp);
    // 使用填充版本的宽度居中（对应 Android Paint.Align.CENTER 的行为）
    final xOffset = centerX - tp.width / 2;
    final yOffset = baselineY - ascent;

    // 白色描边（对应原项目 namePaint.style = STROKE + color = WHITE）
    tp.text = TextSpan(
      text: char,
      style: baseStyle.copyWith(foreground: strokePaint),
    );
    tp.layout();
    tp.paint(canvas, Offset(xOffset, yOffset));

    // 强调色填充（对应原项目 namePaint.style = FILL + color = accentColor）
    tp.text = TextSpan(
      text: char,
      style: baseStyle.copyWith(foreground: fillPaint),
    );
    tp.layout();
    tp.paint(canvas, Offset(xOffset, yOffset));
  }

  /// 绘制书名（对应原项目 drawNameAuthor 前半部分）
  ///
  /// 原项目逻辑：
  /// - `namePaint.textAlign = Paint.Align.CENTER` → X 居中
  /// - `canvas.drawText(char, startX, startY, paint)` → startY 为基线 Y
  /// - `namePaint.textSize = viewWidth / 6`（初始）
  /// - `namePaint.strokeWidth = namePaint.textSize / 5`（仅设置一次，使用初始 textSize）
  /// - 行间距 = namePaint.textHeight = descent - ascent + leading（字体自然行高）
  /// - 超过 80% 高度换列，新列 textSize = viewWidth/10（strokeWidth 不更新）
  ///
  /// **垂直居中增强**：
  /// 当所有字符可容纳在第一列时（末字符基线 ≤ 80% 高度），
  /// 按行框整体垂直居中（块高度 = n * lineHeight），而非从 20% 开始。
  void _drawName(
    Canvas canvas,
    TextPainter tpLarge,
    TextPainter tpSmall,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _nameChars;
    // 初始 textSize = viewWidth/6（对应原项目初始 namePaint.textSize）
    var textSize = viewWidth / 6;
    var isLarge = true;
    // strokeWidth 仅设置一次（使用初始 textSize，对齐原项目行为）
    final strokeWidth = textSize / 5;

    // 缓存 stroke Paint（对应原项目 namePaint.style = STROKE）
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = Colors.white;

    // 缓存 fill Paint（对应原项目 namePaint.style = FILL）
    final fillPaint = Paint()..color = accentColor;

    // 测量大字体的实际行高和 ascent（不使用 StrutStyle，使用字体自然度量）
    // 对应原项目 namePaint.textHeight = descent - ascent + leading = tp.height
    tpLarge.text = TextSpan(
      text: chars[0],
      style: TextStyle(fontSize: textSize, fontWeight: FontWeight.bold),
    );
    tpLarge.layout();
    final largeLineHeight = tpLarge.height;
    final largeAscent = _getAscent(tpLarge);

    // 垂直居中增强：判断是否所有字符可容纳在第一列
    // 单列条件：起始 0.2，末字符基线 = 0.2 + (n-1)*lineHeight ≤ 0.8
    // （对齐原项目 if (startY > viewHeight * 0.8) 换列判断）
    final isSingleColumn =
        viewHeight * 0.2 + (chars.length - 1) * largeLineHeight <=
            viewHeight * 0.8;

    var centerX = viewWidth * 0.2;
    double baselineY;

    if (isSingleColumn) {
      // 所有字符可容纳在第一列：按行框整体垂直居中
      // 块高度 = n * lineHeight（n 个行框紧密堆叠，无间隙无重叠）
      // 块顶部 = (viewHeight - 块高度) / 2
      // 首字符基线 = 块顶部 + ascent（ascent = 行框顶部到基线的距离）
      final blockHeight = chars.length * largeLineHeight;
      final topY = (viewHeight - blockHeight) / 2;
      baselineY = topY + largeAscent;
      // 边界保护：确保首字符顶部不超出封面顶部
      if (baselineY < largeAscent) {
        baselineY = largeAscent;
      }
    } else {
      // 多列情况：使用原项目逻辑，起始 20%
      baselineY = viewHeight * 0.2;
    }

    // 当前行高（随字体大小变化更新）
    var currentLineHeight = largeLineHeight;

    for (var i = 0; i < chars.length; i++) {
      final char = chars[i];
      final baseStyle = TextStyle(
        fontSize: textSize,
        fontWeight: FontWeight.bold,
      );
      // 根据当前 textSize 选择对应的 TextPainter
      final tp = isLarge ? tpLarge : tpSmall;

      _drawChar(canvas, tp, char, centerX, baselineY, baseStyle, strokePaint, fillPaint);

      // 行间距 = 当前行高（对应原项目 startY += namePaint.textHeight）
      baselineY += currentLineHeight;

      // 超过 80% 高度时换列（对应原项目 if (startY > viewHeight * 0.8)）
      if (baselineY > viewHeight * 0.8 && i < chars.length - 1) {
        // startX 增加旧 textSize（对齐原项目 startX += namePaint.textSize）
        centerX += textSize;
        // 新列 textSize 缩小（对齐原项目 namePaint.textSize = viewWidth / 10）
        textSize = viewWidth / 10;
        isLarge = false;
        // 注意：原项目不更新 strokeWidth，保持初始值（viewWidth/30）
        final remaining = chars.length - i - 1;
        // 测量小字体行高和 ascent
        tpSmall.text = TextSpan(
          text: chars[i + 1],
          style: TextStyle(fontSize: textSize, fontWeight: FontWeight.bold),
        );
        tpSmall.layout();
        final smallLineHeight = tpSmall.height;
        final smallAscent = _getAscent(tpSmall);
        currentLineHeight = smallLineHeight;
        // 剩余字符居中（对应原项目 startY = (viewHeight - remaining * textHeight) / 2）
        // 块顶部 = (viewHeight - remaining * lineHeight) / 2
        // 首字符基线 = 块顶部 + ascent
        final remainingBlockHeight = remaining * smallLineHeight;
        final topY = (viewHeight - remainingBlockHeight) / 2;
        baselineY = topY + smallAscent;
        // 边界保护
        if (baselineY < smallAscent) {
          baselineY = smallAscent;
        }
      }
    }
  }

  /// 绘制作者（对应原项目 drawNameAuthor 后半部分）
  ///
  /// 原项目逻辑：
  /// - `authorPaint.textAlign = Paint.Align.CENTER` → X 居中
  /// - `authorPaint.textSize = viewWidth / 10`（不变化）
  /// - `authorPaint.strokeWidth = textSize / 5`
  /// - 起始 Y = viewHeight*0.95 - author.size * textHeight（从底部往上排）
  /// - 不低于 viewHeight * 0.3（对应 maxOf(startY, viewHeight * 0.3f)）
  /// - 超过 95% 高度停止绘制
  void _drawAuthor(
    Canvas canvas,
    TextPainter tp,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _authorChars;
    final textSize = viewWidth / 10;
    final strokeWidth = textSize / 5;

    // 缓存 Paint（对应原项目 authorPaint）
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = Colors.white;
    final fillPaint = Paint()..color = accentColor;

    // 测量字体实际行高（不使用 StrutStyle，使用字体自然度量）
    // 对应原项目 authorPaint.textHeight = descent - ascent + leading = tp.height
    tp.text = TextSpan(
      text: chars[0],
      style: TextStyle(fontSize: textSize),
    );
    tp.layout();
    final lineHeight = tp.height;

    // 原项目: startX = width * 0.8f (中心 X), startY = viewHeight*0.95 - author.size*textHeight (基线 Y)
    var centerX = viewWidth * 0.8;
    var baselineY = viewHeight * 0.95 - chars.length * lineHeight;
    // 不低于 30% 高度（对应原项目 maxOf(startY, viewHeight * 0.3f)）
    if (baselineY < viewHeight * 0.3) {
      baselineY = viewHeight * 0.3;
    }

    for (final char in chars) {
      final baseStyle = TextStyle(fontSize: textSize);

      _drawChar(canvas, tp, char, centerX, baselineY, baseStyle, strokePaint, fillPaint);

      // 行间距 = 行高（对应原项目 startY += authorPaint.textHeight）
      baselineY += lineHeight;
      // 超过 95% 高度时停止（对应原项目 if (startY > viewHeight * 0.95) return@let）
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
