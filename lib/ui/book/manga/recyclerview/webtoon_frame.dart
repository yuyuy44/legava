import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localization/flutter_localization.dart';

/// 条漫帧容器 - 对应原 Android 项目的 WebtoonFrame.kt
///
/// 用于包裹单个漫画页面，处理图片加载和显示
///
/// 使用 CachedNetworkImage 替代原项目的 Glide + OkHttp + ProgressManager，
/// 通过 httpHeaders 参数支持书源 headers 和 cookie（对齐原项目 Glide 定制配置）。
class WebtoonFrame extends StatelessWidget {
  final String imageUrl;

  /// HTTP 请求头（对应原项目书源 headers/cookie 配置）
  final Map<String, String>? headers;

  const WebtoonFrame({
    super.key,
    required this.imageUrl,
    this.headers,
  });

  @override
  Widget build(BuildContext context) {
    // 使用 CachedNetworkImage 加载图片（对应原项目 Line 14-16 Glide + OkHttp + ProgressManager）
    // httpHeaders 支持书源 headers 和 cookie，对齐原项目定制 Glide 配置
    return Center(
      child: CachedNetworkImage(
        imageUrl: imageUrl,
        fit: BoxFit.contain,
        httpHeaders: headers,
        progressIndicatorBuilder: (context, url, downloadProgress) {
          // 对应原项目: mProgress.text = "$percentage%"
          final percentage = downloadProgress.progress != null
              ? (downloadProgress.progress! * 100).round()
              : null;
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(
                  value: downloadProgress.progress,
                ),
                const SizedBox(height: 8),
                Text(
                  percentage != null
                      ? '$percentage%'
                      : 'loading_dots'.getString(context),
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
          );
        },
        errorWidget: (context, url, error) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error, size: 48, color: Colors.grey),
              const SizedBox(height: 8),
              Text(
                'load_failed'.getString(context),
                style: TextStyle(color: Colors.grey[600]),
              ),
            ],
          );
        },
      ),
    );
  }
}
