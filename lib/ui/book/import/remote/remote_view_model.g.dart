// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'remote_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 远程书籍 Notifier - 对应原 Android 项目的 RemoteBookViewModel

@ProviderFor(RemoteBookNotifier)
final remoteBookProvider = RemoteBookNotifierProvider._();

/// 远程书籍 Notifier - 对应原 Android 项目的 RemoteBookViewModel
final class RemoteBookNotifierProvider
    extends $NotifierProvider<RemoteBookNotifier, RemoteBookState> {
  /// 远程书籍 Notifier - 对应原 Android 项目的 RemoteBookViewModel
  RemoteBookNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'remoteBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$remoteBookNotifierHash();

  @$internal
  @override
  RemoteBookNotifier create() => RemoteBookNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RemoteBookState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RemoteBookState>(value),
    );
  }
}

String _$remoteBookNotifierHash() =>
    r'ae26990104483cd2ac6bbbd57b65867caab0daf4';

/// 远程书籍 Notifier - 对应原 Android 项目的 RemoteBookViewModel

abstract class _$RemoteBookNotifier extends $Notifier<RemoteBookState> {
  RemoteBookState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RemoteBookState, RemoteBookState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RemoteBookState, RemoteBookState>,
              RemoteBookState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
