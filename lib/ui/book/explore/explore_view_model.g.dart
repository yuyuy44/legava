// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'explore_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
///
/// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
/// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
/// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
/// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
/// autoDispose 使页面关闭即释放。

@ProviderFor(ExploreViewModel)
final exploreViewModelProvider = ExploreViewModelFamily._();

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
///
/// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
/// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
/// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
/// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
/// autoDispose 使页面关闭即释放。
final class ExploreViewModelProvider
    extends $NotifierProvider<ExploreViewModel, ExploreState> {
  /// 发现页 Notifier（对应原项目 ExploreShowViewModel）
  ///
  /// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
  /// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
  /// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
  /// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
  /// autoDispose 使页面关闭即释放。
  ExploreViewModelProvider._({
    required ExploreViewModelFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'exploreViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$exploreViewModelHash();

  @override
  String toString() {
    return r'exploreViewModelProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  ExploreViewModel create() => ExploreViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ExploreState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ExploreState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ExploreViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$exploreViewModelHash() => r'b078ab5b076611fa3dc0979b8db1e223ed28f50f';

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
///
/// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
/// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
/// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
/// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
/// autoDispose 使页面关闭即释放。

final class ExploreViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ExploreViewModel,
          ExploreState,
          ExploreState,
          ExploreState,
          (String, String)
        > {
  ExploreViewModelFamily._()
    : super(
        retry: null,
        name: r'exploreViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 发现页 Notifier（对应原项目 ExploreShowViewModel）
  ///
  /// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
  /// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
  /// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
  /// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
  /// autoDispose 使页面关闭即释放。

  ExploreViewModelProvider call(String sourceUrl, String exploreUrl) =>
      ExploreViewModelProvider._(argument: (sourceUrl, exploreUrl), from: this);

  @override
  String toString() => r'exploreViewModelProvider';
}

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
///
/// 改为 family：以 (sourceUrl, exploreUrl) 为 key，不同书源或不同发现分类
/// 各自持有独立实例。原先单实例会缓存 `_bookSource`，切到另一个书源的
/// 发现分类时若不重新获取，就会**用 A 书源去请求 B 的 exploreUrl**；
/// 改为 family 后该缓存随实例隔离，天然不会跨条目复用。
/// autoDispose 使页面关闭即释放。

abstract class _$ExploreViewModel extends $Notifier<ExploreState> {
  late final _$args = ref.$arg as (String, String);
  String get sourceUrl => _$args.$1;
  String get exploreUrl => _$args.$2;

  ExploreState build(String sourceUrl, String exploreUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ExploreState, ExploreState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ExploreState, ExploreState>,
              ExploreState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
