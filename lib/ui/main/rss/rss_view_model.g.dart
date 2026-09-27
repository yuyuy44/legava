// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS ViewModel

@ProviderFor(RssViewModel)
final rssViewModelProvider = RssViewModelProvider._();

/// RSS ViewModel
final class RssViewModelProvider
    extends $NotifierProvider<RssViewModel, RssState> {
  /// RSS ViewModel
  RssViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssViewModelHash();

  @$internal
  @override
  RssViewModel create() => RssViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssState>(value),
    );
  }
}

String _$rssViewModelHash() => r'8421b20032b5af5a8d22afe4707f47f672075765';

/// RSS ViewModel

abstract class _$RssViewModel extends $Notifier<RssState> {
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
