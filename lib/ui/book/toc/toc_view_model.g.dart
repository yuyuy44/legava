// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'toc_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 目录页 Notifier（对应原项目 TocViewModel）

@ProviderFor(TocNotifier)
final tocProvider = TocNotifierProvider._();

/// 目录页 Notifier（对应原项目 TocViewModel）
final class TocNotifierProvider
    extends $NotifierProvider<TocNotifier, TocState> {
  /// 目录页 Notifier（对应原项目 TocViewModel）
  TocNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'tocProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$tocNotifierHash();

  @$internal
  @override
  TocNotifier create() => TocNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TocState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TocState>(value),
    );
  }
}

String _$tocNotifierHash() => r'47c14a4bc3b50b7112df9a254a761499c59a6104';

/// 目录页 Notifier（对应原项目 TocViewModel）

abstract class _$TocNotifier extends $Notifier<TocState> {
  TocState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TocState, TocState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TocState, TocState>,
              TocState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
