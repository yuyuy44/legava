// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_articles_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 文章 ViewModel
///
/// 改为 family：以 sortUrl 为 key。
///
/// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
/// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
/// 在某个分类翻页时实际加载的是另一个分类的下一页。

@ProviderFor(RssArticlesViewModel)
final rssArticlesViewModelProvider = RssArticlesViewModelFamily._();

/// RSS 文章 ViewModel
///
/// 改为 family：以 sortUrl 为 key。
///
/// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
/// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
/// 在某个分类翻页时实际加载的是另一个分类的下一页。
final class RssArticlesViewModelProvider
    extends $NotifierProvider<RssArticlesViewModel, RssArticlesState> {
  /// RSS 文章 ViewModel
  ///
  /// 改为 family：以 sortUrl 为 key。
  ///
  /// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
  /// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
  /// 在某个分类翻页时实际加载的是另一个分类的下一页。
  RssArticlesViewModelProvider._({
    required RssArticlesViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'rssArticlesViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$rssArticlesViewModelHash();

  @override
  String toString() {
    return r'rssArticlesViewModelProvider'
        ''
        '($argument)';
  }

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

  @override
  bool operator ==(Object other) {
    return other is RssArticlesViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$rssArticlesViewModelHash() =>
    r'534e0acaf6e26ef5dea260c16a9b1917a1a101a0';

/// RSS 文章 ViewModel
///
/// 改为 family：以 sortUrl 为 key。
///
/// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
/// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
/// 在某个分类翻页时实际加载的是另一个分类的下一页。

final class RssArticlesViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          RssArticlesViewModel,
          RssArticlesState,
          RssArticlesState,
          RssArticlesState,
          String
        > {
  RssArticlesViewModelFamily._()
    : super(
        retry: null,
        name: r'rssArticlesViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// RSS 文章 ViewModel
  ///
  /// 改为 family：以 sortUrl 为 key。
  ///
  /// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
  /// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
  /// 在某个分类翻页时实际加载的是另一个分类的下一页。

  RssArticlesViewModelProvider call(String sortUrl) =>
      RssArticlesViewModelProvider._(argument: sortUrl, from: this);

  @override
  String toString() => r'rssArticlesViewModelProvider';
}

/// RSS 文章 ViewModel
///
/// 改为 family：以 sortUrl 为 key。
///
/// 此前多分类源的**所有分类页共用一个实例**，而 init() 会覆盖 sortName/sortUrl，
/// loadMore 又依赖实例上的 nextPageUrl 与 order。于是后初始化的分类会覆盖先前的，
/// 在某个分类翻页时实际加载的是另一个分类的下一页。

abstract class _$RssArticlesViewModel extends $Notifier<RssArticlesState> {
  late final _$args = ref.$arg as String;
  String get sortUrl => _$args;

  RssArticlesState build(String sortUrl);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
