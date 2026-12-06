// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 订阅源管理 ViewModel
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露增删置顶置底等方法），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。

@ProviderFor(RssSourceViewModel)
final rssSourceViewModelProvider = RssSourceViewModelProvider._();

/// 订阅源管理 ViewModel
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露增删置顶置底等方法），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
final class RssSourceViewModelProvider
    extends $NotifierProvider<RssSourceViewModel, void> {
  /// 订阅源管理 ViewModel
  ///
  /// 原为 `StateNotifier<void>`：只作为服务容器（暴露增删置顶置底等方法），
  /// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
  RssSourceViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssSourceViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssSourceViewModelHash();

  @$internal
  @override
  RssSourceViewModel create() => RssSourceViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(void value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<void>(value),
    );
  }
}

String _$rssSourceViewModelHash() =>
    r'2547e1614113777b4e23c8d1f7a528a040878bda';

/// 订阅源管理 ViewModel
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露增删置顶置底等方法），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。

abstract class _$RssSourceViewModel extends $Notifier<void> {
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
