import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:flutter_tts/flutter_tts.dart'; // FlutterTts
import 'package:legava/helpers/default_data.dart'; // DefaultData
import 'package:legava/utils/app_i18n.dart';

part 'speak_engine_view_model.g.dart';

/// 朗读引擎 ViewModel - 对应原 Android 项目的 SpeakEngineViewModel.kt
///
/// 原为 `StateNotifier<void>`：只作为服务容器（暴露 getSysEngines / importDefault），
/// 不持有状态。迁移到注解式 Notifier 后同样不持有状态，`build()` 返回 void。
@Riverpod(keepAlive: true)
class SpeakEngineViewModel extends _$SpeakEngineViewModel {
  @override
  void build() {}

  /// 获取系统 TTS 引擎列表（对应原项目 Line 10-15）
  ///
  /// 对应原项目:
  /// ```kotlin
  /// val sysEngines: List<TextToSpeech.EngineInfo> by lazy {
  ///     val tts = TextToSpeech(context, null)
  ///     val engines = tts.engines
  ///     tts.shutdown()
  ///     engines
  /// }
  /// ```
  Future<List<String>> getSysEngines() async {
    try {
      // 使用 FlutterTts 获取可用引擎（对应原项目 TextToSpeech.engines）
      final flutterTts = FlutterTts();
      final engines = await flutterTts.getEngines;
      return engines.cast<String>();
    } catch (e) {
      return [AppI18n.t('system_default')];
    }
  }

  /// 导入默认的 HTTP TTS（对应原项目 Line 17-21）
  Future<void> importDefault() async {
    await DefaultData.importDefaultHttpTts();
  }
}
