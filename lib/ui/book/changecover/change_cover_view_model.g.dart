// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change_cover_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
///
/// 原项目关键逻辑:
///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
///   - searchSuccess 回调: 检查 !contains 后 add + trySend
///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)

@ProviderFor(ChangeCoverViewModel)
final changeCoverViewModelProvider = ChangeCoverViewModelFamily._();

/// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
///
/// 原项目关键逻辑:
///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
///   - searchSuccess 回调: 检查 !contains 后 add + trySend
///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)
final class ChangeCoverViewModelProvider
    extends $NotifierProvider<ChangeCoverViewModel, ChangeCoverState> {
  /// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
  ///
  /// 原项目关键逻辑:
  ///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
  ///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
  ///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
  ///   - searchSuccess 回调: 检查 !contains 后 add + trySend
  ///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
  ///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
  ///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
  ///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)
  ChangeCoverViewModelProvider._({
    required ChangeCoverViewModelFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'changeCoverViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$changeCoverViewModelHash();

  @override
  String toString() {
    return r'changeCoverViewModelProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  ChangeCoverViewModel create() => ChangeCoverViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChangeCoverState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChangeCoverState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ChangeCoverViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$changeCoverViewModelHash() =>
    r'ab78b6154dc383eea5080de5beb49f8e0de753e7';

/// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
///
/// 原项目关键逻辑:
///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
///   - searchSuccess 回调: 检查 !contains 后 add + trySend
///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)

final class ChangeCoverViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ChangeCoverViewModel,
          ChangeCoverState,
          ChangeCoverState,
          ChangeCoverState,
          (String, String)
        > {
  ChangeCoverViewModelFamily._()
    : super(
        retry: null,
        name: r'changeCoverViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
  ///
  /// 原项目关键逻辑:
  ///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
  ///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
  ///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
  ///   - searchSuccess 回调: 检查 !contains 后 add + trySend
  ///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
  ///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
  ///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
  ///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)

  ChangeCoverViewModelProvider call(String bookName, String bookAuthor) =>
      ChangeCoverViewModelProvider._(
        argument: (bookName, bookAuthor),
        from: this,
      );

  @override
  String toString() => r'changeCoverViewModelProvider';
}

/// 封面更换 Notifier（对应原项目 ChangeCoverViewModel）
///
/// 原项目关键逻辑:
///   - dataFlow = callbackFlow, 先从 DB 加载 searchBookDao.getEnableHasCover(name, author)
///   - defaultCover = listOf(SearchBook(originName="默认封面", coverUrl="use_default_cover"))
///   - 发送数据: defaultCover + searchBooks.sortedBy { it.originOrder }
///   - searchSuccess 回调: 检查 !contains 后 add + trySend
///   - startSearch: stopSearch -> searchBooks.clear -> upAdapter -> allEnabledPart -> search
///   - search(source): coverUrl 规则检查 -> searchBookAwait(shouldBreak={it>0}).firstOrNull()
///                     -> name/author 匹配 + coverUrl 非空 -> insert + searchSuccess
///   - threadCount = min(AppConfig.threadCount, MAX_THREAD)

abstract class _$ChangeCoverViewModel extends $Notifier<ChangeCoverState> {
  late final _$args = ref.$arg as (String, String);
  String get bookName => _$args.$1;
  String get bookAuthor => _$args.$2;

  ChangeCoverState build(String bookName, String bookAuthor);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ChangeCoverState, ChangeCoverState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ChangeCoverState, ChangeCoverState>,
              ChangeCoverState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
