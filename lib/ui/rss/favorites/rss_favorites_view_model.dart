/// RSS 收藏 ViewModel - 对应原项目的 RssFavoritesViewModel.kt
library;

import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'rss_favorites_view_model.g.dart';

/// RSS 收藏 ViewModel（空实现，与原项目一致）
///
/// 原为 `StateNotifier<void>`：`void` 状态表示"只作为服务容器、不持有状态"。
/// 迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
@Riverpod(keepAlive: true)
class RssFavoritesViewModel extends _$RssFavoritesViewModel {
  @override
  void build() {}
}
