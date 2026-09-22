// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 阅读器 Notifier - 对应原 Android 项目的 ReadBookViewModel
///
/// 整合 ReadBook 模型、ContentProcessor、WebBook 等模块，提供完整的阅读功能

@ProviderFor(ReadViewModel)
final readViewModelProvider = ReadViewModelProvider._();

/// 阅读器 Notifier - 对应原 Android 项目的 ReadBookViewModel
///
/// 整合 ReadBook 模型、ContentProcessor、WebBook 等模块，提供完整的阅读功能
final class ReadViewModelProvider
    extends $NotifierProvider<ReadViewModel, ReadState> {
  /// 阅读器 Notifier - 对应原 Android 项目的 ReadBookViewModel
  ///
  /// 整合 ReadBook 模型、ContentProcessor、WebBook 等模块，提供完整的阅读功能
  ReadViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'readViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$readViewModelHash();

  @$internal
  @override
  ReadViewModel create() => ReadViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadState>(value),
    );
  }
}

String _$readViewModelHash() => r'21a82ccae529d65ed8487b2098ae08f79c31a4a5';

/// 阅读器 Notifier - 对应原 Android 项目的 ReadBookViewModel
///
/// 整合 ReadBook 模型、ContentProcessor、WebBook 等模块，提供完整的阅读功能

abstract class _$ReadViewModel extends $Notifier<ReadState> {
  ReadState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReadState, ReadState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReadState, ReadState>,
              ReadState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
