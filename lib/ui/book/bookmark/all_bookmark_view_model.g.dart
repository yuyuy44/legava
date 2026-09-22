// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'all_bookmark_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）

@ProviderFor(AllBookmarkViewModel)
final allBookmarkViewModelProvider = AllBookmarkViewModelProvider._();

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
final class AllBookmarkViewModelProvider
    extends $NotifierProvider<AllBookmarkViewModel, AllBookmarkState> {
  /// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）
  AllBookmarkViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'allBookmarkViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$allBookmarkViewModelHash();

  @$internal
  @override
  AllBookmarkViewModel create() => AllBookmarkViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AllBookmarkState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AllBookmarkState>(value),
    );
  }
}

String _$allBookmarkViewModelHash() =>
    r'96f3b5ea0cc0220c103341e9203374cf7af480ba';

/// 所有书签 Notifier（对应原项目 AllBookmarkViewModel）

abstract class _$AllBookmarkViewModel extends $Notifier<AllBookmarkState> {
  AllBookmarkState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AllBookmarkState, AllBookmarkState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AllBookmarkState, AllBookmarkState>,
              AllBookmarkState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
