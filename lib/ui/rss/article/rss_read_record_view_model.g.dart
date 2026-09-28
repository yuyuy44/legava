// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_read_record_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(RssReadRecordNotifier)
final rssReadRecordProvider = RssReadRecordNotifierProvider._();

final class RssReadRecordNotifierProvider
    extends $NotifierProvider<RssReadRecordNotifier, int> {
  RssReadRecordNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssReadRecordProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssReadRecordNotifierHash();

  @$internal
  @override
  RssReadRecordNotifier create() => RssReadRecordNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$rssReadRecordNotifierHash() =>
    r'4a670b346f6adc090fe997e33b685198d7145c8a';

abstract class _$RssReadRecordNotifier extends $Notifier<int> {
  int build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<int, int>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<int, int>,
              int,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
