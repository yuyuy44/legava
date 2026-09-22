// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_rss_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 阅读 ViewModel

@ProviderFor(ReadRssViewModel)
final readRssViewModelProvider = ReadRssViewModelProvider._();

/// RSS 阅读 ViewModel
final class ReadRssViewModelProvider
    extends $NotifierProvider<ReadRssViewModel, ReadRssState> {
  /// RSS 阅读 ViewModel
  ReadRssViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'readRssViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$readRssViewModelHash();

  @$internal
  @override
  ReadRssViewModel create() => ReadRssViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadRssState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadRssState>(value),
    );
  }
}

String _$readRssViewModelHash() => r'c222c29fc131c17172c2885afb84913decdb3d69';

/// RSS 阅读 ViewModel

abstract class _$ReadRssViewModel extends $Notifier<ReadRssState> {
  ReadRssState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReadRssState, ReadRssState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReadRssState, ReadRssState>,
              ReadRssState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
