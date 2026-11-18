// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'replace_rule_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 替换规则 ViewModel
///
/// 职责收敛后本类只负责：订阅数据源 → 维护 UI 状态 → 把领域操作委派给
/// [ReplaceRuleRepository] → 捕获异常并转成用户可读的 i18n 文案。
/// 排序/分组等纯领域计算已下沉至 Repository，不在 ViewModel 内做算术。

@ProviderFor(ReplaceRuleViewModel)
final replaceRuleViewModelProvider = ReplaceRuleViewModelProvider._();

/// 替换规则 ViewModel
///
/// 职责收敛后本类只负责：订阅数据源 → 维护 UI 状态 → 把领域操作委派给
/// [ReplaceRuleRepository] → 捕获异常并转成用户可读的 i18n 文案。
/// 排序/分组等纯领域计算已下沉至 Repository，不在 ViewModel 内做算术。
final class ReplaceRuleViewModelProvider
    extends $NotifierProvider<ReplaceRuleViewModel, ReplaceRuleState> {
  /// 替换规则 ViewModel
  ///
  /// 职责收敛后本类只负责：订阅数据源 → 维护 UI 状态 → 把领域操作委派给
  /// [ReplaceRuleRepository] → 捕获异常并转成用户可读的 i18n 文案。
  /// 排序/分组等纯领域计算已下沉至 Repository，不在 ViewModel 内做算术。
  ReplaceRuleViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'replaceRuleViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$replaceRuleViewModelHash();

  @$internal
  @override
  ReplaceRuleViewModel create() => ReplaceRuleViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReplaceRuleState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReplaceRuleState>(value),
    );
  }
}

String _$replaceRuleViewModelHash() =>
    r'dff7c477cc07947df8ff4ed7b55cdad81de16c8c';

/// 替换规则 ViewModel
///
/// 职责收敛后本类只负责：订阅数据源 → 维护 UI 状态 → 把领域操作委派给
/// [ReplaceRuleRepository] → 捕获异常并转成用户可读的 i18n 文案。
/// 排序/分组等纯领域计算已下沉至 Repository，不在 ViewModel 内做算术。

abstract class _$ReplaceRuleViewModel extends $Notifier<ReplaceRuleState> {
  ReplaceRuleState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReplaceRuleState, ReplaceRuleState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReplaceRuleState, ReplaceRuleState>,
              ReplaceRuleState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
