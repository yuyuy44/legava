// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'explore_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 发现页 Notifier（对应原项目 ExploreShowViewModel）

@ProviderFor(ExploreViewModel)
final exploreViewModelProvider = ExploreViewModelProvider._();

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）
final class ExploreViewModelProvider
    extends $NotifierProvider<ExploreViewModel, ExploreState> {
  /// 发现页 Notifier（对应原项目 ExploreShowViewModel）
  ExploreViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'exploreViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$exploreViewModelHash();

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
}

String _$exploreViewModelHash() => r'ef09317ca46a994cf1d4726abebc368a22e203b0';

/// 发现页 Notifier（对应原项目 ExploreShowViewModel）

abstract class _$ExploreViewModel extends $Notifier<ExploreState> {
  ExploreState build();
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
    return element.handleCreate(ref, build);
  }
}
