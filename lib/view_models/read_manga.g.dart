// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_manga.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 漫画阅读器Notifier

@ProviderFor(ReadMangaNotifier)
final readMangaProvider = ReadMangaNotifierProvider._();

/// 漫画阅读器Notifier
final class ReadMangaNotifierProvider
    extends $NotifierProvider<ReadMangaNotifier, ReadMangaState> {
  /// 漫画阅读器Notifier
  ReadMangaNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'readMangaProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$readMangaNotifierHash();

  @$internal
  @override
  ReadMangaNotifier create() => ReadMangaNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadMangaState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadMangaState>(value),
    );
  }
}

String _$readMangaNotifierHash() => r'8471b3a19588e25389e8570ef18d56670f5b0cfe';

/// 漫画阅读器Notifier

abstract class _$ReadMangaNotifier extends $Notifier<ReadMangaState> {
  ReadMangaState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReadMangaState, ReadMangaState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReadMangaState, ReadMangaState>,
              ReadMangaState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
