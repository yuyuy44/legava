// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'replace_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 编辑替换规则 ViewModel

@ProviderFor(ReplaceEditViewModel)
final replaceEditViewModelProvider = ReplaceEditViewModelProvider._();

/// 编辑替换规则 ViewModel
final class ReplaceEditViewModelProvider
    extends $NotifierProvider<ReplaceEditViewModel, ReplaceEditState> {
  /// 编辑替换规则 ViewModel
  ReplaceEditViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'replaceEditViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$replaceEditViewModelHash();

  @$internal
  @override
  ReplaceEditViewModel create() => ReplaceEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReplaceEditState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReplaceEditState>(value),
    );
  }
}

String _$replaceEditViewModelHash() =>
    r'e0ab852aba923e70dea8144a0101c0df4d708c18';

/// 编辑替换规则 ViewModel

abstract class _$ReplaceEditViewModel extends $Notifier<ReplaceEditState> {
  ReplaceEditState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReplaceEditState, ReplaceEditState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReplaceEditState, ReplaceEditState>,
              ReplaceEditState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
