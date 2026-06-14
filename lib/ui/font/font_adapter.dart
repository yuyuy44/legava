/// 字体适配器 - 对应原 Android 项目的 FontAdapter.kt
library;

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:legado_flutter/constants/app_log.dart';
import 'package:legado_flutter/utils/font_loader_service.dart'; // FontLoaderService

/// 字体项数据模型
class FontItem {
  final String name;
  final String path;
  final bool isContentScheme;

  FontItem({
    required this.name,
    required this.path,
    this.isContentScheme = false,
  });

  @override
  String toString() => path;
}

/// 字体适配器回调接口
abstract class FontAdapterCallback {
  void onFontSelect(FontItem fontItem);
}

/// 字体适配器
class FontAdapter extends StatefulWidget {
  final List<FontItem> fonts;
  final String curFontPath;
  final FontAdapterCallback callback;

  const FontAdapter({
    super.key,
    required this.fonts,
    required this.curFontPath,
    required this.callback,
  });

  @override
  State<FontAdapter> createState() => _FontAdapterState();
}

class _FontAdapterState extends State<FontAdapter> {
  final FontLoaderService _fontLoader = FontLoaderService();

  /// 获取当前字体名称
  String? get _curFontName {
    if (widget.curFontPath.isEmpty) return null;

    try {
      // URL 解码并提取文件名
      final decoded = Uri.decodeComponent(widget.curFontPath);
      return decoded.split(Platform.pathSeparator).last;
    } catch (e) {
      // 原项目无 AppLog 调用
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: widget.fonts.length,
      itemBuilder: (context, index) {
        final font = widget.fonts[index];
        return _buildFontItem(font);
      },
    );
  }

  /// 构建字体项
  Widget _buildFontItem(FontItem font) {
    final isSelected = font.name == _curFontName;

    return ListTile(
      title: FutureBuilder<String?>(
        future: _loadFontFamily(font),
        builder: (context, snapshot) {
          final fontFamily = snapshot.data;
          return Text(
            font.name,
            style: TextStyle(fontFamily: fontFamily, fontSize: 16),
          );
        },
      ),
      trailing: isSelected
          ? const Icon(Icons.check, color: Colors.green)
          : const SizedBox.shrink(),
      onTap: () {
        widget.callback.onFontSelect(font);
      },
    );
  }

  /// 加载字体家族名称（对应原项目 Line 33-50）
  Future<String?> _loadFontFamily(FontItem font) async {
    try {
      // 使用 FontLoaderService 加载字体文件
      // 对应原项目 Typeface.createFromFile() 或 Typeface.Builder()
      final fontFamily = await _fontLoader.loadFont(font.path);
      return fontFamily;
    } catch (e) {
      AppLog().put('读取字体 ${font.name} 出错', error: e, toast: true);
      return null;
    }
  }
}
