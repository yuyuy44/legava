// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'open_url_confirm_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// URL 确认对话框 Notifier

@ProviderFor(OpenUrlConfirmViewModel)
final openUrlConfirmViewModelProvider = OpenUrlConfirmViewModelProvider._();

/// URL 确认对话框 Notifier
final class OpenUrlConfirmViewModelProvider
    extends $NotifierProvider<OpenUrlConfirmViewModel, OpenUrlConfirmState> {
  /// URL 确认对话框 Notifier
  OpenUrlConfirmViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'openUrlConfirmViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$openUrlConfirmViewModelHash();

  @$internal
  @override
  OpenUrlConfirmViewModel create() => OpenUrlConfirmViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OpenUrlConfirmState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OpenUrlConfirmState>(value),
    );
  }
}

String _$openUrlConfirmViewModelHash() =>
    r'a1447602ca964e6ff34ba534061d26be52c7e47c';

/// URL 确认对话框 Notifier

abstract class _$OpenUrlConfirmViewModel
    extends $Notifier<OpenUrlConfirmState> {
  OpenUrlConfirmState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OpenUrlConfirmState, OpenUrlConfirmState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OpenUrlConfirmState, OpenUrlConfirmState>,
              OpenUrlConfirmState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
