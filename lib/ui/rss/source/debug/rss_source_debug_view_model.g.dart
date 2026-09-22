// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source_debug_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 订阅源调试 ViewModel

@ProviderFor(RssSourceDebugViewModel)
final rssSourceDebugViewModelProvider = RssSourceDebugViewModelProvider._();

/// 订阅源调试 ViewModel
final class RssSourceDebugViewModelProvider
    extends $NotifierProvider<RssSourceDebugViewModel, RssSourceDebugState> {
  /// 订阅源调试 ViewModel
  RssSourceDebugViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssSourceDebugViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssSourceDebugViewModelHash();

  @$internal
  @override
  RssSourceDebugViewModel create() => RssSourceDebugViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSourceDebugState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSourceDebugState>(value),
    );
  }
}

String _$rssSourceDebugViewModelHash() =>
    r'86d883185c598db6131f53eb2ec4bc6cf0c5bf8d';

/// 订阅源调试 ViewModel

abstract class _$RssSourceDebugViewModel
    extends $Notifier<RssSourceDebugState> {
  RssSourceDebugState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssSourceDebugState, RssSourceDebugState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssSourceDebugState, RssSourceDebugState>,
              RssSourceDebugState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
