// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'file_picker_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 文件选择器 ViewModel

@ProviderFor(FilePickerViewModel)
final filePickerViewModelProvider = FilePickerViewModelProvider._();

/// 文件选择器 ViewModel
final class FilePickerViewModelProvider
    extends $NotifierProvider<FilePickerViewModel, FilePickerState> {
  /// 文件选择器 ViewModel
  FilePickerViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'filePickerViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$filePickerViewModelHash();

  @$internal
  @override
  FilePickerViewModel create() => FilePickerViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(FilePickerState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<FilePickerState>(value),
    );
  }
}

String _$filePickerViewModelHash() =>
    r'd711b441e49050c381b641f49396e6627f8b27a7';

/// 文件选择器 ViewModel

abstract class _$FilePickerViewModel extends $Notifier<FilePickerState> {
  FilePickerState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<FilePickerState, FilePickerState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<FilePickerState, FilePickerState>,
              FilePickerState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
