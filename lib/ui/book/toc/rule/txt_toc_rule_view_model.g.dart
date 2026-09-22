// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'txt_toc_rule_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// TXT 目录规则 Notifier - 对应原 Android 项目的 TxtTocRuleViewModel.kt

@ProviderFor(TxtTocRuleViewModel)
final txtTocRuleViewModelProvider = TxtTocRuleViewModelProvider._();

/// TXT 目录规则 Notifier - 对应原 Android 项目的 TxtTocRuleViewModel.kt
final class TxtTocRuleViewModelProvider
    extends $NotifierProvider<TxtTocRuleViewModel, TxtTocRuleState> {
  /// TXT 目录规则 Notifier - 对应原 Android 项目的 TxtTocRuleViewModel.kt
  TxtTocRuleViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'txtTocRuleViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$txtTocRuleViewModelHash();

  @$internal
  @override
  TxtTocRuleViewModel create() => TxtTocRuleViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TxtTocRuleState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TxtTocRuleState>(value),
    );
  }
}

String _$txtTocRuleViewModelHash() =>
    r'dbff411ab064199a1598ff973d310861b1b22a07';

/// TXT 目录规则 Notifier - 对应原 Android 项目的 TxtTocRuleViewModel.kt

abstract class _$TxtTocRuleViewModel extends $Notifier<TxtTocRuleState> {
  TxtTocRuleState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TxtTocRuleState, TxtTocRuleState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TxtTocRuleState, TxtTocRuleState>,
              TxtTocRuleState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
