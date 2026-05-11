/// RSS 收藏 ViewModel - 对应原项目的 RssFavoritesViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';

/// RSS 收藏 ViewModel（空实现，与原项目一致）
class RssFavoritesViewModel extends StateNotifier<void> {
  RssFavoritesViewModel() : super(null);
}

final rssFavoritesViewModelProvider =
    StateNotifierProvider<RssFavoritesViewModel, void>((ref) {
      return RssFavoritesViewModel();
    });
