/// 动态帧布局 - 对应原项目的 DynamicFrameLayout.kt (193行)
///
/// 功能：
/// - 支持 4 种视图状态切换（Content/Error/Empty/Progress）
/// - 懒加载错误视图和进度视图
/// - 支持自定义动作回调
/// - 支持可见性变化监听
library;

import 'package:material_ui/material_ui.dart';
import 'package:legava/helpers/config/theme_config.dart';

import 'view_switcher.dart';

import 'package:flutter_localization/flutter_localization.dart';

/// 动态帧布局组件
class DynamicFrameLayout extends StatefulWidget {
  /// 内容视图
  final Widget? content;

  /// 错误图标
  final Widget? errorIcon;

  /// 空状态图标
  final Widget? emptyIcon;

  /// 错误动作描述
  final String? errorActionDescription;

  /// 空状态动作描述
  final String? emptyActionDescription;

  /// 空状态描述
  final String? emptyDescription;

  /// 错误动作回调
  final DynamicAction? errorAction;

  /// 空状态动作回调
  final DynamicAction? emptyAction;

  /// 可见性变化监听器
  final OnVisibilityChangeListener? onVisibilityChangeListener;

  const DynamicFrameLayout({
    super.key,
    this.content,
    this.errorIcon,
    this.emptyIcon,
    this.errorActionDescription,
    this.emptyActionDescription,
    this.emptyDescription,
    this.errorAction,
    this.emptyAction,
    this.onVisibilityChangeListener,
  });

  @override
  State<DynamicFrameLayout> createState() => _DynamicFrameLayoutState();
}

class _DynamicFrameLayoutState extends State<DynamicFrameLayout>
    implements ViewSwitcher {
  // 当前显示的视图类型
  ViewVisibility _currentVisibility = ViewVisibility.contentView;

  // 错误视图相关（对齐原项目 Line 21-24）
  bool _errorViewInflated = false;
  String _errorMessage = '';

  // 进度视图相关（对齐原项目 Line 26-27）
  bool _progressViewInflated = false;

  @override
  void initState() {
    super.initState();
    // 默认显示内容视图
    _currentVisibility = ViewVisibility.contentView;
  }

  @override
  void showErrorView(String message) {
    setState(() {
      _currentVisibility = ViewVisibility.errorView;
      _errorMessage = message;
      _errorViewInflated = true;
    });

    // 触发动作按钮显示（对齐原项目 Line 77-83）
    _dispatchVisibilityChanged(ViewVisibility.errorView);
  }

  @override
  void showEmptyView() {
    setState(() {
      _currentVisibility = ViewVisibility.emptyView;
      _errorViewInflated = true;
    });

    _dispatchVisibilityChanged(ViewVisibility.emptyView);
  }

  @override
  void showProgressView() {
    setState(() {
      _currentVisibility = ViewVisibility.progressView;
      _progressViewInflated = true;
    });

    _dispatchVisibilityChanged(ViewVisibility.progressView);
  }

  @override
  void showContentView() {
    setState(() {
      _currentVisibility = ViewVisibility.contentView;
    });

    _dispatchVisibilityChanged(ViewVisibility.contentView);
  }

  /// 分发可见性变化事件（对齐原项目 Line 174-176）
  void _dispatchVisibilityChanged(ViewVisibility visibility) {
    widget.onVisibilityChangeListener?.onVisibilityChanged(visibility);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // 内容视图（对齐原项目 Line 29）
        if (widget.content != null)
          Offstage(
            offstage: _currentVisibility != ViewVisibility.contentView,
            child: widget.content,
          ),

        // 错误视图（懒加载，对齐原项目 Line 151-165）
        if (_errorViewInflated &&
            (_currentVisibility == ViewVisibility.errorView ||
                _currentVisibility == ViewVisibility.emptyView))
          _buildErrorView(),

        // 进度视图（懒加载，对齐原项目 Line 167-172）
        if (_progressViewInflated &&
            _currentVisibility == ViewVisibility.progressView)
          _buildProgressView(),
      ],
    );
  }

  /// 构建错误视图（对齐原项目 view_error.xml）
  Widget _buildErrorView() {
    final isError = _currentVisibility == ViewVisibility.errorView;
    final isEmpty = _currentVisibility == ViewVisibility.emptyView;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 错误/空状态图标（对齐原项目 Line 75, 100）
          if (isError && widget.errorIcon != null)
            widget.errorIcon!
          else if (isEmpty && widget.emptyIcon != null)
            widget.emptyIcon!,

          const SizedBox(height: 16),

          // 错误/空状态文本（对齐原项目 Line 74, 99）
          Text(
            isError
                ? _errorMessage
                : (widget.emptyDescription ?? 'no_data'.getString(context)),
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          // 重试按钮（对齐原项目 view_error.xml: backgroundTint="@color/accent"）
          if (isError || (isEmpty && widget.emptyActionDescription != null))
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Color(ThemeConfig.getAccentColor()),
                minimumSize: const Size(96, 36),
              ),
              onPressed: () {
                if (isError) {
                  widget.errorAction?.onAction(this);
                } else {
                  widget.emptyAction?.onAction(this);
                }
              },
              child: Text(
                isError
                    ? (widget.errorActionDescription ??
                          'dynamic_click_retry'.getString(context))
                    : (widget.emptyActionDescription ?? ''),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建进度视图（对齐原项目 view_loading.xml）
  Widget _buildProgressView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: CircularProgressIndicator(
              color: Color(ThemeConfig.getAccentColor()),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'loading'.getString(context),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
