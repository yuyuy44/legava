/// RSS 的 JS 扩展动作（对齐原项目 RssJsExtensions.kt）
///
/// 导航与弹窗属于表现层，模型层不应反向依赖 UI（否则 models 会牵动具体页面，
/// 既破坏分层也让单元测试难以构造）。这里只声明接口，由 UI 层实现后注入。
library;

abstract class RssJsActions {
  /// 全局注入点：由 UI 层在启动时设置
  static RssJsActions? instance;

  /// 打开搜索页（对应原项目 SearchActivity.start(activity, key)）。
  ///
  /// 书源简介里 `java.open('search', key, title, origin)` 带了目标源时应只搜
  /// 该源，避免跨书源搜索时其它源的脚本输出/失败消息刷屏。
  void searchBook(
    String key, {
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  });

  /// 弹出加入书架对话框（对应原项目 AddToBookshelfDialog(bookUrl)）
  void addBook(String bookUrl);

  /// 查看图片（对应原项目 PhotoDialog(src, sourceKey)）
  void showPhoto(String src, {String? sourceOrigin});

  /// `java.open(name, url, title, origin)`（对应上游 RssJsExtensions.open）
  ///
  /// [name] 动作：`login` / `sort` / `rss` / `search` / `explore`
  /// [url] 目标地址（search 时为关键词，explore 时为发现页地址）
  /// [title] 标题
  /// [origin] 目标源地址；为空时用当前源
  /// [currentSourceKey] / [currentSourceType] 当前源（`bookSource` / `rssSource`）
  void openJava(
    String name, {
    String? url,
    String? title,
    String? origin,
    String? currentSourceKey,
    String? currentSourceType,
  });
}
