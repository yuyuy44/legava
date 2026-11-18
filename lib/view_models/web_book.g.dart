// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'web_book.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 网络书籍Notifier

@ProviderFor(WebBookNotifier)
final webBookProvider = WebBookNotifierProvider._();

/// 网络书籍Notifier
final class WebBookNotifierProvider
    extends $NotifierProvider<WebBookNotifier, WebBookState> {
  /// 网络书籍Notifier
  WebBookNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'webBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$webBookNotifierHash();

  @$internal
  @override
  WebBookNotifier create() => WebBookNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WebBookState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WebBookState>(value),
    );
  }
}

String _$webBookNotifierHash() => r'0f04ac743622b708b4cb446cbe779b8a6b49328a';

/// 网络书籍Notifier

abstract class _$WebBookNotifier extends $Notifier<WebBookState> {
  WebBookState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<WebBookState, WebBookState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<WebBookState, WebBookState>,
              WebBookState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
