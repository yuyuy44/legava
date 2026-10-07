// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_edit_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
///
/// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
/// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。

@ProviderFor(BookSourceEditViewModel)
final bookSourceEditViewModelProvider = BookSourceEditViewModelFamily._();

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
///
/// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
/// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。
final class BookSourceEditViewModelProvider
    extends $NotifierProvider<BookSourceEditViewModel, BookSourceEditState> {
  /// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
  ///
  /// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
  /// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。
  BookSourceEditViewModelProvider._({
    required BookSourceEditViewModelFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'bookSourceEditViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$bookSourceEditViewModelHash();

  @override
  String toString() {
    return r'bookSourceEditViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  BookSourceEditViewModel create() => BookSourceEditViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookSourceEditState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookSourceEditState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BookSourceEditViewModelProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$bookSourceEditViewModelHash() =>
    r'504d8d7042fc7ad5cab07abcf4fccb7a9a9a3113';

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
///
/// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
/// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。

final class BookSourceEditViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          BookSourceEditViewModel,
          BookSourceEditState,
          BookSourceEditState,
          BookSourceEditState,
          String?
        > {
  BookSourceEditViewModelFamily._()
    : super(
        retry: null,
        name: r'bookSourceEditViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
  ///
  /// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
  /// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。

  BookSourceEditViewModelProvider call(String? sourceUrl) =>
      BookSourceEditViewModelProvider._(argument: sourceUrl, from: this);

  @override
  String toString() => r'bookSourceEditViewModelProvider';
}

/// 书源编辑 Notifier - 对应原 Android 项目的 BookSourceEditViewModel.kt
///
/// 改为 family：以 sourceUrl 为 key，每个书源一份独立实例与 state，
/// 编辑 B 书源不会先渲染出 A 书源的字段。autoDispose 使页面关闭即释放。

abstract class _$BookSourceEditViewModel
    extends $Notifier<BookSourceEditState> {
  late final _$args = ref.$arg as String?;
  String? get sourceUrl => _$args;

  BookSourceEditState build(String? sourceUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookSourceEditState, BookSourceEditState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookSourceEditState, BookSourceEditState>,
              BookSourceEditState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
