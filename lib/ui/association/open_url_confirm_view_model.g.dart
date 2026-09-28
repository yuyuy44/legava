// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'open_url_confirm_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// URL 确认对话框 Notifier

@ProviderFor(OpenUrlConfirmViewModel)
final openUrlConfirmViewModelProvider = OpenUrlConfirmViewModelFamily._();

/// URL 确认对话框 Notifier
final class OpenUrlConfirmViewModelProvider
    extends $NotifierProvider<OpenUrlConfirmViewModel, OpenUrlConfirmState> {
  /// URL 确认对话框 Notifier
  OpenUrlConfirmViewModelProvider._({
    required OpenUrlConfirmViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'openUrlConfirmViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$openUrlConfirmViewModelHash();

  @override
  String toString() {
    return r'openUrlConfirmViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  OpenUrlConfirmViewModel create() => OpenUrlConfirmViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(OpenUrlConfirmState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<OpenUrlConfirmState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is OpenUrlConfirmViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$openUrlConfirmViewModelHash() =>
    r'8b5c971ef88147b93053439d4ded30286ca84d01';

/// URL 确认对话框 Notifier

final class OpenUrlConfirmViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          OpenUrlConfirmViewModel,
          OpenUrlConfirmState,
          OpenUrlConfirmState,
          OpenUrlConfirmState,
          String
        > {
  OpenUrlConfirmViewModelFamily._()
    : super(
        retry: null,
        name: r'openUrlConfirmViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// URL 确认对话框 Notifier

  OpenUrlConfirmViewModelProvider call(String uri) =>
      OpenUrlConfirmViewModelProvider._(argument: uri, from: this);

  @override
  String toString() => r'openUrlConfirmViewModelProvider';
}

/// URL 确认对话框 Notifier

abstract class _$OpenUrlConfirmViewModel
    extends $Notifier<OpenUrlConfirmState> {
  late final _$args = ref.$arg as String;
  String get uri => _$args;

  OpenUrlConfirmState build(String uri);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<OpenUrlConfirmState, OpenUrlConfirmState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<OpenUrlConfirmState, OpenUrlConfirmState>,
              OpenUrlConfirmState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
