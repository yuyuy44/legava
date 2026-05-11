/// URL 确认对话框 Notifier - 对应原项目 OpenUrlConfirmViewModel.kt (43行)
///
/// 功能：
/// - 管理 URL 确认对话框的状态
/// - 禁用/删除书源
library;

import 'package:flutter_riverpod/legacy.dart';
import '../../data/app_database.dart';

/// URL 确认对话框状态
class OpenUrlConfirmState {
  /// URI
  final String uri;

  /// MIME 类型
  final String? mimeType;

  /// 书源 origin
  final String sourceOrigin;

  /// 书源名称
  final String sourceName;

  /// 书源类型（1=书籍, 2=RSS）
  final int sourceType;

  const OpenUrlConfirmState({
    this.uri = '',
    this.mimeType,
    this.sourceOrigin = '',
    this.sourceName = '',
    this.sourceType = 1, // SourceType.book
  });

  OpenUrlConfirmState copyWith({
    String? uri,
    String? mimeType,
    String? sourceOrigin,
    String? sourceName,
    int? sourceType,
  }) {
    return OpenUrlConfirmState(
      uri: uri ?? this.uri,
      mimeType: mimeType ?? this.mimeType,
      sourceOrigin: sourceOrigin ?? this.sourceOrigin,
      sourceName: sourceName ?? this.sourceName,
      sourceType: sourceType ?? this.sourceType,
    );
  }
}

/// URL 确认对话框 Notifier
class OpenUrlConfirmViewModel extends StateNotifier<OpenUrlConfirmState> {
  OpenUrlConfirmViewModel() : super(const OpenUrlConfirmState());

  /// 初始化数据
  void initData({
    required String uri,
    String? mimeType,
    required String sourceOrigin,
    required String sourceName,
    int sourceType = 1,
  }) {
    state = state.copyWith(
      uri: uri,
      mimeType: mimeType,
      sourceOrigin: sourceOrigin,
      sourceName: sourceName,
      sourceType: sourceType,
    );
  }

  /// 禁用书源
  ///
  /// 对应原项目: OpenUrlConfirmViewModel.disableSource() L26-32
  Future<void> disableSource() async {
    try {
      if (state.sourceType == 1) {
        // 书籍书源
        await appDb.bookSourceDao.enable(state.sourceOrigin, false);
      } else if (state.sourceType == 2) {
        // RSS 书源
        await appDb.rssSourceDao.enable(state.sourceOrigin, false);
      }
    } catch (e) {
      rethrow;
    }
  }

  /// 删除书源
  ///
  /// 对应原项目: OpenUrlConfirmViewModel.deleteSource() L34-40
  Future<void> deleteSource() async {
    try {
      if (state.sourceType == 1) {
        // 书籍书源
        await appDb.bookSourceDao.deleteByKey(state.sourceOrigin);
      } else if (state.sourceType == 2) {
        // RSS 书源
        await appDb.rssSourceDao.deleteByUrl(state.sourceOrigin);
      }
    } catch (e) {
      rethrow;
    }
  }
}

/// Provider
final openUrlConfirmProvider =
    StateNotifierProvider<OpenUrlConfirmViewModel, OpenUrlConfirmState>(
      (ref) => OpenUrlConfirmViewModel(),
    );
