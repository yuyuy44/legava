// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'explore_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 发现页 ViewModel
///
/// 对应原项目 ExploreViewModel + ExploreFragment 中的数据逻辑

@ProviderFor(ExploreViewModel)
final exploreViewModelProvider = ExploreViewModelProvider._();

/// 发现页 ViewModel
///
/// 对应原项目 ExploreViewModel + ExploreFragment 中的数据逻辑
final class ExploreViewModelProvider
    extends $NotifierProvider<ExploreViewModel, ExploreState> {
  /// 发现页 ViewModel
  ///
  /// 对应原项目 ExploreViewModel + ExploreFragment 中的数据逻辑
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

String _$exploreViewModelHash() => r'521e9d2bd76c3099020ce75a529b56270e16bdb9';

/// 发现页 ViewModel
///
/// 对应原项目 ExploreViewModel + ExploreFragment 中的数据逻辑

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
