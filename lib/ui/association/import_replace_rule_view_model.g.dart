// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_replace_rule_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入替换规则 Notifier

@ProviderFor(ImportReplaceRuleViewModel)
final importReplaceRuleViewModelProvider =
    ImportReplaceRuleViewModelProvider._();

/// 导入替换规则 Notifier
final class ImportReplaceRuleViewModelProvider
    extends
        $NotifierProvider<ImportReplaceRuleViewModel, ImportReplaceRuleState> {
  /// 导入替换规则 Notifier
  ImportReplaceRuleViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importReplaceRuleViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importReplaceRuleViewModelHash();

  @$internal
  @override
  ImportReplaceRuleViewModel create() => ImportReplaceRuleViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportReplaceRuleState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportReplaceRuleState>(value),
    );
  }
}

String _$importReplaceRuleViewModelHash() =>
    r'ab922aebd5162ee9b13c8e023c7407a65b1ac330';

/// 导入替换规则 Notifier

abstract class _$ImportReplaceRuleViewModel
    extends $Notifier<ImportReplaceRuleState> {
  ImportReplaceRuleState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<ImportReplaceRuleState, ImportReplaceRuleState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportReplaceRuleState, ImportReplaceRuleState>,
              ImportReplaceRuleState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
