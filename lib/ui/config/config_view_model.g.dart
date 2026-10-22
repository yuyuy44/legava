// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'config_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 配置 ViewModel

@ProviderFor(ConfigViewModel)
final configViewModelProvider = ConfigViewModelProvider._();

/// 配置 ViewModel
final class ConfigViewModelProvider
    extends $NotifierProvider<ConfigViewModel, ConfigState> {
  /// 配置 ViewModel
  ConfigViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'configViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$configViewModelHash();

  @$internal
  @override
  ConfigViewModel create() => ConfigViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ConfigState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ConfigState>(value),
    );
  }
}

String _$configViewModelHash() => r'9222b5f3ae5587d01f541434c65014094d936de6';

/// 配置 ViewModel

abstract class _$ConfigViewModel extends $Notifier<ConfigState> {
  ConfigState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ConfigState, ConfigState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ConfigState, ConfigState>,
              ConfigState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
