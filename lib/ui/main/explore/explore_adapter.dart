/// 发现页适配器 - 对应原 Android 项目的 ExploreAdapter.kt
///
/// 此文件保留用于兼容性，实际展开/折叠逻辑已集成到 explore_page.dart 中
library;

import 'package:legado_flutter/data/entities/book_source_part.dart';

/// 发现页适配器回调接口
///
/// 对应原项目 ExploreAdapter.CallBack
abstract class ExploreAdapterCallback {
  /// 滚动到指定位置
  void scrollTo(int pos);

  /// 打开发现分类
  void openExplore(String sourceUrl, String title, String? exploreUrl);

  /// 编辑书源
  void editSource(String sourceUrl);

  /// 置顶书源
  void toTop(BookSourcePart source);

  /// 删除书源
  void deleteSource(BookSourcePart source);

  /// 搜索书源
  void searchBook(BookSourcePart source);
}
