// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'source_login_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源登录 ViewModel
/// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
/// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。

@ProviderFor(SourceLoginViewModel)
final sourceLoginViewModelProvider = SourceLoginViewModelFamily._();

/// 书源登录 ViewModel
/// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
/// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。
final class SourceLoginViewModelProvider
    extends $NotifierProvider<SourceLoginViewModel, SourceLoginState> {
  /// 书源登录 ViewModel
  /// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
  /// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。
  SourceLoginViewModelProvider._({
    required SourceLoginViewModelFamily super.from,
    required (String, String) super.argument,
  }) : super(
         retry: null,
         name: r'sourceLoginViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$sourceLoginViewModelHash();

  @override
  String toString() {
    return r'sourceLoginViewModelProvider'
        ''
        '$argument';
  }

  @$internal
  @override
  SourceLoginViewModel create() => SourceLoginViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SourceLoginState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SourceLoginState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is SourceLoginViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$sourceLoginViewModelHash() =>
    r'5953cf89077fea1d25b8d77af1ddf1ddcb6aa1b5';

/// 书源登录 ViewModel
/// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
/// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。

final class SourceLoginViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          SourceLoginViewModel,
          SourceLoginState,
          SourceLoginState,
          SourceLoginState,
          (String, String)
        > {
  SourceLoginViewModelFamily._()
    : super(
        retry: null,
        name: r'sourceLoginViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 书源登录 ViewModel
  /// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
  /// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。

  SourceLoginViewModelProvider call(String key, String type) =>
      SourceLoginViewModelProvider._(argument: (key, type), from: this);

  @override
  String toString() => r'sourceLoginViewModelProvider';
}

/// 书源登录 ViewModel
/// 改为 family：以 (源标识, 源类型) 为 key，每个源一份独立实例与 state，
/// 换一个源登录不会残留上一个源的信息。autoDispose 使页面关闭即释放。

abstract class _$SourceLoginViewModel extends $Notifier<SourceLoginState> {
  late final _$args = ref.$arg as (String, String);
  String get key => _$args.$1;
  String get type => _$args.$2;

  SourceLoginState build(String key, String type);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<SourceLoginState, SourceLoginState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<SourceLoginState, SourceLoginState>,
              SourceLoginState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
