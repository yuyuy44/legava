// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'servers_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel

@ProviderFor(ServersViewModel)
final serversViewModelProvider = ServersViewModelProvider._();

/// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel
final class ServersViewModelProvider
    extends $NotifierProvider<ServersViewModel, List<Server>> {
  /// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel
  ServersViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'serversViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$serversViewModelHash();

  @$internal
  @override
  ServersViewModel create() => ServersViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(List<Server> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<List<Server>>(value),
    );
  }
}

String _$serversViewModelHash() => r'8bb6bbe3a0500a8a8ed75891b3082cc091c06c99';

/// 服务器列表 Notifier - 对应原 Android 项目的 ServersViewModel

abstract class _$ServersViewModel extends $Notifier<List<Server>> {
  List<Server> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<List<Server>, List<Server>>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<List<Server>, List<Server>>,
              List<Server>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
