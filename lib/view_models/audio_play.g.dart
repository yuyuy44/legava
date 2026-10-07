// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'audio_play.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 音频播放Notifier

@ProviderFor(AudioPlayNotifier)
final audioPlayProvider = AudioPlayNotifierProvider._();

/// 音频播放Notifier
final class AudioPlayNotifierProvider
    extends $NotifierProvider<AudioPlayNotifier, AudioPlayState> {
  /// 音频播放Notifier
  AudioPlayNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'audioPlayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$audioPlayNotifierHash();

  @$internal
  @override
  AudioPlayNotifier create() => AudioPlayNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AudioPlayState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AudioPlayState>(value),
    );
  }
}

String _$audioPlayNotifierHash() => r'78c98420392d560d3aeb166fe4b6dc5053603817';

/// 音频播放Notifier

abstract class _$AudioPlayNotifier extends $Notifier<AudioPlayState> {
  AudioPlayState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AudioPlayState, AudioPlayState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AudioPlayState, AudioPlayState>,
              AudioPlayState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
