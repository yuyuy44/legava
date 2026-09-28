// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dict_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 词典 ViewModel

@ProviderFor(DictViewModel)
final dictViewModelProvider = DictViewModelFamily._();

/// 词典 ViewModel
final class DictViewModelProvider
    extends $NotifierProvider<DictViewModel, DictState> {
  /// 词典 ViewModel
  DictViewModelProvider._({
    required DictViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'dictViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$dictViewModelHash();

  @override
  String toString() {
    return r'dictViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  DictViewModel create() => DictViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DictState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DictState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DictViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$dictViewModelHash() => r'edd727fbe394924964a56b43b9ac41e016192b6f';

/// 词典 ViewModel

final class DictViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          DictViewModel,
          DictState,
          DictState,
          DictState,
          String
        > {
  DictViewModelFamily._()
    : super(
        retry: null,
        name: r'dictViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 词典 ViewModel

  DictViewModelProvider call(String word) =>
      DictViewModelProvider._(argument: word, from: this);

  @override
  String toString() => r'dictViewModelProvider';
}

/// 词典 ViewModel

abstract class _$DictViewModel extends $Notifier<DictState> {
  late final _$args = ref.$arg as String;
  String get word => _$args;

  DictState build(String word);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DictState, DictState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DictState, DictState>,
              DictState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
