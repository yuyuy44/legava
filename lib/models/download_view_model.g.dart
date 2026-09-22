// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'download_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 下载状态管理器（对应原项目 DownloadService）

@ProviderFor(DownloadViewModel)
final downloadViewModelProvider = DownloadViewModelProvider._();

/// 下载状态管理器（对应原项目 DownloadService）
final class DownloadViewModelProvider
    extends $NotifierProvider<DownloadViewModel, DownloadState> {
  /// 下载状态管理器（对应原项目 DownloadService）
  DownloadViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'downloadViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$downloadViewModelHash();

  @$internal
  @override
  DownloadViewModel create() => DownloadViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DownloadState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DownloadState>(value),
    );
  }
}

String _$downloadViewModelHash() => r'9533b789b19afdeb2ac587ae046e8fe82434ec52';

/// 下载状态管理器（对应原项目 DownloadService）

abstract class _$DownloadViewModel extends $Notifier<DownloadState> {
  DownloadState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DownloadState, DownloadState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DownloadState, DownloadState>,
              DownloadState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
