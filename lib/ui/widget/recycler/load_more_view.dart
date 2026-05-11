/// 加载更多视图 - 对应原项目的 LoadMoreView.kt (108行)
///
/// 功能：
/// - 显示加载状态（加载中/无更多/错误）
/// - 支持点击重试
/// - 支持自定义颜色和文本
library;

import 'package:flutter/material.dart';
// TODO: 导入字符串资源
// import 'package:legado_flutter/res/strings.dart';

/// 加载更多状态枚举
enum LoadMoreState {
  /// 加载中
  loading,

  /// 无更多数据
  noMore,

  /// 加载错误
  error,
}

/// 加载更多视图（对齐原项目 Line 17-107）
class LoadMoreView extends StatefulWidget {
  /// 当前状态
  final LoadMoreState state;

  /// 错误消息
  final String? errorMsg;

  /// 无更多提示文本
  final String? noMoreText;

  /// 错误提示文本
  final String? errorText;

  /// 加载颜色
  final Color? loadingColor;

  /// 文本颜色
  final Color? textColor;

  /// 点击回调
  final VoidCallback? onTap;

  const LoadMoreView({
    super.key,
    required this.state,
    this.errorMsg,
    this.noMoreText,
    this.errorText,
    this.loadingColor,
    this.textColor,
    this.onTap,
  });

  @override
  State<LoadMoreView> createState() => _LoadMoreViewState();
}

class _LoadMoreViewState extends State<LoadMoreView> {
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        if (widget.state == LoadMoreState.error && widget.errorMsg != null) {
          // 显示错误对话框（对齐原项目 Line 92-105）
          _showErrorDialog(context);
        } else {
          widget.onTap?.call();
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        alignment: Alignment.center,
        child: _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    switch (widget.state) {
      case LoadMoreState.loading:
        // 加载中（对齐原项目 Line 46-50）
        return SizedBox(
          height: 24,
          width: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: widget.loadingColor,
          ),
        );

      case LoadMoreState.noMore:
        // 无更多（对齐原项目 Line 63-73）
        return Text(
          widget.noMoreText ?? '到底了', // TODO: Res.strings.bottomLine
          style: TextStyle(
            color:
                widget.textColor ??
                Theme.of(context).textTheme.bodyMedium?.color,
          ),
        );

      case LoadMoreState.error:
        // 错误（对齐原项目 Line 75-82）
        return Text(
          widget.errorText ??
              '加载失败，点击查看详情', // TODO: '${Res.strings.errorLoadMsg}点击查看详情'
          style: TextStyle(
            color:
                widget.textColor ??
                Theme.of(context).textTheme.bodyMedium?.color,
          ),
        );
    }
  }

  void _showErrorDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('错误'), // TODO: Res.strings.error
        content: Text(widget.errorMsg ?? ''),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onTap?.call(); // 重试
            },
            child: const Text('重试'), // TODO: Res.strings.retry
          ),
        ],
      ),
    );
  }
}
