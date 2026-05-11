/// 字体适配器 - 对应原 Android 项目的 FontAdapter.kt
library;

import 'dart:io';
import 'package:flutter/material.dart';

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
  /// 获取当前字体名称
  String? get _curFontName {
    if (widget.curFontPath.isEmpty) return null;

    try {
      // URL 解码并提取文件名
      final decoded = Uri.decodeComponent(widget.curFontPath);
      return decoded.split(Platform.pathSeparator).last;
    } catch (e) {
      print('解析当前字体路径失败: $e');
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
      title: Text(
        font.name,
        style: TextStyle(fontFamily: _getFontFamily(font), fontSize: 16),
      ),
      trailing: isSelected
          ? const Icon(Icons.check, color: Colors.green)
          : const SizedBox.shrink(),
      onTap: () {
        widget.callback.onFontSelect(font);
      },
    );
  }

  /// 获取字体家族名称
  ///
  /// TODO: 实现动态加载字体文件
  /// 原项目使用 Typeface.createFromFile() 加载字体
  /// Flutter 需要使用 CustomFontLoader 或类似方案
  String? _getFontFamily(FontItem font) {
    // TODO: 实现字体文件加载
    // 目前返回 null 使用默认字体
    // 未来可以使用 flutter_custom_fonts 包加载自定义字体
    return null;
  }
}
