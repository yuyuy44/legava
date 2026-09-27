// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）

@ProviderFor(ChangeSourceViewModel)
final changeSourceViewModelProvider = ChangeSourceViewModelProvider._();

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）
final class ChangeSourceViewModelProvider
    extends $NotifierProvider<ChangeSourceViewModel, ChangeSourceState> {
  /// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）
  ChangeSourceViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'changeSourceViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$changeSourceViewModelHash();

  @$internal
  @override
  ChangeSourceViewModel create() => ChangeSourceViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChangeSourceState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChangeSourceState>(value),
    );
  }
}

String _$changeSourceViewModelHash() =>
    r'9a91497838e2c8bee7ac38d1bcf5315942875428';

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）

abstract class _$ChangeSourceViewModel extends $Notifier<ChangeSourceState> {
  ChangeSourceState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ChangeSourceState, ChangeSourceState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ChangeSourceState, ChangeSourceState>,
              ChangeSourceState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
