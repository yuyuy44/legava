// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'file_association_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 文件关联 ViewModel

@ProviderFor(FileAssociationViewModel)
final fileAssociationViewModelProvider = FileAssociationViewModelProvider._();

/// 文件关联 ViewModel
final class FileAssociationViewModelProvider
    extends $NotifierProvider<FileAssociationViewModel, FileAssociationState> {
  /// 文件关联 ViewModel
  FileAssociationViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'fileAssociationViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$fileAssociationViewModelHash();

  @$internal
  @override
  FileAssociationViewModel create() => FileAssociationViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FileAssociationState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FileAssociationState>(value),
    );
  }
}

String _$fileAssociationViewModelHash() =>
    r'cd4942a8577f6d8c5f052d75e2a2c3dfc33bda6b';

/// 文件关联 ViewModel

abstract class _$FileAssociationViewModel
    extends $Notifier<FileAssociationState> {
  FileAssociationState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FileAssociationState, FileAssociationState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FileAssociationState, FileAssociationState>,
              FileAssociationState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
