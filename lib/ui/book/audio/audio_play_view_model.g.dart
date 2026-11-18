// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_play_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。

@ProviderFor(AudioPlayViewModel)
final audioPlayViewModelProvider = AudioPlayViewModelFamily._();

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。
final class AudioPlayViewModelProvider
    extends $NotifierProvider<AudioPlayViewModel, AudioPlayActivityState> {
  /// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
  ///
  /// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
  /// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。
  AudioPlayViewModelProvider._({
    required AudioPlayViewModelFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'audioPlayViewModelProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$audioPlayViewModelHash();

  @override
  String toString() {
    return r'audioPlayViewModelProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  AudioPlayViewModel create() => AudioPlayViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AudioPlayActivityState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AudioPlayActivityState>(value),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioPlayViewModelProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$audioPlayViewModelHash() =>
    r'8a77bca417d108e913d2b5992604b585276639d2';

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。

final class AudioPlayViewModelFamily extends $Family
    with
        $ClassFamilyOverride<
          AudioPlayViewModel,
          AudioPlayActivityState,
          AudioPlayActivityState,
          AudioPlayActivityState,
          String
        > {
  AudioPlayViewModelFamily._()
    : super(
        retry: null,
        name: r'audioPlayViewModelProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
  ///
  /// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
  /// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。

  AudioPlayViewModelProvider call(String bookUrl) =>
      AudioPlayViewModelProvider._(argument: bookUrl, from: this);

  @override
  String toString() => r'audioPlayViewModelProvider';
}

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
///
/// 改为 family：以 bookUrl 为 key，每本书一份独立实例与 state，
/// 换一本书打开播放页不会残留上一本的状态。autoDispose 使页面关闭即释放。

abstract class _$AudioPlayViewModel extends $Notifier<AudioPlayActivityState> {
  late final _$args = ref.$arg as String;
  String get bookUrl => _$args;

  AudioPlayActivityState build(String bookUrl);
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref =
        this.ref as $Ref<AudioPlayActivityState, AudioPlayActivityState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AudioPlayActivityState, AudioPlayActivityState>,
              AudioPlayActivityState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, () => build(_$args));
  }
}
