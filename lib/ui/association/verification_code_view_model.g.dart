// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'verification_code_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 验证码对话框 Notifier

@ProviderFor(VerificationCodeViewModel)
final verificationCodeViewModelProvider = VerificationCodeViewModelProvider._();

/// 验证码对话框 Notifier
final class VerificationCodeViewModelProvider
    extends
        $NotifierProvider<VerificationCodeViewModel, VerificationCodeState> {
  /// 验证码对话框 Notifier
  VerificationCodeViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'verificationCodeViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$verificationCodeViewModelHash();

  @$internal
  @override
  VerificationCodeViewModel create() => VerificationCodeViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(VerificationCodeState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<VerificationCodeState>(value),
    );
  }
}

String _$verificationCodeViewModelHash() =>
    r'fa6bb791a10864f5742069024816412b584d2815';

/// 验证码对话框 Notifier

abstract class _$VerificationCodeViewModel
    extends $Notifier<VerificationCodeState> {
  VerificationCodeState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<VerificationCodeState, VerificationCodeState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<VerificationCodeState, VerificationCodeState>,
              VerificationCodeState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
