// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'change_chapter_source_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）

@ProviderFor(ChangeChapterSourceViewModel)
final changeChapterSourceViewModelProvider =
    ChangeChapterSourceViewModelProvider._();

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）
final class ChangeChapterSourceViewModelProvider
    extends
        $NotifierProvider<
          ChangeChapterSourceViewModel,
          ChangeChapterSourceState
        > {
  /// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）
  ChangeChapterSourceViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'changeChapterSourceViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$changeChapterSourceViewModelHash();

  @$internal
  @override
  ChangeChapterSourceViewModel create() => ChangeChapterSourceViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ChangeChapterSourceState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ChangeChapterSourceState>(value),
    );
  }
}

String _$changeChapterSourceViewModelHash() =>
    r'58084b5453dea11a12618cac7d08dd946284c9e0';

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）

abstract class _$ChangeChapterSourceViewModel
    extends $Notifier<ChangeChapterSourceState> {
  ChangeChapterSourceState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<ChangeChapterSourceState, ChangeChapterSourceState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ChangeChapterSourceState, ChangeChapterSourceState>,
              ChangeChapterSourceState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
