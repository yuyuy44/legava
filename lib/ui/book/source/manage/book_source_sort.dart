/// 书源排序方式 - 对应原 Android 项目的 BookSourceSort.kt
enum BookSourceSort {
  name, // 按名称排序
  url, // 按URL排序
  updateTime, // 按更新时间排序
  lastUseTime, // 按最后使用时间排序
}

/// 排序方向
enum SortOrder {
  ascending, // 升序
  descending, // 降序
}
