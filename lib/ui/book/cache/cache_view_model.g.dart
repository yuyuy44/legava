// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cache_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 缓存管理 Notifier（对应原项目 CacheViewModel）

@ProviderFor(CacheViewModel)
final cacheViewModelProvider = CacheViewModelProvider._();

/// 缓存管理 Notifier（对应原项目 CacheViewModel）
final class CacheViewModelProvider
    extends $NotifierProvider<CacheViewModel, CacheState> {
  /// 缓存管理 Notifier（对应原项目 CacheViewModel）
  CacheViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cacheViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cacheViewModelHash();

  @$internal
  @override
  CacheViewModel create() => CacheViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CacheState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CacheState>(value),
    );
  }
}

String _$cacheViewModelHash() => r'0578428ff4107069d8675afb92bda0bd8e434c2e';

/// 缓存管理 Notifier（对应原项目 CacheViewModel）

abstract class _$CacheViewModel extends $Notifier<CacheState> {
  CacheState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CacheState, CacheState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CacheState, CacheState>,
              CacheState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
