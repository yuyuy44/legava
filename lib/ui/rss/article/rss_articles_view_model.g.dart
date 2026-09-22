// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_articles_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 文章 ViewModel

@ProviderFor(RssArticlesViewModel)
final rssArticlesViewModelProvider = RssArticlesViewModelProvider._();

/// RSS 文章 ViewModel
final class RssArticlesViewModelProvider
    extends $NotifierProvider<RssArticlesViewModel, RssArticlesState> {
  /// RSS 文章 ViewModel
  RssArticlesViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssArticlesViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssArticlesViewModelHash();

  @$internal
  @override
  RssArticlesViewModel create() => RssArticlesViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssArticlesState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssArticlesState>(value),
    );
  }
}

String _$rssArticlesViewModelHash() =>
    r'59341c99e346c441e404d7c7c4128ff84e737fd9';

/// RSS 文章 ViewModel

abstract class _$RssArticlesViewModel extends $Notifier<RssArticlesState> {
  RssArticlesState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssArticlesState, RssArticlesState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssArticlesState, RssArticlesState>,
              RssArticlesState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
