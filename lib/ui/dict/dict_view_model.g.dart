// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dict_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 词典 ViewModel

@ProviderFor(DictViewModel)
final dictViewModelProvider = DictViewModelProvider._();

/// 词典 ViewModel
final class DictViewModelProvider
    extends $NotifierProvider<DictViewModel, DictState> {
  /// 词典 ViewModel
  DictViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dictViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dictViewModelHash();

  @$internal
  @override
  DictViewModel create() => DictViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DictState>(value),
    );
  }
}

String _$dictViewModelHash() => r'bd247ccadc740806ae2ca9e597a7784b35f1cee2';

/// 词典 ViewModel

abstract class _$DictViewModel extends $Notifier<DictState> {
  DictState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DictState, DictState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DictState, DictState>,
              DictState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
