// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_dict_rule_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入字典规则 Notifier

@ProviderFor(ImportDictRuleViewModel)
final importDictRuleViewModelProvider = ImportDictRuleViewModelProvider._();

/// 导入字典规则 Notifier
final class ImportDictRuleViewModelProvider
    extends $NotifierProvider<ImportDictRuleViewModel, ImportDictRuleState> {
  /// 导入字典规则 Notifier
  ImportDictRuleViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importDictRuleViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importDictRuleViewModelHash();

  @$internal
  @override
  ImportDictRuleViewModel create() => ImportDictRuleViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportDictRuleState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportDictRuleState>(value),
    );
  }
}

String _$importDictRuleViewModelHash() =>
    r'4559bf9f22a7f520d6c1a05c7047cabef3e4e156';

/// 导入字典规则 Notifier

abstract class _$ImportDictRuleViewModel
    extends $Notifier<ImportDictRuleState> {
  ImportDictRuleState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportDictRuleState, ImportDictRuleState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportDictRuleState, ImportDictRuleState>,
              ImportDictRuleState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
