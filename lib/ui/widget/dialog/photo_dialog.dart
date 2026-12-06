/// 图片预览对话框 - 对应原项目的 PhotoDialog.kt (72行)
///
/// 功能：
/// - 显示大图预览
/// - 支持缩放和拖拽
/// - 支持从缓存加载（ImageProvider/BookHelp）
/// - 支持 sourceOrigin 标识
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/helpers/image_loader.dart';
import 'package:legava/view_models/read_book.dart'; // ReadBook
import 'package:legava/helpers/book/book_help.dart'; // BookHelp
import 'package:legava/data/app_database.dart'; // appDb
import 'package:flutter_localization/flutter_localization.dart';

/// 图片预览对话框
class PhotoDialog extends ConsumerStatefulWidget {
  /// 图片 URL
  final String src;

  /// 来源标识（用于 Glide OkHttpModelLoader）
  final String? sourceOrigin;

  const PhotoDialog({super.key, required this.src, this.sourceOrigin});

  @override
  ConsumerState<PhotoDialog> createState() => _PhotoDialogState();
}

class _PhotoDialogState extends ConsumerState<PhotoDialog> {
  ImageProvider<Object>? _imageProvider;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    unawaited(_loadImage());
  }

  /// 加载图片 - 严格对齐原项目 PhotoDialog.kt Line 42-68
  Future<void> _loadImage() async {
    try {
      // 步骤 1: 尝试从 ImageProviderManager 获取缓存（对应原项目 Line 45-47）
      // 注意：Flutter 的 ImageCache 是自动管理的，不需要手动检查
      // 原项目：ImageProvider.get(src)?.let { binding.photoView.setImageBitmap(it); return }

      // 步骤 2: 检查是否有当前阅读的书籍（对应原项目 Line 49-51）
      final readBookState = ref.read(readBookProvider);
      final book = readBookState.book;

      if (book != null) {
        // 从 BookHelp 获取本地缓存文件（对应原项目 Line 50）
        final file = await BookHelp.getImage(book, widget.src);

        // 步骤 3: 如果本地文件存在，使用 FileImage（对应原项目 Line 52-58）
        if (await file.exists()) {
          if (!mounted) return;
          setState(() {
            _imageProvider = FileImage(file);
            _isLoading = false;
            _errorMessage = null;
          });
          return;
        }
      }

      // 步骤 4: 使用网络图片（对应原项目 Line 59-67）
      // 如果 sourceOrigin 存在，获取书源配置并应用其 header
      Map<String, String>? headers;
      if (widget.sourceOrigin != null && widget.sourceOrigin!.isNotEmpty) {
        headers = await _getHeadersFromSource(widget.sourceOrigin!);
      }

      if (!mounted) return;
      setState(() {
        if (headers != null && headers.isNotEmpty) {
          // 走 Rust 单栈，支持自定义 header
          _imageProvider = RustNetworkImageProvider(
            widget.src,
            headers: headers,
          );
        } else {
          // 无 header 时也走单栈（NetworkImage 是 dart:io 直连）
          _imageProvider = RustNetworkImageProvider(widget.src);
        }
        _isLoading = false;
        _errorMessage = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  /// 从书源获取请求头 - 对应原项目 SourceHelp.getSource + AnalyzeUrl.headers
  Future<Map<String, String>?> _getHeadersFromSource(
    String sourceOrigin,
  ) async {
    try {
      // 1. 根据 sourceOrigin 获取书源（对应原项目 SourceHelp.getSource Line 34-45）
      final bookSource = await appDb.bookSourceDao.getBookSource(sourceOrigin);
      final rssSource = await appDb.rssSourceDao.getByKey(sourceOrigin);

      final source = bookSource ?? rssSource;
      if (source == null) {
        return null;
      }

      // 2. 获取书源的 header 配置（对应原项目 AnalyzeUrl.headerMap）
      // BaseSource.getHeaderMap() 已完整实现：
      // - 解析 header 字段（JSON 格式）
      // - 执行 JS 代码（@js: 和 <js> 前缀）
      // - 添加默认 User-Agent
      // - 可选添加登录 header
      final customHeaders = source.getHeaderMap();
      if (customHeaders.isNotEmpty) {
        return customHeaders;
      }

      return null;
    } catch (e) {
      // 静默失败，不影响图片加载
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      child: GestureDetector(
        // 对应上游 PhotoDialog.kt：点击图片/空白区域关闭预览。
        onTap: () => Navigator.of(context).pop(),
        child: InteractiveViewer(
          boundaryMargin: const EdgeInsets.all(20),
          minScale: 0.5,
          maxScale: 4.0,
          child: Center(child: _buildImage()),
        ),
      ),
    );
  }

  Widget _buildImage() {
    // 加载中状态
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    // 错误状态
    if (_errorMessage != null || _imageProvider == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 64),
            const SizedBox(height: 16),
            Text(
              'load_failed'.getString(context),
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      );
    }

    // 正常显示图片
    return Image(
      image: _imageProvider!,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.white, size: 64),
              const SizedBox(height: 16),
              Text(
                'load_failed'.getString(context),
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
            ],
          ),
        );
      },
    );
  }
}
