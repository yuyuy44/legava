// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bookmark_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）

@ProviderFor(BookmarkViewModel)
final bookmarkViewModelProvider = BookmarkViewModelProvider._();

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
final class BookmarkViewModelProvider
    extends $NotifierProvider<BookmarkViewModel, BookmarkState> {
  /// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
  BookmarkViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookmarkViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookmarkViewModelHash();

  @$internal
  @override
  BookmarkViewModel create() => BookmarkViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookmarkState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookmarkState>(value),
    );
  }
}

String _$bookmarkViewModelHash() => r'f1b9b8d48305042bc20267a6ce25fc642751838f';

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）

abstract class _$BookmarkViewModel extends $Notifier<BookmarkState> {
  BookmarkState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookmarkState, BookmarkState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookmarkState, BookmarkState>,
              BookmarkState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
