/// 发现页差异项回调 - 对应原 Android 项目的 ExploreDiffItemCallBack.kt
library;

import 'package:legava_flutter/data/entities/book_source_part.dart';

/// 发现页差异项回调
///
/// 用于列表的高效更新（对应原项目的 DiffUtil.ItemCallback）
class ExploreDiffItemCallBack {
  /// 判断两个项是否是同一个对象
  ///
  /// 对应原项目: areItemsTheSame
  static bool areItemsTheSame(BookSourcePart oldItem, BookSourcePart newItem) {
    return oldItem.bookSourceUrl == newItem.bookSourceUrl;
  }

  /// 判断两个项的内容是否相同
  ///
  /// 对应原项目: areContentsTheSame
  static bool areContentsTheSame(
    BookSourcePart oldItem,
    BookSourcePart newItem,
  ) {
    return oldItem.bookSourceName == newItem.bookSourceName &&
        oldItem.bookSourceGroup == newItem.bookSourceGroup &&
        oldItem.enabled == newItem.enabled &&
        oldItem.enabledExplore == newItem.enabledExplore &&
        oldItem.customOrder == newItem.customOrder;
  }
}
