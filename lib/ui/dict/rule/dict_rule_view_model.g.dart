// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dict_rule_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 词典规则 ViewModel

@ProviderFor(DictRuleViewModel)
final dictRuleViewModelProvider = DictRuleViewModelProvider._();

/// 词典规则 ViewModel
final class DictRuleViewModelProvider
    extends $NotifierProvider<DictRuleViewModel, DictRuleState> {
  /// 词典规则 ViewModel
  DictRuleViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'dictRuleViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$dictRuleViewModelHash();

  @$internal
  @override
  DictRuleViewModel create() => DictRuleViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictRuleState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DictRuleState>(value),
    );
  }
}

String _$dictRuleViewModelHash() => r'2327a096c979b6a72e9fd0f0c5c1aa1dc5f3ae26';

/// 词典规则 ViewModel

abstract class _$DictRuleViewModel extends $Notifier<DictRuleState> {
  DictRuleState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DictRuleState, DictRuleState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DictRuleState, DictRuleState>,
              DictRuleState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
