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
    // TODO: 原项目使用 Glide + OkHttp + ProgressManager 加载漫画图片,
    // 支持书源 headers 和 cookie。当前 Flutter 使用 Image.network 直接加载,
    // 缺少书源 headers/cookie 支持和 ProgressManager 集成。
    // 待迁移到 CachedNetworkImage + HttpHelper 后完善。
    return Center(
      child: Image.network(
        imageUrl,
        fit: BoxFit.contain,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          // 对应原项目: mProgress.text = "$percentage%"
          final percentage =
              loadingProgress.expectedTotalBytes != null
                  ? (loadingProgress.cumulativeBytesLoaded *
                          100 /
                        loadingProgress.expectedTotalBytes!)
                      .round()
                  : null;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  percentage != null ? '$percentage%' : '加载中...',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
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
