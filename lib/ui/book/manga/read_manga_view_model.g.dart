// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_manga_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 漫画阅读 Notifier（对应原项目 ReadMangaViewModel）

@ProviderFor(ReadMangaViewModel)
final readMangaViewModelProvider = ReadMangaViewModelProvider._();

/// 漫画阅读 Notifier（对应原项目 ReadMangaViewModel）
final class ReadMangaViewModelProvider
    extends $NotifierProvider<ReadMangaViewModel, ReadMangaState> {
  /// 漫画阅读 Notifier（对应原项目 ReadMangaViewModel）
  ReadMangaViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'readMangaViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$readMangaViewModelHash();

  @$internal
  @override
  ReadMangaViewModel create() => ReadMangaViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadMangaState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadMangaState>(value),
    );
  }
}

String _$readMangaViewModelHash() =>
    r'0d479020e8a7e8b30ff57b44178e447380a64680';

/// 漫画阅读 Notifier（对应原项目 ReadMangaViewModel）

abstract class _$ReadMangaViewModel extends $Notifier<ReadMangaState> {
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
