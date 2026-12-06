// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 搜索模型Notifier

@ProviderFor(SearchModelNotifier)
final searchModelProvider = SearchModelNotifierProvider._();

/// 搜索模型Notifier
final class SearchModelNotifierProvider
    extends $NotifierProvider<SearchModelNotifier, SearchModelState> {
  /// 搜索模型Notifier
  SearchModelNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchModelNotifierHash();

  @$internal
  @override
  SearchModelNotifier create() => SearchModelNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchModelState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchModelState>(value),
    );
  }
}

String _$searchModelNotifierHash() =>
    r'9dcb4db11a2cffc80dd6192234cbe21a14cebdf9';

/// 搜索模型Notifier

abstract class _$SearchModelNotifier extends $Notifier<SearchModelState> {
  SearchModelState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SearchModelState, SearchModelState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SearchModelState, SearchModelState>,
              SearchModelState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
