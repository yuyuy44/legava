// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_favorites_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 收藏 ViewModel（空实现，与原项目一致）
///
/// 原为 `StateNotifier<void>`：`void` 状态表示"只作为服务容器、不持有状态"。
/// 迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。

@ProviderFor(RssFavoritesViewModel)
final rssFavoritesViewModelProvider = RssFavoritesViewModelProvider._();

/// RSS 收藏 ViewModel（空实现，与原项目一致）
///
/// 原为 `StateNotifier<void>`：`void` 状态表示"只作为服务容器、不持有状态"。
/// 迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
final class RssFavoritesViewModelProvider
    extends $NotifierProvider<RssFavoritesViewModel, void> {
  /// RSS 收藏 ViewModel（空实现，与原项目一致）
  ///
  /// 原为 `StateNotifier<void>`：`void` 状态表示"只作为服务容器、不持有状态"。
  /// 迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
  RssFavoritesViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssFavoritesViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssFavoritesViewModelHash();

  @$internal
  @override
  RssFavoritesViewModel create() => RssFavoritesViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$rssFavoritesViewModelHash() =>
    r'f31397801716bdd02e55c81630f71e717ce3ee0a';

/// RSS 收藏 ViewModel（空实现，与原项目一致）
///
/// 原为 `StateNotifier<void>`：`void` 状态表示"只作为服务容器、不持有状态"。
/// 迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。

abstract class _$RssFavoritesViewModel extends $Notifier<void> {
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
