// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'verification_code_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 验证码对话框 Notifier

@ProviderFor(VerificationCodeViewModel)
final verificationCodeViewModelProvider = VerificationCodeViewModelFamily._();

/// 验证码对话框 Notifier
final class VerificationCodeViewModelProvider
    extends
        $NotifierProvider<VerificationCodeViewModel, VerificationCodeState> {
  /// 验证码对话框 Notifier
  VerificationCodeViewModelProvider._({
    required VerificationCodeViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'verificationCodeViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$verificationCodeViewModelHash();

  @override
  String toString() {
    return r'verificationCodeViewModelProvider'
        ''
        '($argument)';
  }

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

  @override
  bool operator ==(Object other) {
    return other is VerificationCodeViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$verificationCodeViewModelHash() =>
    r'c9dad72b3b98c863fb7d467d80a6579abe0df14a';

/// 验证码对话框 Notifier

final class VerificationCodeViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          VerificationCodeViewModel,
          VerificationCodeState,
          VerificationCodeState,
          VerificationCodeState,
          String
        > {
  VerificationCodeViewModelFamily._()
    : super(
        retry: null,
        name: r'verificationCodeViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 验证码对话框 Notifier

  VerificationCodeViewModelProvider call(String imageUrl) =>
      VerificationCodeViewModelProvider._(argument: imageUrl, from: this);

  @override
  String toString() => r'verificationCodeViewModelProvider';
}

/// 验证码对话框 Notifier

abstract class _$VerificationCodeViewModel
    extends $Notifier<VerificationCodeState> {
  late final _$args = ref.$arg as String;
  String get imageUrl => _$args;

  VerificationCodeState build(String imageUrl);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
