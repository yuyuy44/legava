// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source_debug_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 订阅源调试 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。

@ProviderFor(RssSourceDebugViewModel)
final rssSourceDebugViewModelProvider = RssSourceDebugViewModelFamily._();

/// 订阅源调试 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。
final class RssSourceDebugViewModelProvider
    extends $NotifierProvider<RssSourceDebugViewModel, RssSourceDebugState> {
  /// 订阅源调试 ViewModel
  ///
  /// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。
  RssSourceDebugViewModelProvider._({
    required RssSourceDebugViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'rssSourceDebugViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$rssSourceDebugViewModelHash();

  @override
  String toString() {
    return r'rssSourceDebugViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  RssSourceDebugViewModel create() => RssSourceDebugViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSourceDebugState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSourceDebugState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RssSourceDebugViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$rssSourceDebugViewModelHash() =>
    r'6f95783d05d933100569dd998f43b5ac5c7912a6';

/// 订阅源调试 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。

final class RssSourceDebugViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          RssSourceDebugViewModel,
          RssSourceDebugState,
          RssSourceDebugState,
          RssSourceDebugState,
          String
        > {
  RssSourceDebugViewModelFamily._()
    : super(
        retry: null,
        name: r'rssSourceDebugViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 订阅源调试 ViewModel
  ///
  /// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。

  RssSourceDebugViewModelProvider call(String sourceUrl) =>
      RssSourceDebugViewModelProvider._(argument: sourceUrl, from: this);

  @override
  String toString() => r'rssSourceDebugViewModelProvider';
}

/// 订阅源调试 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，调试不同订阅源互不干扰。

abstract class _$RssSourceDebugViewModel
    extends $Notifier<RssSourceDebugState> {
  late final _$args = ref.$arg as String;
  String get sourceUrl => _$args;

  RssSourceDebugState build(String sourceUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssSourceDebugState, RssSourceDebugState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssSourceDebugState, RssSourceDebugState>,
              RssSourceDebugState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
