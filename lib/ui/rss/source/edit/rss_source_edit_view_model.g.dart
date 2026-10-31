// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_source_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 订阅源编辑 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
/// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。

@ProviderFor(RssSourceEditViewModel)
final rssSourceEditViewModelProvider = RssSourceEditViewModelFamily._();

/// 订阅源编辑 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
/// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。
final class RssSourceEditViewModelProvider
    extends $NotifierProvider<RssSourceEditViewModel, RssSourceEditState> {
  /// 订阅源编辑 ViewModel
  ///
  /// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
  /// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。
  RssSourceEditViewModelProvider._({
    required RssSourceEditViewModelFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'rssSourceEditViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$rssSourceEditViewModelHash();

  @override
  String toString() {
    return r'rssSourceEditViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  RssSourceEditViewModel create() => RssSourceEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSourceEditState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSourceEditState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RssSourceEditViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$rssSourceEditViewModelHash() =>
    r'1e585b0add38927e7b56bcef0f256adb1e60fc2a';

/// 订阅源编辑 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
/// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。

final class RssSourceEditViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          RssSourceEditViewModel,
          RssSourceEditState,
          RssSourceEditState,
          RssSourceEditState,
          String?
        > {
  RssSourceEditViewModelFamily._()
    : super(
        retry: null,
        name: r'rssSourceEditViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 订阅源编辑 ViewModel
  ///
  /// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
  /// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。

  RssSourceEditViewModelProvider call(String? sourceUrl) =>
      RssSourceEditViewModelProvider._(argument: sourceUrl, from: this);

  @override
  String toString() => r'rssSourceEditViewModelProvider';
}

/// 订阅源编辑 ViewModel
///
/// 改为 family：以 sourceUrl 为 key，每个源一份独立实例与 state，
/// 编辑 B 源不会先渲染出 A 源的字段。autoDispose 使页面关闭即释放。

abstract class _$RssSourceEditViewModel extends $Notifier<RssSourceEditState> {
  late final _$args = ref.$arg as String?;
  String? get sourceUrl => _$args;

  RssSourceEditState build(String? sourceUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssSourceEditState, RssSourceEditState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssSourceEditState, RssSourceEditState>,
              RssSourceEditState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
