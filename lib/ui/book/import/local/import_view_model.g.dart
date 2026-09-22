// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'import_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 导入书籍 Notifier - 对应原 Android 项目的 ImportBookViewModel

@ProviderFor(ImportBookNotifier)
final importBookProvider = ImportBookNotifierProvider._();

/// 导入书籍 Notifier - 对应原 Android 项目的 ImportBookViewModel
final class ImportBookNotifierProvider
    extends $NotifierProvider<ImportBookNotifier, ImportBookState> {
  /// 导入书籍 Notifier - 对应原 Android 项目的 ImportBookViewModel
  ImportBookNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'importBookProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$importBookNotifierHash();

  @$internal
  @override
  ImportBookNotifier create() => ImportBookNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ImportBookState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ImportBookState>(value),
    );
  }
}

String _$importBookNotifierHash() =>
    r'da18319daea64a8d4fca26b2f79080416dc56e7a';

/// 导入书籍 Notifier - 对应原 Android 项目的 ImportBookViewModel

abstract class _$ImportBookNotifier extends $Notifier<ImportBookState> {
  ImportBookState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ImportBookState, ImportBookState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ImportBookState, ImportBookState>,
              ImportBookState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
