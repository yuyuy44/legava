// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_book.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 本地书籍Notifier

@ProviderFor(LocalBookNotifier)
final localBookProvider = LocalBookNotifierProvider._();

/// 本地书籍Notifier
final class LocalBookNotifierProvider
    extends $NotifierProvider<LocalBookNotifier, LocalBookState> {
  /// 本地书籍Notifier
  LocalBookNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'localBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$localBookNotifierHash();

  @$internal
  @override
  LocalBookNotifier create() => LocalBookNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(LocalBookState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<LocalBookState>(value),
    );
  }
}

String _$localBookNotifierHash() => r'04a753d5cf4852897786e570b7e43b5992be7a2e';

/// 本地书籍Notifier

abstract class _$LocalBookNotifier extends $Notifier<LocalBookState> {
  LocalBookState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<LocalBookState, LocalBookState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<LocalBookState, LocalBookState>,
              LocalBookState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
