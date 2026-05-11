/// 视图切换器接口 - 对应原项目的 ViewSwitcher.kt (29行)
///
/// 功能：定义动态布局的 4 种状态切换接口
library;

/// 视图可见性枚举（对齐原项目 Line 8-17）
enum ViewVisibility {
  /// 显示内容视图
  contentView,

  /// 显示错误视图
  errorView,

  /// 显示空视图
  emptyView,

  /// 显示进度视图
  progressView,
}

/// 视图切换器接口
abstract class ViewSwitcher {
  /// 显示错误视图
  void showErrorView(String message);

  /// 显示空视图
  void showEmptyView();

  /// 显示进度视图
  void showProgressView();

  /// 显示内容视图
  void showContentView();
}

/// 视图可见性变化监听器（对齐原项目 Line 183-186）
abstract class OnVisibilityChangeListener {
  /// 可见性变化回调
  void onVisibilityChanged(ViewVisibility visibility);
}

/// 动作接口（对齐原项目 Line 178-180）
abstract class DynamicAction {
  /// 执行动作
  void onAction(ViewSwitcher switcher);
}
