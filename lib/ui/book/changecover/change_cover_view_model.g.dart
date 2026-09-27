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
final changeCoverViewModelProvider = ChangeCoverViewModelProvider._();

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
  ChangeCoverViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'changeCoverViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$changeCoverViewModelHash();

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
}

String _$changeCoverViewModelHash() =>
    r'12e49302e01bab3b6c0da5cd53f2ad2e785cf629';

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
  ChangeCoverState build();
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
    return element.handleCreate(ref, build);
  }
}
