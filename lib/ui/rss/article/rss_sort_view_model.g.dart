// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_sort_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 排序 ViewModel

@ProviderFor(RssSortViewModel)
final rssSortViewModelProvider = RssSortViewModelProvider._();

/// RSS 排序 ViewModel
final class RssSortViewModelProvider
    extends $NotifierProvider<RssSortViewModel, RssSortState> {
  /// RSS 排序 ViewModel
  RssSortViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'rssSortViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$rssSortViewModelHash();

  @$internal
  @override
  RssSortViewModel create() => RssSortViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSortState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSortState>(value),
    );
  }
}

String _$rssSortViewModelHash() => r'd6ea6883f9c924c60982d29424e1b1a3464d6131';

/// RSS 排序 ViewModel

abstract class _$RssSortViewModel extends $Notifier<RssSortState> {
  RssSortState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssSortState, RssSortState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssSortState, RssSortState>,
              RssSortState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
