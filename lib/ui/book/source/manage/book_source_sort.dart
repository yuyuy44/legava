/// 书源排序方式 - 对应原 Android 项目的 BookSourceSort.kt
///
/// 原项目定义: enum class BookSourceSort { Default, Name, Url, Weight, Update, Enable, Respond }
enum BookSourceSort {
  defaultSort, // 手动排序（Default）- 按 customOrder
  name, // 按名称排序（Name）
  url, // 按URL排序（Url）
  weight, // 按权重排序（Weight）
  update, // 按更新时间排序（Update）
  enable, // 按启用状态排序（Enable）
  respond, // 按响应时间排序（Respond）
}
