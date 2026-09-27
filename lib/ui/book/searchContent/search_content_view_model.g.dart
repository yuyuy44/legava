// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_content_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）

@ProviderFor(SearchContentNotifier)
final searchContentProvider = SearchContentNotifierProvider._();

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
final class SearchContentNotifierProvider
    extends $NotifierProvider<SearchContentNotifier, SearchContentState> {
  /// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
  SearchContentNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'searchContentProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$searchContentNotifierHash();

  @$internal
  @override
  SearchContentNotifier create() => SearchContentNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SearchContentState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SearchContentState>(value),
    );
  }
}

String _$searchContentNotifierHash() =>
    r'fdb5fb8718586e9a060eea467d722a4fbf94fc3f';

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）

abstract class _$SearchContentNotifier extends $Notifier<SearchContentState> {
  SearchContentState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SearchContentState, SearchContentState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SearchContentState, SearchContentState>,
              SearchContentState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
