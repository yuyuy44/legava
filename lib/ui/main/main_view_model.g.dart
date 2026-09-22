// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'main_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 主界面 ViewModel

@ProviderFor(MainViewModel)
final mainViewModelProvider = MainViewModelProvider._();

/// 主界面 ViewModel
final class MainViewModelProvider
    extends $NotifierProvider<MainViewModel, MainState> {
  /// 主界面 ViewModel
  MainViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mainViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mainViewModelHash();

  @$internal
  @override
  MainViewModel create() => MainViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MainState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MainState>(value),
    );
  }
}

String _$mainViewModelHash() => r'78928f2ff41464e797e1b3ed636c3529e677a1fa';

/// 主界面 ViewModel

abstract class _$MainViewModel extends $Notifier<MainState> {
  MainState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<MainState, MainState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<MainState, MainState>,
              MainState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
