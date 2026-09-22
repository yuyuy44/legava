// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_debug_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源调试 Notifier

@ProviderFor(BookSourceDebugNotifier)
final bookSourceDebugProvider = BookSourceDebugNotifierProvider._();

/// 书源调试 Notifier
final class BookSourceDebugNotifierProvider
    extends $NotifierProvider<BookSourceDebugNotifier, BookSourceDebugState> {
  /// 书源调试 Notifier
  BookSourceDebugNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'bookSourceDebugProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$bookSourceDebugNotifierHash();

  @$internal
  @override
  BookSourceDebugNotifier create() => BookSourceDebugNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookSourceDebugState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookSourceDebugState>(value),
    );
  }
}

String _$bookSourceDebugNotifierHash() =>
    r'90cda9703d7588d68bf375ec3a1170ecf10ac6e4';

/// 书源调试 Notifier

abstract class _$BookSourceDebugNotifier
    extends $Notifier<BookSourceDebugState> {
  BookSourceDebugState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookSourceDebugState, BookSourceDebugState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookSourceDebugState, BookSourceDebugState>,
              BookSourceDebugState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
