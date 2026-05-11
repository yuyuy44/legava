/// RSS 源编辑 ViewModel - 对应原项目的 RssSourceEditViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';

/// RSS 源编辑 ViewModel
class RssSourceEditViewModel extends StateNotifier<void> {
  RssSource? editingSource;

  RssSourceEditViewModel() : super(null);

  /// 加载源进行编辑
  Future<void> loadSource(String sourceUrl) async {
    editingSource = await appDb.rssSourceDao.getByKey(sourceUrl);
  }

  /// 保存源
  Future<void> saveSource(RssSource source) async {
    await appDb.rssSourceDao.insert(source);
  }

  /// 测试源
  Future<bool> testSource(RssSource source) async {
    // TODO: 实现测试逻辑
    return true;
  }
}

final rssSourceEditViewModelProvider =
    StateNotifierProvider<RssSourceEditViewModel, void>((ref) {
      return RssSourceEditViewModel();
    });
