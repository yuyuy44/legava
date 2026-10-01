/// RSS 的 JS 扩展动作（对齐原项目 RssJsExtensions.kt L16-22）
///
/// 导航与弹窗属于表现层，模型层不应反向依赖 UI（否则 models 会牵动具体页面，
/// 既破坏分层也让单元测试难以构造）。这里只声明接口，由 UI 层实现后注入。
library;

abstract class RssJsActions {
  /// 全局注入点：由 UI 层在启动时设置
  static RssJsActions? instance;

  /// 打开搜索页（对应原项目 SearchActivity.start(activity, key)）
  void searchBook(String key);

  /// 弹出加入书架对话框（对应原项目 AddToBookshelfDialog(bookUrl)）
  void addBook(String bookUrl);
}
