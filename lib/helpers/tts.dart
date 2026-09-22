/// TTS（文本转语音）管理器 - 对应原 Android 项目的 help/TTS.kt
///
/// 提供文本朗读功能，支持：
/// - 异步初始化 TTS 引擎
/// - 文本分段朗读
/// - 朗读状态监听
/// - 自动资源释放
///
/// **注意**：Windows 平台不支持原生 TTS，需要使用第三方引擎或在线服务
library;

import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import '../constants/app_log.dart';

/// TTS 朗读状态监听器
abstract class SpeakStateListener {
  /// 开始朗读
  void onStart();

  /// 朗读完成
  void onDone();
}

/// TTS 管理器
class TtsManager {
  /// TTS 引擎实例
  FlutterTts? _flutterTts;

  /// 是否正在初始化
  bool _onInit = false;

  /// 待朗读的文本
  String? _text;

  /// 朗读状态监听器
  SpeakStateListener? _speakStateListener;

  /// 自动释放资源的定时器
  Timer? _clearTimer;

  /// 是否正在朗读（准确状态）
  bool _isCurrentlySpeaking = false;

  /// 是否正在朗读
  bool get isSpeaking => _isCurrentlySpeaking;

  /// 私有构造函数
  TtsManager._();

  /// 创建 TTS 管理器实例（单例）
  static final TtsManager instance = TtsManager._();

  /// 设置朗读状态监听器
  void setSpeakStateListener(SpeakStateListener listener) {
    _speakStateListener = listener;
  }

  /// 移除朗读状态监听器
  void removeSpeakStateListener() {
    _speakStateListener = null;
  }

  /// 朗读文本
  ///
  /// [text] 要朗读的文本
  Future<void> speak(String text) async {
    // 取消自动释放定时器
    _clearTimer?.cancel();

    _text = text;

    // 如果正在初始化，等待
    if (_onInit) {
      return;
    }

    // 如果 TTS 未初始化，先初始化
    if (_flutterTts == null) {
      _onInit = true;
      await _initTts();
    } else {
      // 已初始化，直接添加文本到朗读队列
      await _addTextToSpeakList();
    }
  }

  /// 停止朗读
  Future<void> stop() async {
    await _flutterTts?.stop();
  }

  /// 清除 TTS 资源
  Future<void> clearTts() async {
    if (_flutterTts != null) {
      await _flutterTts?.stop();
      _flutterTts = null;
    }
    _clearTimer?.cancel();
    _clearTimer = null;
  }

  /// 初始化 TTS 引擎
  Future<void> _initTts() async {
    try {
      _flutterTts = FlutterTts();

      // 设置语言（默认中文）
      await _flutterTts?.setLanguage('zh-CN');

      // 设置语速（正常速度）
      await _flutterTts?.setSpeechRate(0.5);

      // 设置音调（正常音调）
      await _flutterTts?.setPitch(1.0);

      // 设置音量
      await _flutterTts?.setVolume(1.0);

      // 注册朗读完成回调
      _flutterTts?.setCompletionHandler(() {
        _onDone();
      });

      // 注册开始朗读回调
      _flutterTts?.setStartHandler(() {
        _onStart();
      });

      // 注册错误回调
      _flutterTts?.setErrorHandler((msg) {
        AppLog().put('TTS 错误: $msg');
      });

      _onInit = false;

      // 初始化完成后，开始朗读
      await _addTextToSpeakList();
    } catch (e) {
      AppLog().put('TTS 初始化失败: $e', toast: true);
      _onInit = false;
    }
  }

  /// 添加文本到朗读队列
  Future<void> _addTextToSpeakList() async {
    if (_flutterTts == null || _text == null) {
      return;
    }

    try {
      // 先清空队列
      await _flutterTts?.stop();

      // 按行分割文本，逐行朗读
      final lines = _text!
          .split('\n')
          .where((line) => line.trim().isNotEmpty)
          .toList();

      for (int i = 0; i < lines.length; i++) {
        final line = lines[i];

        // 朗读当前行
        final result = await _flutterTts?.speak(line);

        // flutter_tts: 1 表示成功，0 表示失败
        if (result == 0) {
          AppLog().put('TTS 朗读出错: $line');
        }
      }
    } catch (e) {
      AppLog().put('TTS 朗读出错: $e', toast: true);
    }
  }

  /// 朗读开始回调
  void _onStart() {
    // 设置正在朗读状态
    _isCurrentlySpeaking = true;

    // 取消自动释放定时器
    _clearTimer?.cancel();

    // 通知监听器
    _speakStateListener?.onStart();
  }

  /// 朗读完成回调
  void _onDone() {
    // 设置非朗读状态
    _isCurrentlySpeaking = false;

    // 启动自动释放定时器（60秒后释放资源）
    _clearTimer?.cancel();
    _clearTimer = Timer(const Duration(seconds: 60), () {
      unawaited(clearTts());
    });

    // 通知监听器
    _speakStateListener?.onDone();
  }

  /// 设置语言
  ///
  /// [language] 语言代码（如 'zh-CN', 'en-US'）
  Future<void> setLanguage(String language) async {
    await _flutterTts?.setLanguage(language);
  }

  /// 设置语速
  ///
  /// [rate] 语速（0.0 - 1.0，0.5 为正常速度）
  Future<void> setSpeechRate(double rate) async {
    await _flutterTts?.setSpeechRate(rate);
  }

  /// 设置音调
  ///
  /// [pitch] 音调（0.5 - 2.0，1.0 为正常音调）
  Future<void> setPitch(double pitch) async {
    await _flutterTts?.setPitch(pitch);
  }

  /// 设置音量
  ///
  /// [volume] 音量（0.0 - 1.0，1.0 为最大音量）
  Future<void> setVolume(double volume) async {
    await _flutterTts?.setVolume(volume);
  }

  /// 获取可用的语言列表
  Future<List<dynamic>> getLanguages() async {
    return await _flutterTts?.getLanguages ?? [];
  }

  /// 获取可用的发音人列表
  Future<List<dynamic>> getVoices() async {
    return await _flutterTts?.getVoices ?? [];
  }

  /// 设置发音人
  ///
  /// [voice] 发音人名称
  Future<void> setVoice(String voice) async {
    await _flutterTts?.setVoice({'name': voice, 'locale': ''});
  }

  /// 暂停朗读
  Future<void> pause() async {
    await _flutterTts?.pause();
  }

  /// 继续朗读
  Future<void> continueSpeaking() async {
    await _flutterTts?.speak('');
  }

  /// 检查 TTS 是否可用
  Future<bool> isTtsAvailable() async {
    try {
      final tts = FlutterTts();
      await tts.setLanguage('zh-CN');
      return true;
    } catch (e) {
      return false;
    }
  }

  /// 销毁 TTS 管理器
  Future<void> dispose() async {
    await clearTts();
    _speakStateListener = null;
  }
}
