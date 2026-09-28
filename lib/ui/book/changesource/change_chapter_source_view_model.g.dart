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
    ChangeChapterSourceViewModelFamily._();

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）
final class ChangeChapterSourceViewModelProvider
    extends
        $NotifierProvider<
          ChangeChapterSourceViewModel,
          ChangeChapterSourceState
        > {
  /// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）
  ChangeChapterSourceViewModelProvider._({
    required ChangeChapterSourceViewModelFamily super.from,
    required (String, int) super.argument,
  }) : super(
         retry: null,
         name: r'changeChapterSourceViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$changeChapterSourceViewModelHash();

  @override
  String toString() {
    return r'changeChapterSourceViewModelProvider'
        ''
        '$argument';
  }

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

  @override
  bool operator ==(Object other) {
    return other is ChangeChapterSourceViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$changeChapterSourceViewModelHash() =>
    r'd6f91719cc43555b1cccdaf2423268b852c57e7b';

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）

final class ChangeChapterSourceViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          ChangeChapterSourceViewModel,
          ChangeChapterSourceState,
          ChangeChapterSourceState,
          ChangeChapterSourceState,
          (String, int)
        > {
  ChangeChapterSourceViewModelFamily._()
    : super(
        retry: null,
        name: r'changeChapterSourceViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）

  ChangeChapterSourceViewModelProvider call(String bookUrl, int chapterIndex) =>
      ChangeChapterSourceViewModelProvider._(
        argument: (bookUrl, chapterIndex),
        from: this,
      );

  @override
  String toString() => r'changeChapterSourceViewModelProvider';
}

/// 章节换源 Notifier（对应原项目 ChangeChapterSourceViewModel，继承自 ChangeBookSourceViewModel）

abstract class _$ChangeChapterSourceViewModel
    extends $Notifier<ChangeChapterSourceState> {
  late final _$args = ref.$arg as (String, int);
  String get bookUrl => _$args.$1;
  int get chapterIndex => _$args.$2;

  ChangeChapterSourceState build(String bookUrl, int chapterIndex);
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
    return element.handleCreate(ref, () => build(_$args.$1, _$args.$2));
  }
}
