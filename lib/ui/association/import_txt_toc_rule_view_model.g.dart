// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_txt_toc_rule_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入 TXT 目录规则 Notifier

@ProviderFor(ImportTxtTocRuleViewModel)
final importTxtTocRuleViewModelProvider = ImportTxtTocRuleViewModelProvider._();

/// 导入 TXT 目录规则 Notifier
final class ImportTxtTocRuleViewModelProvider
    extends
        $NotifierProvider<ImportTxtTocRuleViewModel, ImportTxtTocRuleState> {
  /// 导入 TXT 目录规则 Notifier
  ImportTxtTocRuleViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importTxtTocRuleViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importTxtTocRuleViewModelHash();

  @$internal
  @override
  ImportTxtTocRuleViewModel create() => ImportTxtTocRuleViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportTxtTocRuleState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportTxtTocRuleState>(value),
    );
  }
}

String _$importTxtTocRuleViewModelHash() =>
    r'9ab7f1a195bd89cc67db8e44403f3462fc6e85c4';

/// 导入 TXT 目录规则 Notifier

abstract class _$ImportTxtTocRuleViewModel
    extends $Notifier<ImportTxtTocRuleState> {
  ImportTxtTocRuleState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportTxtTocRuleState, ImportTxtTocRuleState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportTxtTocRuleState, ImportTxtTocRuleState>,
              ImportTxtTocRuleState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
