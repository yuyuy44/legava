// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 订阅源编辑 ViewModel

@ProviderFor(RssSourceEditViewModel)
final rssSourceEditViewModelProvider = RssSourceEditViewModelProvider._();

/// 订阅源编辑 ViewModel
final class RssSourceEditViewModelProvider
    extends $NotifierProvider<RssSourceEditViewModel, RssSourceEditState> {
  /// 订阅源编辑 ViewModel
  RssSourceEditViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssSourceEditViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssSourceEditViewModelHash();

  @$internal
  @override
  RssSourceEditViewModel create() => RssSourceEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSourceEditState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSourceEditState>(value),
    );
  }
}

String _$rssSourceEditViewModelHash() =>
    r'288ade51456204082da33f4e84965e13ea3ea058';

/// 订阅源编辑 ViewModel

abstract class _$RssSourceEditViewModel extends $Notifier<RssSourceEditState> {
  RssSourceEditState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssSourceEditState, RssSourceEditState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssSourceEditState, RssSourceEditState>,
              RssSourceEditState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
