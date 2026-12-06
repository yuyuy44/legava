// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_theme_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入主题 Notifier

@ProviderFor(ImportThemeViewModel)
final importThemeViewModelProvider = ImportThemeViewModelProvider._();

/// 导入主题 Notifier
final class ImportThemeViewModelProvider
    extends $NotifierProvider<ImportThemeViewModel, ImportThemeState> {
  /// 导入主题 Notifier
  ImportThemeViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importThemeViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importThemeViewModelHash();

  @$internal
  @override
  ImportThemeViewModel create() => ImportThemeViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportThemeState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportThemeState>(value),
    );
  }
}

String _$importThemeViewModelHash() =>
    r'ab619698d195f8fe09f9171ba9137943ea9c39d6';

/// 导入主题 Notifier

abstract class _$ImportThemeViewModel extends $Notifier<ImportThemeState> {
  ImportThemeState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportThemeState, ImportThemeState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportThemeState, ImportThemeState>,
              ImportThemeState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
