/// 加载更多视图 - 对应原项目的 LoadMoreView.kt (108行)
///
/// 功能：
/// - 显示加载状态（加载中/无更多/错误）
/// - 支持点击重试
/// - 支持自定义颜色和文本
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart'; // getString 扩展方法
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/utils/app_i18n.dart';

import 'dart:async';

/// 加载更多状态枚举
enum LoadMoreState {
  /// 空闲：还有下一页，但当前**未在加载** —— 不显示任何内容
  ///
  /// 对应原项目 view_load_more.xml：rotate_loading 与 tv_text 的默认可见性
  /// 都是 invisible，即刚进入页面时 footer 是空的，转圈只在实际发起加载
  /// 之后才出现。缺少这个状态时只能用 loading 顶替，表现为底部一直转圈。
  idle,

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
      case LoadMoreState.idle:
        // 空闲：不显示（对齐原项目 view_load_more.xml 的默认 invisible）
        return const SizedBox.shrink();

      case LoadMoreState.loading:
        // 加载中（对齐原项目 view_load_more.xml: RotateLoading 36dp×36dp, margin=6dp, loading_width=2dp）
        return Padding(
          padding: const EdgeInsets.all(6),
          child: SizedBox(
            height: 36,
            width: 36,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: widget.loadingColor ?? Color(ThemeConfig.getAccentColor()),
            ),
          ),
        );

      case LoadMoreState.noMore:
        // 无更多（对齐原项目 view_load_more.xml: textSize=14sp, textColor=textColorSecondary, singleLine=true）
        return Text(
          widget.noMoreText ?? 'bottom_line'.getString(context),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: widget.textColor ?? Theme.of(context).hintColor,
          ),
        );

      case LoadMoreState.error:
        // 错误（对齐原项目 Line 75-82）
        return Text(
          // 上游 error() 把「点击查看详情」填进 error_load_msg 的 %s；
          // 本端改用 i18n 文案，避免非中文语言仍显示中文提示。
          widget.errorText ??
              AppI18n.tFormat(
                'error_load_msg',
                ['click_to_view_details'.getString(context)],
              ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 14,
            color: widget.textColor ?? Theme.of(context).hintColor,
          ),
        );
    }
  }

  void _showErrorDialog(BuildContext context) {
    unawaited(
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('error'.getString(context)),
          content: Text(widget.errorMsg ?? ''),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                widget.onTap?.call(); // 重试
              },
              child: Text('retry'.getString(context)),
            ),
          ],
        ),
      ),
    );
  }
}
