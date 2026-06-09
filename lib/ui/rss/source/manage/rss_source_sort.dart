/// RSS 源排序方式 - 对应原 Android 项目的 RSS 源排序选项
///
/// 原项目 rss_source.xml 无独立排序菜单，但参照 book_source.xml 的排序逻辑，
/// RSS 源支持：手动排序、名称排序、URL排序、启用状态排序
enum RssSourceSort {
  defaultSort, // 手动排序（Default）- 按 customOrder
  name, // 按名称排序（Name）
  url, // 按URL排序（Url）
  enable, // 按启用状态排序（Enable）
}
