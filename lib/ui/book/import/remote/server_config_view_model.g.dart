// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'server_config_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
///
/// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
/// 注解式 family 的写法是让 `build()` 直接接收 family 参数。

@ProviderFor(ServerConfigViewModel)
final serverConfigViewModelProvider = ServerConfigViewModelFamily._();

/// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
///
/// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
/// 注解式 family 的写法是让 `build()` 直接接收 family 参数。
final class ServerConfigViewModelProvider
    extends $NotifierProvider<ServerConfigViewModel, ServerConfigState> {
  /// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
  ///
  /// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
  /// 注解式 family 的写法是让 `build()` 直接接收 family 参数。
  ServerConfigViewModelProvider._({
    required ServerConfigViewModelFamily super.from,
    required int? super.argument,
  }) : super(
         retry: null,
         name: r'serverConfigViewModelProvider',
         isAutoDispose: false,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$serverConfigViewModelHash();

  @override
  String toString() {
    return r'serverConfigViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  ServerConfigViewModel create() => ServerConfigViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ServerConfigState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ServerConfigState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is ServerConfigViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$serverConfigViewModelHash() =>
    r'683b1e1de863f84fbdf697ca70d02b03212b361a';

/// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
///
/// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
/// 注解式 family 的写法是让 `build()` 直接接收 family 参数。

final class ServerConfigViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ServerConfigViewModel,
          ServerConfigState,
          ServerConfigState,
          ServerConfigState,
          int?
        > {
  ServerConfigViewModelFamily._()
    : super(
        retry: null,
        name: r'serverConfigViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: false,
      );

  /// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
  ///
  /// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
  /// 注解式 family 的写法是让 `build()` 直接接收 family 参数。

  ServerConfigViewModelProvider call(int? id) =>
      ServerConfigViewModelProvider._(argument: id, from: this);

  @override
  String toString() => r'serverConfigViewModelProvider';
}

/// 服务器配置 Notifier - 对应原 Android 项目的 ServerConfigViewModel
///
/// 原来是 family provider（`StateNotifierProvider.family<..., int?>`）。
/// 注解式 family 的写法是让 `build()` 直接接收 family 参数。

abstract class _$ServerConfigViewModel extends $Notifier<ServerConfigState> {
  late final _$args = ref.$arg as int?;
  int? get id => _$args;

  ServerConfigState build(int? id);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ServerConfigState, ServerConfigState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ServerConfigState, ServerConfigState>,
              ServerConfigState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
