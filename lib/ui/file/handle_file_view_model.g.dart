// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'handle_file_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 文件处理 ViewModel

@ProviderFor(HandleFileViewModel)
final handleFileViewModelProvider = HandleFileViewModelProvider._();

/// 文件处理 ViewModel
final class HandleFileViewModelProvider
    extends $NotifierProvider<HandleFileViewModel, HandleFileState> {
  /// 文件处理 ViewModel
  HandleFileViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'handleFileViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$handleFileViewModelHash();

  @$internal
  @override
  HandleFileViewModel create() => HandleFileViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(HandleFileState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<HandleFileState>(value),
    );
  }
}

String _$handleFileViewModelHash() =>
    r'3f9d9826de69ddd0c95baa634953ade33eeaf4d9';

/// 文件处理 ViewModel

abstract class _$HandleFileViewModel extends $Notifier<HandleFileState> {
  HandleFileState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<HandleFileState, HandleFileState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<HandleFileState, HandleFileState>,
              HandleFileState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
