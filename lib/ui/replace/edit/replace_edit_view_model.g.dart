// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'replace_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 编辑替换规则 ViewModel

@ProviderFor(ReplaceEditViewModel)
final replaceEditViewModelProvider = ReplaceEditViewModelFamily._();

/// 编辑替换规则 ViewModel
final class ReplaceEditViewModelProvider
    extends $NotifierProvider<ReplaceEditViewModel, ReplaceEditState> {
  /// 编辑替换规则 ViewModel
  ReplaceEditViewModelProvider._({
    required ReplaceEditViewModelFamily super.from,
    required int? super.argument,
  }) : super(
         retry: null,
         name: r'replaceEditViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$replaceEditViewModelHash();

  @override
  String toString() {
    return r'replaceEditViewModelProvider'
        ''
        '($argument)';
  }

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

  @override
  bool operator ==(Object other) {
    return other is ReplaceEditViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$replaceEditViewModelHash() =>
    r'6f5cb99c47b073ca3cb1972a99210a462185ce1b';

/// 编辑替换规则 ViewModel

final class ReplaceEditViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ReplaceEditViewModel,
          ReplaceEditState,
          ReplaceEditState,
          ReplaceEditState,
          int?
        > {
  ReplaceEditViewModelFamily._()
    : super(
        retry: null,
        name: r'replaceEditViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 编辑替换规则 ViewModel

  ReplaceEditViewModelProvider call(int? id) =>
      ReplaceEditViewModelProvider._(argument: id, from: this);

  @override
  String toString() => r'replaceEditViewModelProvider';
}

/// 编辑替换规则 ViewModel

abstract class _$ReplaceEditViewModel extends $Notifier<ReplaceEditState> {
  late final _$args = ref.$arg as int?;
  int? get id => _$args;

  ReplaceEditState build(int? id);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
