// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_book.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 阅读器Notifier

@ProviderFor(ReadBookNotifier)
final readBookProvider = ReadBookNotifierProvider._();

/// 阅读器Notifier
final class ReadBookNotifierProvider
    extends $NotifierProvider<ReadBookNotifier, ReadBookState> {
  /// 阅读器Notifier
  ReadBookNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'readBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$readBookNotifierHash();

  @$internal
  @override
  ReadBookNotifier create() => ReadBookNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadBookState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadBookState>(value),
    );
  }
}

String _$readBookNotifierHash() => r'949a5483a7dfb18fbd443d8ad73bf82df877f9f4';

/// 阅读器Notifier

abstract class _$ReadBookNotifier extends $Notifier<ReadBookState> {
  ReadBookState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReadBookState, ReadBookState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReadBookState, ReadBookState>,
              ReadBookState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
