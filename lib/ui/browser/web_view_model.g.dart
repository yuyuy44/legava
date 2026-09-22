// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'web_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// WebView ViewModel - 对应原 Android 项目的 WebViewModel.kt

@ProviderFor(WebViewModel)
final webViewModelProvider = WebViewModelProvider._();

/// WebView ViewModel - 对应原 Android 项目的 WebViewModel.kt
final class WebViewModelProvider
    extends $NotifierProvider<WebViewModel, WebViewState> {
  /// WebView ViewModel - 对应原 Android 项目的 WebViewModel.kt
  WebViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'webViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$webViewModelHash();

  @$internal
  @override
  WebViewModel create() => WebViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WebViewState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WebViewState>(value),
    );
  }
}

String _$webViewModelHash() => r'70274c1146d67b8f70396a712d3f7b26376b2416';

/// WebView ViewModel - 对应原 Android 项目的 WebViewModel.kt

abstract class _$WebViewModel extends $Notifier<WebViewState> {
  WebViewState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<WebViewState, WebViewState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<WebViewState, WebViewState>,
              WebViewState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
