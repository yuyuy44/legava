// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_info_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书籍编辑 Notifier - 对应原 Android 项目的 BookInfoEditViewModel

@ProviderFor(BookInfoEditViewModel)
final bookInfoEditViewModelProvider = BookInfoEditViewModelProvider._();

/// 书籍编辑 Notifier - 对应原 Android 项目的 BookInfoEditViewModel
final class BookInfoEditViewModelProvider
    extends $NotifierProvider<BookInfoEditViewModel, BookInfoEditState> {
  /// 书籍编辑 Notifier - 对应原 Android 项目的 BookInfoEditViewModel
  BookInfoEditViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookInfoEditViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookInfoEditViewModelHash();

  @$internal
  @override
  BookInfoEditViewModel create() => BookInfoEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookInfoEditState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookInfoEditState>(value),
    );
  }
}

String _$bookInfoEditViewModelHash() =>
    r'e2106b5a7e1b4ab336a2017d718297612c1a879f';

/// 书籍编辑 Notifier - 对应原 Android 项目的 BookInfoEditViewModel

abstract class _$BookInfoEditViewModel extends $Notifier<BookInfoEditState> {
  BookInfoEditState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookInfoEditState, BookInfoEditState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookInfoEditState, BookInfoEditState>,
              BookInfoEditState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
