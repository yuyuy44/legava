import 'package:flutter/material.dart';

/// 条漫帧容器 - 对应原 Android 项目的 WebtoonFrame.kt
///
/// 用于包裹单个漫画页面，处理图片加载和显示
class WebtoonFrame extends StatelessWidget {
  final String imageUrl;

  const WebtoonFrame({super.key, required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    // 实现图片加载和显示（对应原项目 Line 14-16）
    return Center(
      child: Image.network(
        imageUrl,
        fit: BoxFit.contain,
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
        errorBuilder: (context, error, stackTrace) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 48, color: Colors.grey),
              const SizedBox(height: 8),
              Text('加载失败', style: TextStyle(color: Colors.grey[600])),
            ],
          );
        },
      ),
    );
  }
}
