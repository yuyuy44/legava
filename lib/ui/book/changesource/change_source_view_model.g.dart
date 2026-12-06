// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）

@ProviderFor(ChangeSourceViewModel)
final changeSourceViewModelProvider = ChangeSourceViewModelFamily._();

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）
final class ChangeSourceViewModelProvider
    extends $NotifierProvider<ChangeSourceViewModel, ChangeSourceState> {
  /// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）
  ChangeSourceViewModelProvider._({
    required ChangeSourceViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'changeSourceViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$changeSourceViewModelHash();

  @override
  String toString() {
    return r'changeSourceViewModelProvider'
        ''
        '($argument)';
  }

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

  @override
  bool operator ==(Object other) {
    return other is ChangeSourceViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$changeSourceViewModelHash() =>
    r'b94c4867d21b146eeaf8716308f385b4123d0eed';

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）

final class ChangeSourceViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ChangeSourceViewModel,
          ChangeSourceState,
          ChangeSourceState,
          ChangeSourceState,
          String
        > {
  ChangeSourceViewModelFamily._()
    : super(
        retry: null,
        name: r'changeSourceViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）

  ChangeSourceViewModelProvider call(String bookUrl) =>
      ChangeSourceViewModelProvider._(argument: bookUrl, from: this);

  @override
  String toString() => r'changeSourceViewModelProvider';
}

/// 换源 Notifier（对应原项目 ChangeBookSourceViewModel）

abstract class _$ChangeSourceViewModel extends $Notifier<ChangeSourceState> {
  late final _$args = ref.$arg as String;
  String get bookUrl => _$args;

  ChangeSourceState build(String bookUrl);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
