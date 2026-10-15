// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'toc_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 目录页 Notifier（对应原项目 TocViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开目录不会残留上一本的章节列表/书签。
/// autoDispose 使页面关闭即释放（章节列表可能很长）。

@ProviderFor(TocNotifier)
final tocProvider = TocNotifierFamily._();

/// 目录页 Notifier（对应原项目 TocViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开目录不会残留上一本的章节列表/书签。
/// autoDispose 使页面关闭即释放（章节列表可能很长）。
final class TocNotifierProvider
    extends $NotifierProvider<TocNotifier, TocState> {
  /// 目录页 Notifier（对应原项目 TocViewModel）
  ///
  /// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
  /// 换一本书打开目录不会残留上一本的章节列表/书签。
  /// autoDispose 使页面关闭即释放（章节列表可能很长）。
  TocNotifierProvider._({
    required TocNotifierFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'tocProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$tocNotifierHash();

  @override
  String toString() {
    return r'tocProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  TocNotifier create() => TocNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TocState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TocState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TocNotifierProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$tocNotifierHash() => r'0aea8c1506ce55926e4c873b658950cfedc6d4e0';

/// 目录页 Notifier（对应原项目 TocViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开目录不会残留上一本的章节列表/书签。
/// autoDispose 使页面关闭即释放（章节列表可能很长）。

final class TocNotifierFamily extends $Family
    with
        $ClassFamilyOverride<
          TocNotifier,
          TocState,
          TocState,
          TocState,
          String
        > {
  TocNotifierFamily._()
    : super(
        retry: null,
        name: r'tocProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 目录页 Notifier（对应原项目 TocViewModel）
  ///
  /// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
  /// 换一本书打开目录不会残留上一本的章节列表/书签。
  /// autoDispose 使页面关闭即释放（章节列表可能很长）。

  TocNotifierProvider call(String bookUrl) =>
      TocNotifierProvider._(argument: bookUrl, from: this);

  @override
  String toString() => r'tocProvider';
}

/// 目录页 Notifier（对应原项目 TocViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开目录不会残留上一本的章节列表/书签。
/// autoDispose 使页面关闭即释放（章节列表可能很长）。

abstract class _$TocNotifier extends $Notifier<TocState> {
  late final _$args = ref.$arg as String;
  String get bookUrl => _$args;

  TocState build(String bookUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TocState, TocState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TocState, TocState>,
              TocState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
