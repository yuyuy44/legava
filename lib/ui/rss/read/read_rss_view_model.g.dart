// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_rss_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// RSS 阅读 ViewModel
///
/// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
/// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
/// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
/// 页面存在期间不会被回收。

@ProviderFor(ReadRssViewModel)
final readRssViewModelProvider = ReadRssViewModelFamily._();

/// RSS 阅读 ViewModel
///
/// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
/// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
/// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
/// 页面存在期间不会被回收。
final class ReadRssViewModelProvider
    extends $NotifierProvider<ReadRssViewModel, ReadRssState> {
  /// RSS 阅读 ViewModel
  ///
  /// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
  /// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
  /// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
  /// 页面存在期间不会被回收。
  ReadRssViewModelProvider._({
    required ReadRssViewModelFamily super.from,
    required (String, String?) super.argument,
  }) : super(
         retry: null,
         name: r'readRssViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$readRssViewModelHash();

  @override
  String toString() {
    return r'readRssViewModelProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  ReadRssViewModel create() => ReadRssViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadRssState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadRssState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ReadRssViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$readRssViewModelHash() => r'b69b0ad5ffaa216920a2caf058caac2cafd3b144';

/// RSS 阅读 ViewModel
///
/// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
/// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
/// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
/// 页面存在期间不会被回收。

final class ReadRssViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ReadRssViewModel,
          ReadRssState,
          ReadRssState,
          ReadRssState,
          (String, String?)
        > {
  ReadRssViewModelFamily._()
    : super(
        retry: null,
        name: r'readRssViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// RSS 阅读 ViewModel
  ///
  /// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
  /// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
  /// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
  /// 页面存在期间不会被回收。

  ReadRssViewModelProvider call(String origin, String? link) =>
      ReadRssViewModelProvider._(argument: (origin, link), from: this);

  @override
  String toString() => r'readRssViewModelProvider';
}

/// RSS 阅读 ViewModel
///
/// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
/// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
/// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
/// 页面存在期间不会被回收。

abstract class _$ReadRssViewModel extends $Notifier<ReadRssState> {
  late final _$args = ref.$arg as (String, String?);
  String get origin => _$args.$1;
  String? get link => _$args.$2;

  ReadRssState build(String origin, String? link);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReadRssState, ReadRssState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReadRssState, ReadRssState>,
              ReadRssState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
