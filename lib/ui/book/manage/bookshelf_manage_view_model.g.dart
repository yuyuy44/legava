// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bookshelf_manage_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书架管理 Notifier（对应原项目 BookshelfManageViewModel）

@ProviderFor(BookshelfManageViewModel)
final bookshelfManageViewModelProvider = BookshelfManageViewModelProvider._();

/// 书架管理 Notifier（对应原项目 BookshelfManageViewModel）
final class BookshelfManageViewModelProvider
    extends $NotifierProvider<BookshelfManageViewModel, BookshelfManageState> {
  /// 书架管理 Notifier（对应原项目 BookshelfManageViewModel）
  BookshelfManageViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookshelfManageViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookshelfManageViewModelHash();

  @$internal
  @override
  BookshelfManageViewModel create() => BookshelfManageViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookshelfManageState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookshelfManageState>(value),
    );
  }
}

String _$bookshelfManageViewModelHash() =>
    r'c2c565d77ad220b863ab9f1a097cba033beb80f1';

/// 书架管理 Notifier（对应原项目 BookshelfManageViewModel）

abstract class _$BookshelfManageViewModel
    extends $Notifier<BookshelfManageState> {
  BookshelfManageState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookshelfManageState, BookshelfManageState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookshelfManageState, BookshelfManageState>,
              BookshelfManageState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
