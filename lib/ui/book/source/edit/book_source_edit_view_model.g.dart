// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt

@ProviderFor(BookSourceEditViewModel)
final bookSourceEditViewModelProvider = BookSourceEditViewModelProvider._();

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
final class BookSourceEditViewModelProvider
    extends $NotifierProvider<BookSourceEditViewModel, BookSourceEditState> {
  /// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
  BookSourceEditViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookSourceEditViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookSourceEditViewModelHash();

  @$internal
  @override
  BookSourceEditViewModel create() => BookSourceEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookSourceEditState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookSourceEditState>(value),
    );
  }
}

String _$bookSourceEditViewModelHash() =>
    r'31afdabb3376197ee7fd9bb1ac434248707daa4b';

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt

abstract class _$BookSourceEditViewModel
    extends $Notifier<BookSourceEditState> {
  BookSourceEditState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookSourceEditState, BookSourceEditState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookSourceEditState, BookSourceEditState>,
              BookSourceEditState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
