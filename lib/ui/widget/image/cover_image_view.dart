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
  State<CoverImageView> createState() => _CoverImageViewState();
}

class _CoverImageViewState extends State<CoverImageView> {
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
    // 计算尺寸（对应原项目 onMeasure: height = width * 7 / 5）
    final width = widget.width;
    double? height = widget.height;
    if (height == null && width != null) {
      height = width * 7 / 5;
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

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(width: width, height: height, child: content),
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

  @override
  void paint(Canvas canvas, Size size) {
    final viewWidth = size.width;
    final viewHeight = size.height;
    if (viewWidth <= 0 || viewHeight <= 0) return;

    // 复用 TextPainter 避免重复创建
    final tp = TextPainter(textDirection: TextDirection.ltr);

    if (drawName && _nameChars.isNotEmpty) {
      _drawName(canvas, tp, viewWidth, viewHeight);
    }
    if (drawAuthor && _authorChars.isNotEmpty) {
      _drawAuthor(canvas, tp, viewWidth, viewHeight);
    }
  }

  /// 绘制书名（对应原项目 drawNameAuthor 前半部分）
  void _drawName(
    Canvas canvas,
    TextPainter tp,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _nameChars;
    var startX = viewWidth * 0.2;
    var startY = viewHeight * 0.2;
    var textSize = viewWidth / 6;

    for (var i = 0; i < chars.length; i++) {
      final char = chars[i];
      // 白色描边（对应原项目 namePaint.style = Paint.Style.STROKE）
      tp.text = TextSpan(
        text: char,
        style: TextStyle(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = textSize / 5
            ..color = Colors.white,
          fontSize: textSize,
          fontWeight: FontWeight.bold,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(startX, startY));

      // 强调色填充（对应原项目 namePaint.style = Paint.Style.FILL）
      tp.text = TextSpan(
        text: char,
        style: TextStyle(
          color: accentColor,
          fontSize: textSize,
          fontWeight: FontWeight.bold,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(startX, startY));

      startY += tp.height;
      // 超过 80% 高度时换列（对应原项目 if (startY > viewHeight * 0.8)）
      if (startY > viewHeight * 0.8) {
        startX += textSize;
        textSize = viewWidth / 10;
        // 新列垂直居中剩余字符
        final remaining = chars.length - i - 1;
        // 使用新 textSize 估算高度
        tp.text = TextSpan(
          text: char,
          style: TextStyle(
            fontSize: textSize,
            fontWeight: FontWeight.bold,
          ),
        );
        tp.layout();
        startY = (viewHeight - remaining * tp.height) / 2;
      }
    }
  }

  /// 绘制作者（对应原项目 drawNameAuthor 后半部分）
  void _drawAuthor(
    Canvas canvas,
    TextPainter tp,
    double viewWidth,
    double viewHeight,
  ) {
    final chars = _authorChars;
    final textSize = viewWidth / 10;
    // 先计算单字符高度以确定起始 Y
    tp.text = TextSpan(
      text: chars[0],
      style: TextStyle(fontSize: textSize, fontWeight: FontWeight.normal),
    );
    tp.layout();
    final textHeight = tp.height;

    var startX = viewWidth * 0.8;
    var startY = viewHeight * 0.95 - chars.length * textHeight;
    // 不低于 30% 高度（对应原项目 maxOf(startY, viewHeight * 0.3f)）
    if (startY < viewHeight * 0.3) {
      startY = viewHeight * 0.3;
    }

    for (final char in chars) {
      // 白色描边
      tp.text = TextSpan(
        text: char,
        style: TextStyle(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = textSize / 5
            ..color = Colors.white,
          fontSize: textSize,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(startX, startY));

      // 强调色填充
      tp.text = TextSpan(
        text: char,
        style: TextStyle(
          color: accentColor,
          fontSize: textSize,
        ),
      );
      tp.layout();
      tp.paint(canvas, Offset(startX, startY));

      startY += textHeight;
      // 超过 95% 高度时停止（对应原项目 if (startY > viewHeight * 0.95) return@let）
      if (startY > viewHeight * 0.95) break;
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
