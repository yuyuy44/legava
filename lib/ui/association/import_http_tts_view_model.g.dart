// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_http_tts_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入 HTTP TTS Notifier

@ProviderFor(ImportHttpTtsViewModel)
final importHttpTtsViewModelProvider = ImportHttpTtsViewModelProvider._();

/// 导入 HTTP TTS Notifier
final class ImportHttpTtsViewModelProvider
    extends $NotifierProvider<ImportHttpTtsViewModel, ImportHttpTtsState> {
  /// 导入 HTTP TTS Notifier
  ImportHttpTtsViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importHttpTtsViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importHttpTtsViewModelHash();

  @$internal
  @override
  ImportHttpTtsViewModel create() => ImportHttpTtsViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportHttpTtsState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportHttpTtsState>(value),
    );
  }
}

String _$importHttpTtsViewModelHash() =>
    r'7519f17670199c4a4e9d4a8d98c314df07bb3cfb';

/// 导入 HTTP TTS Notifier

abstract class _$ImportHttpTtsViewModel extends $Notifier<ImportHttpTtsState> {
  ImportHttpTtsState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportHttpTtsState, ImportHttpTtsState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportHttpTtsState, ImportHttpTtsState>,
              ImportHttpTtsState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
