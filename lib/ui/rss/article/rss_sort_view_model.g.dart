// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'rss_sort_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 排序 ViewModel
/// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
/// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。

@ProviderFor(RssSortViewModel)
final rssSortViewModelProvider = RssSortViewModelFamily._();

/// RSS 排序 ViewModel
/// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
/// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。
final class RssSortViewModelProvider
    extends $NotifierProvider<RssSortViewModel, RssSortState> {
  /// RSS 排序 ViewModel
  /// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
  /// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。
  RssSortViewModelProvider._({
    required RssSortViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'rssSortViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$rssSortViewModelHash();

  @override
  String toString() {
    return r'rssSortViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  RssSortViewModel create() => RssSortViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(RssSortState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<RssSortState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is RssSortViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$rssSortViewModelHash() => r'e17c3ff9801ffec47aece5493839d6c2982d970a';

/// RSS 排序 ViewModel
/// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
/// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。

final class RssSortViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          RssSortViewModel,
          RssSortState,
          RssSortState,
          RssSortState,
          String
        > {
  RssSortViewModelFamily._()
    : super(
        retry: null,
        name: r'rssSortViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// RSS 排序 ViewModel
  /// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
  /// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。

  RssSortViewModelProvider call(String url) =>
      RssSortViewModelProvider._(argument: url, from: this);

  @override
  String toString() => r'rssSortViewModelProvider';
}

/// RSS 排序 ViewModel
/// 改为 family：以源地址为 key，每个订阅源一份独立实例与 state，
/// 切换到另一个源时不会残留上一个源的分类与布局。autoDispose 使页面关闭即释放。

abstract class _$RssSortViewModel extends $Notifier<RssSortState> {
  late final _$args = ref.$arg as String;
  String get url => _$args;

  RssSortState build(String url);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<RssSortState, RssSortState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<RssSortState, RssSortState>,
              RssSortState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
