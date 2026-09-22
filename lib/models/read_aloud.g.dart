// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'read_aloud.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// 朗读服务Notifier
///
/// 对应原项目 ReadAloud.kt
/// 根据当前 ttsEngine 配置自动选择 TTS/HTTP 朗读引擎

@ProviderFor(ReadAloudNotifier)
final readAloudProvider = ReadAloudNotifierProvider._();

/// 朗读服务Notifier
///
/// 对应原项目 ReadAloud.kt
/// 根据当前 ttsEngine 配置自动选择 TTS/HTTP 朗读引擎
final class ReadAloudNotifierProvider
    extends $NotifierProvider<ReadAloudNotifier, ReadAloudState> {
  /// 朗读服务Notifier
  ///
  /// 对应原项目 ReadAloud.kt
  /// 根据当前 ttsEngine 配置自动选择 TTS/HTTP 朗读引擎
  ReadAloudNotifierProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'readAloudProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$readAloudNotifierHash();

  @$internal
  @override
  ReadAloudNotifier create() => ReadAloudNotifier();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(ReadAloudState value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<ReadAloudState>(value),
    );
  }
}

String _$readAloudNotifierHash() => r'dc54c57267aeb7c2a4c3b4ed1547b5d634ae979c';

/// 朗读服务Notifier
///
/// 对应原项目 ReadAloud.kt
/// 根据当前 ttsEngine 配置自动选择 TTS/HTTP 朗读引擎

abstract class _$ReadAloudNotifier extends $Notifier<ReadAloudState> {
  ReadAloudState build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<ReadAloudState, ReadAloudState>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<ReadAloudState, ReadAloudState>,
              ReadAloudState,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
