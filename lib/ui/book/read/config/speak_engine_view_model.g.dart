// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'speak_engine_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 朗读引擎 ViewModel - 对应原 Android 项目的 SpeakEngineViewModel.kt
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露 getSysEngines / importDefault），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。

@ProviderFor(SpeakEngineViewModel)
final speakEngineViewModelProvider = SpeakEngineViewModelProvider._();

/// 朗读引擎 ViewModel - 对应原 Android 项目的 SpeakEngineViewModel.kt
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露 getSysEngines / importDefault），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
final class SpeakEngineViewModelProvider
    extends $NotifierProvider<SpeakEngineViewModel, void> {
  /// 朗读引擎 ViewModel - 对应原 Android 项目的 SpeakEngineViewModel.kt
  ///
  /// 原为 `StateNotifier<void>`：只作为服务容器（暴露 getSysEngines / importDefault），
  /// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
  SpeakEngineViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'speakEngineViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$speakEngineViewModelHash();

  @$internal
  @override
  SpeakEngineViewModel create() => SpeakEngineViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$speakEngineViewModelHash() =>
    r'b605c8a40b6409688793293945d560d0a72c9d83';

/// 朗读引擎 ViewModel - 对应原 Android 项目的 SpeakEngineViewModel.kt
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露 getSysEngines / importDefault），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。

abstract class _$SpeakEngineViewModel extends $Notifier<void> {
  void build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<void, void>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<void, void>,
              void,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
