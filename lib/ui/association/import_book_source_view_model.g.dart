// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_book_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入书源 Notifier

@ProviderFor(ImportBookSourceViewModel)
final importBookSourceViewModelProvider = ImportBookSourceViewModelProvider._();

/// 导入书源 Notifier
final class ImportBookSourceViewModelProvider
    extends
        $NotifierProvider<ImportBookSourceViewModel, ImportBookSourceState> {
  /// 导入书源 Notifier
  ImportBookSourceViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importBookSourceViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importBookSourceViewModelHash();

  @$internal
  @override
  ImportBookSourceViewModel create() => ImportBookSourceViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportBookSourceState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportBookSourceState>(value),
    );
  }
}

String _$importBookSourceViewModelHash() =>
    r'2561d2672112a2228f3d4e270cad3081b5810f39';

/// 导入书源 Notifier

abstract class _$ImportBookSourceViewModel
    extends $Notifier<ImportBookSourceState> {
  ImportBookSourceState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportBookSourceState, ImportBookSourceState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportBookSourceState, ImportBookSourceState>,
              ImportBookSourceState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
