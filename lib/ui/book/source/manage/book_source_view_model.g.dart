// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源管理 Notifier（对应原项目 BookSourceViewModel）

@ProviderFor(BookSourceManageNotifier)
final bookSourceManageProvider = BookSourceManageNotifierProvider._();

/// 书源管理 Notifier（对应原项目 BookSourceViewModel）
final class BookSourceManageNotifierProvider
    extends $NotifierProvider<BookSourceManageNotifier, BookSourceManageState> {
  /// 书源管理 Notifier（对应原项目 BookSourceViewModel）
  BookSourceManageNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookSourceManageProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookSourceManageNotifierHash();

  @$internal
  @override
  BookSourceManageNotifier create() => BookSourceManageNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookSourceManageState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookSourceManageState>(value),
    );
  }
}

String _$bookSourceManageNotifierHash() =>
    r'288ef87e953d61aeaf5b5e2434dbd88e4c4a1fdb';

/// 书源管理 Notifier（对应原项目 BookSourceViewModel）

abstract class _$BookSourceManageNotifier
    extends $Notifier<BookSourceManageState> {
  BookSourceManageState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookSourceManageState, BookSourceManageState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookSourceManageState, BookSourceManageState>,
              BookSourceManageState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
