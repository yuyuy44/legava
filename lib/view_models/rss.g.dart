// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS Notifier

@ProviderFor(RssNotifier)
final rssProvider = RssNotifierProvider._();

/// RSS Notifier
final class RssNotifierProvider
    extends $NotifierProvider<RssNotifier, RssState> {
  /// RSS Notifier
  RssNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssNotifierHash();

  @$internal
  @override
  RssNotifier create() => RssNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssState>(value),
    );
  }
}

String _$rssNotifierHash() => r'37d03c837f135854895013fec54639ed515ac69d';

/// RSS Notifier

abstract class _$RssNotifier extends $Notifier<RssState> {
  RssState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssState, RssState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssState, RssState>,
              RssState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
