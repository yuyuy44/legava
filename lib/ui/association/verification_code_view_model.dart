/// 验证码对话框 Notifier - 对应原项目 VerificationCodeViewModel.kt (38行)
///
/// 功能：
/// - 管理验证码对话框的状态
/// - 禁用/删除书源
library;

import '../../helpers/source/source_help.dart'; // SourceHelp
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'verification_code_view_model.g.dart';

/// 验证码对话框状态
class VerificationCodeState {
  /// 图片 URL
  final String imageUrl;

  /// 书源 origin
  final String sourceOrigin;

  /// 书源名称
  final String sourceName;

  /// 书源类型（1=书籍, 2=RSS）
  final int sourceType;

  const VerificationCodeState({
    this.imageUrl = '',
    this.sourceOrigin = '',
    this.sourceName = '',
    this.sourceType = 1, // SourceType.book
  });

  VerificationCodeState copyWith({
    String? imageUrl,
    String? sourceOrigin,
    String? sourceName,
    int? sourceType,
  }) {
    return VerificationCodeState(
      imageUrl: imageUrl ?? this.imageUrl,
      sourceOrigin: sourceOrigin ?? this.sourceOrigin,
      sourceName: sourceName ?? this.sourceName,
      sourceType: sourceType ?? this.sourceType,
    );
  }
}

/// 验证码对话框 Notifier
@Riverpod(keepAlive: true)
class VerificationCodeViewModel extends _$VerificationCodeViewModel {
  @override
  VerificationCodeState build() => const VerificationCodeState();

  /// 初始化数据
  void initData({
    required String imageUrl,
    required String sourceOrigin,
    required String sourceName,
    int sourceType = 1,
  }) {
    state = state.copyWith(
      imageUrl: imageUrl,
      sourceOrigin: sourceOrigin,
      sourceName: sourceName,
      sourceType: sourceType,
    );
  }

  /// 禁用书源
  ///
  /// 对应原项目: VerificationCodeViewModel.disableSource() L21-27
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
  /// 对应原项目: VerificationCodeViewModel.deleteSource() L29-35
  Future<void> deleteSource() async {
    try {
      // 使用 SourceHelp.deleteSource 统一删除（对应原项目 Line 31: SourceHelp.deleteSource(sourceOrigin, sourceType)）
      await SourceHelp.deleteSource(state.sourceOrigin, state.sourceType);
    } catch (e) {
      rethrow;
    }
  }
}


