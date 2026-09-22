// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'group_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 分组管理 Notifier（对应原项目 GroupViewModel）

@ProviderFor(GroupViewModel)
final groupViewModelProvider = GroupViewModelProvider._();

/// 分组管理 Notifier（对应原项目 GroupViewModel）
final class GroupViewModelProvider
    extends $NotifierProvider<GroupViewModel, GroupState> {
  /// 分组管理 Notifier（对应原项目 GroupViewModel）
  GroupViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'groupViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$groupViewModelHash();

  @$internal
  @override
  GroupViewModel create() => GroupViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(GroupState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<GroupState>(value),
    );
  }
}

String _$groupViewModelHash() => r'9aba776cfcb0a254de8571f82881d4392f7275db';

/// 分组管理 Notifier（对应原项目 GroupViewModel）

abstract class _$GroupViewModel extends $Notifier<GroupState> {
  GroupState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<GroupState, GroupState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<GroupState, GroupState>,
              GroupState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
