// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'bookshelf_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书架 ViewModel（对应原项目 BookshelfViewModel）

@ProviderFor(BookshelfViewModel)
final bookshelfViewModelProvider = BookshelfViewModelProvider._();

/// 书架 ViewModel（对应原项目 BookshelfViewModel）
final class BookshelfViewModelProvider
    extends $NotifierProvider<BookshelfViewModel, BookshelfState> {
  /// 书架 ViewModel（对应原项目 BookshelfViewModel）
  BookshelfViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookshelfViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookshelfViewModelHash();

  @$internal
  @override
  BookshelfViewModel create() => BookshelfViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookshelfState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookshelfState>(value),
    );
  }
}

String _$bookshelfViewModelHash() =>
    r'e2a2a9523ceeedbec01c2cc296162cd0db66a8e8';

/// 书架 ViewModel（对应原项目 BookshelfViewModel）

abstract class _$BookshelfViewModel extends $Notifier<BookshelfState> {
  BookshelfState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookshelfState, BookshelfState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookshelfState, BookshelfState>,
              BookshelfState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
