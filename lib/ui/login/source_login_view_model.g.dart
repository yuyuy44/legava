// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'source_login_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源登录 ViewModel

@ProviderFor(SourceLoginViewModel)
final sourceLoginViewModelProvider = SourceLoginViewModelProvider._();

/// 书源登录 ViewModel
final class SourceLoginViewModelProvider
    extends $NotifierProvider<SourceLoginViewModel, SourceLoginState> {
  /// 书源登录 ViewModel
  SourceLoginViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'sourceLoginViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$sourceLoginViewModelHash();

  @$internal
  @override
  SourceLoginViewModel create() => SourceLoginViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SourceLoginState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SourceLoginState>(value),
    );
  }
}

String _$sourceLoginViewModelHash() =>
    r'eae91e0ba2014c4df5d5d3c2eb6a2bac450e0acf';

/// 书源登录 ViewModel

abstract class _$SourceLoginViewModel extends $Notifier<SourceLoginState> {
  SourceLoginState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SourceLoginState, SourceLoginState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SourceLoginState, SourceLoginState>,
              SourceLoginState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
