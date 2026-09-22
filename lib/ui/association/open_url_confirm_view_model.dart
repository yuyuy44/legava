/// URL 确认对话框 Notifier - 对应原项目 OpenUrlConfirmViewModel.kt (43行)
///
/// 功能：
/// - 管理 URL 确认对话框的状态
/// - 禁用/删除书源
library;

import '../../helpers/source/source_help.dart'; // SourceHelp
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'open_url_confirm_view_model.g.dart';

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
@Riverpod(keepAlive: true)
class OpenUrlConfirmViewModel extends _$OpenUrlConfirmViewModel {
  @override
  OpenUrlConfirmState build() => const OpenUrlConfirmState();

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
      // 使用 SourceHelp.enableSource 统一禁用（对应原项目 SourceHelp.enableSource）
      await SourceHelp.enableSource(
        state.sourceOrigin,
        isBookSource: state.sourceType == 1,
        enable: false,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// 删除书源
  ///
  /// 对应原项目: OpenUrlConfirmViewModel.deleteSource() L34-40
  Future<void> deleteSource() async {
    try {
      // 使用 SourceHelp.deleteSource 统一删除（对应原项目 Line 36: SourceHelp.deleteSource(sourceOrigin, sourceType)）
      await SourceHelp.deleteSource(state.sourceOrigin, state.sourceType);
    } catch (e) {
      rethrow;
    }
  }
}


