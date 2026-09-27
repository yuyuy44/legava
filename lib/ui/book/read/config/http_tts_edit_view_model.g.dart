// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'http_tts_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// HTTP TTS 编辑 ViewModel - 对应原 Android 项目的 HttpTtsEditViewModel.kt

@ProviderFor(HttpTtsEditViewModel)
final httpTtsEditViewModelProvider = HttpTtsEditViewModelProvider._();

/// HTTP TTS 编辑 ViewModel - 对应原 Android 项目的 HttpTtsEditViewModel.kt
final class HttpTtsEditViewModelProvider
    extends $NotifierProvider<HttpTtsEditViewModel, HttpTTS?> {
  /// HTTP TTS 编辑 ViewModel - 对应原 Android 项目的 HttpTtsEditViewModel.kt
  HttpTtsEditViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'httpTtsEditViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$httpTtsEditViewModelHash();

  @$internal
  @override
  HttpTtsEditViewModel create() => HttpTtsEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HttpTTS? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HttpTTS?>(value),
    );
  }
}

String _$httpTtsEditViewModelHash() =>
    r'75d8036020d15c284757083a05651344c486b41e';

/// HTTP TTS 编辑 ViewModel - 对应原 Android 项目的 HttpTtsEditViewModel.kt

abstract class _$HttpTtsEditViewModel extends $Notifier<HttpTTS?> {
  HttpTTS? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HttpTTS?, HttpTTS?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HttpTTS?, HttpTTS?>,
              HttpTTS?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
