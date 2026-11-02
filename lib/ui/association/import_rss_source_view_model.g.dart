// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_rss_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入订阅源 Notifier

@ProviderFor(ImportRssSourceViewModel)
final importRssSourceViewModelProvider = ImportRssSourceViewModelProvider._();

/// 导入订阅源 Notifier
final class ImportRssSourceViewModelProvider
    extends $NotifierProvider<ImportRssSourceViewModel, ImportRssSourceState> {
  /// 导入订阅源 Notifier
  ImportRssSourceViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importRssSourceViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importRssSourceViewModelHash();

  @$internal
  @override
  ImportRssSourceViewModel create() => ImportRssSourceViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportRssSourceState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportRssSourceState>(value),
    );
  }
}

String _$importRssSourceViewModelHash() =>
    r'5cb353a9e4d0c2fedcdf80aa79105d85cfce56cc';

/// 导入订阅源 Notifier

abstract class _$ImportRssSourceViewModel
    extends $Notifier<ImportRssSourceState> {
  ImportRssSourceState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportRssSourceState, ImportRssSourceState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportRssSourceState, ImportRssSourceState>,
              ImportRssSourceState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
