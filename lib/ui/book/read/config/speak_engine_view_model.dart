import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter_tts/flutter_tts.dart'; // FlutterTts
import 'package:legava_flutter/helpers/default_data.dart'; // DefaultData
import 'package:legava_flutter/utils/app_i18n.dart';

/// 朗读引擎 ViewModel - 对应原 Android 项目的 SpeakEngineViewModel.kt
class SpeakEngineViewModel extends StateNotifier<void> {
  SpeakEngineViewModel() : super(null);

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

final speakEngineProvider = StateNotifierProvider<SpeakEngineViewModel, void>((
  ref,
) {
  return SpeakEngineViewModel();
});
