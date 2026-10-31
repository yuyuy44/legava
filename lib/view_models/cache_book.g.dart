// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'cache_book.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 缓存服务 Notifier（对应原项目 CacheBook object）
///
/// 对齐原项目 `object CacheBook` 单例语义：通过 [instance] 静态 getter
/// 暴露当前活动实例，供 MainViewModel、ReadBookNotifier 等模块共享状态。

@ProviderFor(CacheBookNotifier)
final cacheBookProvider = CacheBookNotifierProvider._();

/// 缓存服务 Notifier（对应原项目 CacheBook object）
///
/// 对齐原项目 `object CacheBook` 单例语义：通过 [instance] 静态 getter
/// 暴露当前活动实例，供 MainViewModel、ReadBookNotifier 等模块共享状态。
final class CacheBookNotifierProvider
    extends $NotifierProvider<CacheBookNotifier, CacheBookState> {
  /// 缓存服务 Notifier（对应原项目 CacheBook object）
  ///
  /// 对齐原项目 `object CacheBook` 单例语义：通过 [instance] 静态 getter
  /// 暴露当前活动实例，供 MainViewModel、ReadBookNotifier 等模块共享状态。
  CacheBookNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'cacheBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$cacheBookNotifierHash();

  @$internal
  @override
  CacheBookNotifier create() => CacheBookNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(CacheBookState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<CacheBookState>(value),
    );
  }
}

String _$cacheBookNotifierHash() => r'da2776a0565bea9e8bfa4a402356b3ce842fca33';

/// 缓存服务 Notifier（对应原项目 CacheBook object）
///
/// 对齐原项目 `object CacheBook` 单例语义：通过 [instance] 静态 getter
/// 暴露当前活动实例，供 MainViewModel、ReadBookNotifier 等模块共享状态。

abstract class _$CacheBookNotifier extends $Notifier<CacheBookState> {
  CacheBookState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<CacheBookState, CacheBookState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<CacheBookState, CacheBookState>,
              CacheBookState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
