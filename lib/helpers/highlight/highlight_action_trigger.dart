/// 高亮（标注/规则高亮）的唤起方式
///
/// 对应原项目 AppConfig.highlightActionTrigger 的四个取值
/// （click / longPress / doubleTap / off）。
library;

enum HighlightActionTrigger {
  /// 单击唤起（默认）
  click,

  /// 长按唤起（单击不再触发，便于与翻页/选区共存）
  longPress,

  /// 双击唤起
  doubleTap,

  /// 关闭：正文里的高亮不再响应点击
  off;

  static HighlightActionTrigger fromValue(String? value) {
    switch (value) {
      case 'longPress':
        return HighlightActionTrigger.longPress;
      case 'doubleTap':
        return HighlightActionTrigger.doubleTap;
      case 'off':
        return HighlightActionTrigger.off;
      default:
        return HighlightActionTrigger.click;
    }
  }

  String get value => name;

  bool get acceptsSingleTap =>
      this == HighlightActionTrigger.click;
  bool get acceptsLongPress =>
      this == HighlightActionTrigger.longPress || this == HighlightActionTrigger.click;
}
