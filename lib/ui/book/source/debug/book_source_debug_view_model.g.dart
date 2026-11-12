// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'book_source_debug_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 书源调试 Notifier
///
/// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
/// 调试 B 源不会再串出 A 源的日志与源码。
/// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。

@ProviderFor(BookSourceDebugNotifier)
final bookSourceDebugProvider = BookSourceDebugNotifierFamily._();

/// 书源调试 Notifier
///
/// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
/// 调试 B 源不会再串出 A 源的日志与源码。
/// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。
final class BookSourceDebugNotifierProvider
    extends $NotifierProvider<BookSourceDebugNotifier, BookSourceDebugState> {
  /// 书源调试 Notifier
  ///
  /// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
  /// 调试 B 源不会再串出 A 源的日志与源码。
  /// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。
  BookSourceDebugNotifierProvider._({
    required BookSourceDebugNotifierFamily super.from,
    required String? super.argument,
  }) : super(
         retry: null,
         name: r'bookSourceDebugProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$bookSourceDebugNotifierHash();

  @override
  String toString() {
    return r'bookSourceDebugProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  BookSourceDebugNotifier create() => BookSourceDebugNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(BookSourceDebugState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<BookSourceDebugState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is BookSourceDebugNotifierProvider &&
        other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$bookSourceDebugNotifierHash() =>
    r'd8ac1de79d1640bc37022ba119c049b9639a8cd5';

/// 书源调试 Notifier
///
/// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
/// 调试 B 源不会再串出 A 源的日志与源码。
/// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。

final class BookSourceDebugNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          BookSourceDebugNotifier,
          BookSourceDebugState,
          BookSourceDebugState,
          BookSourceDebugState,
          String?
        > {
  BookSourceDebugNotifierFamily._()
    : super(
        retry: null,
        name: r'bookSourceDebugProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 书源调试 Notifier
  ///
  /// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
  /// 调试 B 源不会再串出 A 源的日志与源码。
  /// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。

  BookSourceDebugNotifierProvider call(String? bookSourceUrl) =>
      BookSourceDebugNotifierProvider._(argument: bookSourceUrl, from: this);

  @override
  String toString() => r'bookSourceDebugProvider';
}

/// 书源调试 Notifier
///
/// 改为 family：以 bookSourceUrl 为 key，每个书源一份独立实例与 state，
/// 调试 B 源不会再串出 A 源的日志与源码。
/// 同时用 autoDispose：调试日志与源码可能很大，页面关闭即释放。

abstract class _$BookSourceDebugNotifier
    extends $Notifier<BookSourceDebugState> {
  late final _$args = ref.$arg as String?;
  String? get bookSourceUrl => _$args;

  BookSourceDebugState build(String? bookSourceUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<BookSourceDebugState, BookSourceDebugState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<BookSourceDebugState, BookSourceDebugState>,
              BookSourceDebugState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
