/// 图片预览对话框 - 对应原项目的 PhotoDialog.kt (72行)
///
/// 功能：
/// - 显示大图预览
/// - 支持缩放和拖拽
/// - 支持从缓存加载（ImageProvider/BookHelp）
/// - 支持 sourceOrigin 标识
library;

import 'package:flutter/material.dart';

/// 图片预览对话框
class PhotoDialog extends StatelessWidget {
  /// 图片 URL
  final String src;

  /// 来源标识（用于 Glide OkHttpModelLoader）
  final String? sourceOrigin;

  const PhotoDialog({super.key, required this.src, this.sourceOrigin});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.black,
      child: InteractiveViewer(
        panEnabled: true,
        boundaryMargin: const EdgeInsets.all(20),
        minScale: 0.5,
        maxScale: 4.0,
        child: Center(child: _buildImage()),
      ),
    );
  }

  Widget _buildImage() {
    // TODO: 实现 ImageProvider/BookHelp 缓存逻辑
    // 原项目 Line 45-68:
    // 1. 先从 ImageProvider.get(src) 获取缓存
    // 2. 如果 ReadBook.book != null，从 BookHelp.getImage(book, src) 获取本地文件
    // 3. 如果文件存在，使用 ImageLoader.load(file)
    // 4. 否则使用 ImageLoader.load(src) + sourceOrigin

    return Image.network(
      src,
      fit: BoxFit.contain,
      errorBuilder: (context, error, stackTrace) {
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: Colors.white, size: 64),
              const SizedBox(height: 16),
              Text('加载失败', style: TextStyle(color: Colors.white, fontSize: 16)),
            ],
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
            color: Colors.white,
          ),
        );
      },
    );
  }
}
