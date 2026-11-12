// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'search_content_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
///（全文搜索的命中结果可能很大）。

@ProviderFor(SearchContentNotifier)
final searchContentProvider = SearchContentNotifierFamily._();

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
///（全文搜索的命中结果可能很大）。
final class SearchContentNotifierProvider
    extends $NotifierProvider<SearchContentNotifier, SearchContentState> {
  /// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
  ///
  /// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
  /// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
  ///（全文搜索的命中结果可能很大）。
  SearchContentNotifierProvider._({
    required SearchContentNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'searchContentProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$searchContentNotifierHash();

  @override
  String toString() {
    return r'searchContentProvider'
        ''
        '($argument)';
  }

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

  @override
  bool operator ==(Object other) {
    return other is SearchContentNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$searchContentNotifierHash() =>
    r'73f895c6675da16d8c6306b1dc9d592761b99832';

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
///（全文搜索的命中结果可能很大）。

final class SearchContentNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          SearchContentNotifier,
          SearchContentState,
          SearchContentState,
          SearchContentState,
          String
        > {
  SearchContentNotifierFamily._()
    : super(
        retry: null,
        name: r'searchContentProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
  ///
  /// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
  /// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
  ///（全文搜索的命中结果可能很大）。

  SearchContentNotifierProvider call(String bookUrl) =>
      SearchContentNotifierProvider._(argument: bookUrl, from: this);

  @override
  String toString() => r'searchContentProvider';
}

/// 全文搜索 Notifier（对应原项目 SearchContentViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书搜索不会残留上一本的结果与进度。autoDispose 使页面关闭即释放
///（全文搜索的命中结果可能很大）。

abstract class _$SearchContentNotifier extends $Notifier<SearchContentState> {
  late final _$args = ref.$arg as String;
  String get bookUrl => _$args;

  SearchContentState build(String bookUrl);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
