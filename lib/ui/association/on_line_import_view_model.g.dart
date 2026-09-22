// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'on_line_import_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 在线导入 ViewModel

@ProviderFor(OnLineImportViewModel)
final onLineImportViewModelProvider = OnLineImportViewModelProvider._();

/// 在线导入 ViewModel
final class OnLineImportViewModelProvider
    extends $NotifierProvider<OnLineImportViewModel, OnLineImportState> {
  /// 在线导入 ViewModel
  OnLineImportViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'onLineImportViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$onLineImportViewModelHash();

  @$internal
  @override
  OnLineImportViewModel create() => OnLineImportViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OnLineImportState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OnLineImportState>(value),
    );
  }
}

String _$onLineImportViewModelHash() =>
    r'269a25c73e64b0723a90898a151c9cf4f5299bf9';

/// 在线导入 ViewModel

abstract class _$OnLineImportViewModel extends $Notifier<OnLineImportState> {
  OnLineImportState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OnLineImportState, OnLineImportState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OnLineImportState, OnLineImportState>,
              OnLineImportState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
