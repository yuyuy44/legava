// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_play_view_model.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）

@ProviderFor(AudioPlayViewModel)
final audioPlayViewModelProvider = AudioPlayViewModelProvider._();

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
final class AudioPlayViewModelProvider
    extends $NotifierProvider<AudioPlayViewModel, AudioPlayActivityState> {
  /// 音频播放 Notifier（对应原项目 AudioPlayViewModel）
  AudioPlayViewModelProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioPlayViewModelProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioPlayViewModelHash();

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
}

String _$audioPlayViewModelHash() =>
    r'9b0bbf25a6ba65be71c85aecce77e1c466a2bd59';

/// 音频播放 Notifier（对应原项目 AudioPlayViewModel）

abstract class _$AudioPlayViewModel extends $Notifier<AudioPlayActivityState> {
  AudioPlayActivityState build();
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
    return element.handleCreate(ref, build);
  }
}
