// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_info_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书籍详情 Notifier（对应原 Android 项目的 BookInfoViewModel）

@ProviderFor(BookInfoViewModel)
final bookInfoViewModelProvider = BookInfoViewModelProvider._();

/// 书籍详情 Notifier（对应原 Android 项目的 BookInfoViewModel）
final class BookInfoViewModelProvider
    extends $NotifierProvider<BookInfoViewModel, BookInfoState> {
  /// 书籍详情 Notifier（对应原 Android 项目的 BookInfoViewModel）
  BookInfoViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookInfoViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookInfoViewModelHash();

  @$internal
  @override
  BookInfoViewModel create() => BookInfoViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookInfoState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookInfoState>(value),
    );
  }
}

String _$bookInfoViewModelHash() => r'ab7012b4babfe212a0fd2d446a6f47c6884ab2ea';

/// 书籍详情 Notifier（对应原 Android 项目的 BookInfoViewModel）

abstract class _$BookInfoViewModel extends $Notifier<BookInfoState> {
  BookInfoState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookInfoState, BookInfoState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookInfoState, BookInfoState>,
              BookInfoState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
