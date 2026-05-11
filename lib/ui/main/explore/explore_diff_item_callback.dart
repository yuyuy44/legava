/// 发现页差异项回调 - 对应原 Android 项目的 ExploreDiffItemCallBack.kt
library;

import 'explore_adapter.dart';

/// 发现页差异项回调
///
/// 用于 RecyclerView 的高效更新（对应原项目的 DiffUtil.ItemCallback）
class ExploreDiffItemCallBack {
  /// 判断两个项是否是同一个对象
  ///
  /// 对应原项目: areItemsTheSame
  static bool areItemsTheSame(BookSourceItem oldItem, BookSourceItem newItem) {
    return oldItem == newItem;
  }

  /// 判断两个项的内容是否相同
  ///
  /// 对应原项目: areContentsTheSame
  static bool areContentsTheSame(
    BookSourceItem oldItem,
    BookSourceItem newItem,
  ) {
    return oldItem.bookSourceName == newItem.bookSourceName;
  }
}
