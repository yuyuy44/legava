// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'file_manage_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 文件管理 ViewModel

@ProviderFor(FileManageViewModel)
final fileManageViewModelProvider = FileManageViewModelProvider._();

/// 文件管理 ViewModel
final class FileManageViewModelProvider
    extends $NotifierProvider<FileManageViewModel, FileManageState> {
  /// 文件管理 ViewModel
  FileManageViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fileManageViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fileManageViewModelHash();

  @$internal
  @override
  FileManageViewModel create() => FileManageViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FileManageState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FileManageState>(value),
    );
  }
}

String _$fileManageViewModelHash() =>
    r'90cf65422dd671723f976308052b433ddaae507c';

/// 文件管理 ViewModel

abstract class _$FileManageViewModel extends $Notifier<FileManageState> {
  FileManageState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FileManageState, FileManageState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FileManageState, FileManageState>,
              FileManageState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
