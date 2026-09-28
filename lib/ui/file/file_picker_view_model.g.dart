// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'file_picker_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 文件选择器 ViewModel

@ProviderFor(FilePickerViewModel)
final filePickerViewModelProvider = FilePickerViewModelFamily._();

/// 文件选择器 ViewModel
final class FilePickerViewModelProvider
    extends $NotifierProvider<FilePickerViewModel, FilePickerState> {
  /// 文件选择器 ViewModel
  FilePickerViewModelProvider._({
    required FilePickerViewModelFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'filePickerViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$filePickerViewModelHash();

  @override
  String toString() {
    return r'filePickerViewModelProvider'
        ''
        '($argument)';
  }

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

  @override
  bool operator ==(Object other) {
    return other is FilePickerViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$filePickerViewModelHash() =>
    r'da244c7401b8df88a867f82a6eafd06efa3ef79b';

/// 文件选择器 ViewModel

final class FilePickerViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          FilePickerViewModel,
          FilePickerState,
          FilePickerState,
          FilePickerState,
          String?
        > {
  FilePickerViewModelFamily._()
    : super(
        retry: null,
        name: r'filePickerViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 文件选择器 ViewModel

  FilePickerViewModelProvider call(String? initPath) =>
      FilePickerViewModelProvider._(argument: initPath, from: this);

  @override
  String toString() => r'filePickerViewModelProvider';
}

/// 文件选择器 ViewModel

abstract class _$FilePickerViewModel extends $Notifier<FilePickerState> {
  late final _$args = ref.$arg as String?;
  String? get initPath => _$args;

  FilePickerState build(String? initPath);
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
    return element.handleCreate(ref, () => build(_$args));
  }
}
