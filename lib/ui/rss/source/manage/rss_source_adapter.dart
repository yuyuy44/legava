/// 订阅源适配器回调接口 - 对应原项目 RssSourceAdapter.kt 中的 CallBack 接口
///
/// 注意：原项目 RssSourceAdapter.kt 是 RecyclerView 适配器，Flutter 翻译直接在
/// RssSourceActivity 中通过 ReorderableListView.builder 内联构建列表项，
/// 因此不需要单独的 Adapter widget。仅保留 CallBack 接口用于 Activity 实现。
library;

import 'package:legava_flutter/data/entities/rss_source.dart';

/// 订阅源适配器回调接口
/// 对应原项目 RssSourceAdapter.CallBack（Line 238-246）
abstract class RssSourceCallback {
  /// 编辑源（对应原项目 edit）
  void onEdit(RssSource source);

  /// 删除源（对应原项目 del）
  void onDelete(RssSource source);

  /// 切换启用状态（对应原项目 update）
  void onToggleEnabled(RssSource source);

  /// 置顶（对应原项目 toTop）
  void onToTop(RssSource source);

  /// 置底（对应原项目 toBottom）
  void onToBottom(RssSource source);
}
