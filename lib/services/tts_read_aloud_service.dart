/// TTS朗读服务 - 对应原 Android 项目的 service/TTSReadAloudService.kt
///
/// 负责文本转语音朗读功能
///
/// 核心功能：
/// 1. TTS 引擎初始化和配置
/// 2. 文本朗读（支持分段朗读）
/// 3. 播放控制（暂停/继续/停止）
/// 4. 语速、音调、音量调整
/// 5. 进度跟踪和事件通知
library;

import 'dart:async';
import 'package:flutter_tts/flutter_tts.dart';
import '../../constants/app_pattern.dart';
import '../../constants/event_bus.dart'
    as event_constants; // EventBus constants
import '../utils/event_bus_extensions.dart'; // eventBus

/// TTS状态
enum TtsStatus {
  idle, // 空闲
  speaking, // 朗读中
  paused, // 已暂停
  error, // 错误
}

/// TTS配置
class TtsConfig {
  /// 语速 (0.5 - 2.0)
  final double speechRate;

  /// 音调 (0.5 - 2.0)
  final double pitch;

  /// 音量 (0.0 - 1.0)
  final double volume;

  /// 语言
  final String language;

  /// 引擎
  final String? engine;

  const TtsConfig({
    this.speechRate = 1.0,
    this.pitch = 1.0,
    this.volume = 1.0,
    this.language = 'zh-CN',
    this.engine,
  });

  TtsConfig copyWith({
    double? speechRate,
    double? pitch,
    double? volume,
    String? language,
    String? engine,
  }) {
    return TtsConfig(
      speechRate: speechRate ?? this.speechRate,
      pitch: pitch ?? this.pitch,
      volume: volume ?? this.volume,
      language: language ?? this.language,
      engine: engine ?? this.engine,
    );
  }
}

/// TTS朗读服务
class TtsReadAloudService {
  static final TtsReadAloudService _instance = TtsReadAloudService._internal();
  factory TtsReadAloudService() => _instance;
  TtsReadAloudService._internal();

  final FlutterTts _flutterTts = FlutterTts();

  TtsStatus _status = TtsStatus.idle;
  TtsConfig _config = const TtsConfig();

  /// 待朗读的文本列表
  List<String> _contentList = [];

  /// 当前播放索引
  int _currentIndex = 0;

  /// 当前段落起始位置（用于恢复播放）
  int _paragraphStartPos = 0;

  /// 累计朗读字符数
  int _readAloudNumber = 0;

  /// 是否正在初始化
  bool _isInitializing = false;

  /// 初始化完成标志
  bool _ttsInitFinish = false;

  /// 定时关闭时间（分钟），0 表示未设置
  int _timeMinute = 0;

  /// 定时关闭定时器
  Timer? _dsTimer;

  /// 加载下一章回调（由外部设置，对应原项目 ReadBook.moveToNextChapter）
  Future<List<String>?> Function()? onLoadNextChapter;

  /// 加载上一章回调（由外部设置，对应原项目 ReadBook.moveToPrevChapter）
  Future<List<String>?> Function()? onLoadPrevChapter;

  // ==================== 事件通知 ====================

  /// 进度更新事件控制器
  final StreamController<int> _progressController =
      StreamController<int>.broadcast();

  /// 进度更新事件流（监听朗读进度变化）
  Stream<int> get progressStream => _progressController.stream;

  /// 状态变化事件控制器
  final StreamController<TtsStatus> _statusController =
      StreamController<TtsStatus>.broadcast();

  /// 状态变化事件流
  Stream<TtsStatus> get statusStream => _statusController.stream;

  // ==================== Getter ====================

  /// 当前状态
  TtsStatus get status => _status;

  /// 当前配置
  TtsConfig get config => _config;

  /// 当前文本列表
  List<String> get contentList => _contentList;

  /// 当前索引
  int get currentIndex => _currentIndex;

  /// 累计朗读字符数
  int get readAloudNumber => _readAloudNumber;

  /// 是否正在说话
  bool get isSpeaking => _status == TtsStatus.speaking;

  /// 是否已暂停
  bool get isPaused => _status == TtsStatus.paused;

  // ==================== 初始化 ====================

  /// 初始化 TTS 引擎
  Future<void> initialize() async {
    if (_isInitializing) return;

    _isInitializing = true;
    _ttsInitFinish = false;

    try {
      // 设置语言
      await _flutterTts.setLanguage(_config.language);

      // 设置语速
      await _flutterTts.setSpeechRate(_config.speechRate);

      // 设置音调
      await _flutterTts.setPitch(_config.pitch);

      // 设置音量
      await _flutterTts.setVolume(_config.volume);

      // 设置引擎（如果指定）
      if (_config.engine != null) {
        await _flutterTts.setEngine(_config.engine!);
      }

      // 设置回调
      _setupCallbacks();

      _ttsInitFinish = true;
      _isInitializing = false;

      // ignore: avoid_print
      print('TTS 引擎初始化成功');
    } catch (e) {
      _isInitializing = false;
      _ttsInitFinish = false;
      // ignore: avoid_print
      print('TTS 引擎初始化失败: $e');
      rethrow;
    }
  }

  /// 设置回调
  void _setupCallbacks() {
    // 开始朗读
    _flutterTts.setStartHandler(() {
      _status = TtsStatus.speaking;
      _statusController.add(_status);
      // ignore: avoid_print
      print('TTS 开始朗读: index=$_currentIndex');
    });

    // 完成朗读
    _flutterTts.setCompletionHandler(() {
      _onUtteranceCompleted();
    });

    // 错误处理
    _flutterTts.setErrorHandler((msg) {
      _status = TtsStatus.error;
      _statusController.add(_status);
      // ignore: avoid_print
      print('TTS 错误: $msg');
    });

    // 取消朗读
    _flutterTts.setCancelHandler(() {
      _status = TtsStatus.idle;
      _statusController.add(_status);
      // ignore: avoid_print
      print('TTS 取消朗读');
    });

    // 暂停朗读
    _flutterTts.setPauseHandler(() {
      _status = TtsStatus.paused;
      _statusController.add(_status);
      // ignore: avoid_print
      print('TTS 暂停朗读');
    });

    // 继续朗读
    _flutterTts.setContinueHandler(() {
      _status = TtsStatus.speaking;
      _statusController.add(_status);
      // ignore: avoid_print
      print('TTS 继续朗读');
    });
  }

  /// 更新配置
  Future<void> updateConfig(TtsConfig config) async {
    _config = config;

    await _flutterTts.setLanguage(config.language);
    await _flutterTts.setSpeechRate(config.speechRate);
    await _flutterTts.setPitch(config.pitch);
    await _flutterTts.setVolume(config.volume);

    if (config.engine != null) {
      await _flutterTts.setEngine(config.engine!);
    }
  }

  // ==================== 核心播放逻辑 ====================

  /// 开始朗读
  ///
  /// [contentList] 待朗读的文本列表
  /// [startIndex] 起始索引（默认 0）
  /// [startPos] 段落起始位置（默认 0）
  Future<void> play({
    required List<String> contentList,
    int startIndex = 0,
    int startPos = 0,
  }) async {
    if (!_ttsInitFinish) {
      throw Exception('TTS 引擎未初始化，请先调用 initialize()');
    }

    if (contentList.isEmpty) {
      // ignore: avoid_print
      print('朗读列表为空');
      return;
    }

    _contentList = contentList;
    _currentIndex = startIndex;
    _paragraphStartPos = startPos;
    _readAloudNumber = 0;

    // 停止当前朗读
    await _flutterTts.stop();

    // 开始朗读
    await _speakNextParagraph();
  }

  /// 朗读下一段文本（对应原项目 play() 方法的核心逻辑）
  Future<void> _speakNextParagraph() async {
    if (_currentIndex >= _contentList.length) {
      // 所有内容朗读完毕
      _status = TtsStatus.idle;
      _statusController.add(_status);
      // ignore: avoid_print
      print('所有章节朗读完毕');
      return;
    }

    var text = _contentList[_currentIndex];

    // 如果是当前段落且有起始位置，截取文本
    if (_paragraphStartPos > 0 && _currentIndex == _currentIndex) {
      text = text.substring(_paragraphStartPos);
    }

    // 清理不朗读的内容
    final speakText = text.replaceAll(AppPattern.notReadAloudRegex, '');

    if (speakText.isEmpty) {
      // 跳过空文本或纯标点段落（对应原项目 Line 109-111）
      // ignore: avoid_print
      print('跳过空文本或纯标点段落: $_currentIndex');
      _nextParagraph();
      await _speakNextParagraph();
      return;
    }

    // 朗读文本（对应原项目 Line 113-124，使用 QUEUE_FLUSH）
    try {
      final result = await _flutterTts.speak(speakText);

      if (result == 1) {
        _status = TtsStatus.speaking;
        _statusController.add(_status);
        // ignore: avoid_print
        print('开始朗读段落 $_currentIndex: ${speakText.length} 字符');
      } else {
        throw Exception('朗读失败');
      }
    } catch (e) {
      // ignore: avoid_print
      print('TTS 朗读出错: $e');
      _status = TtsStatus.error;
      _statusController.add(_status);
    }
  }

  /// 移动到下一段（对应原项目 nextParagraph()）
  void _nextParagraph() {
    // 跳过全标点段落（对应原项目 Line 243-251）
    do {
      _readAloudNumber +=
          _contentList[_currentIndex].length + 1 - _paragraphStartPos;
      _paragraphStartPos = 0;
      _currentIndex++;

      if (_currentIndex >= _contentList.length) {
        // 加载下一章（对应原项目 BaseReadAloudService.nextChapter Line 688-695）
        _loadNextChapter();
        return;
      }
    } while (_contentList[_currentIndex]
        .replaceAll(AppPattern.notReadAloudRegex, '')
        .isEmpty);
  }

  /// 加载下一章（对应原项目 BaseReadAloudService.nextChapter）
  Future<void> _loadNextChapter() async {
    // ignore: avoid_print
    print('TTS 朗读完毕，尝试加载下一章');

    try {
      // 调用外部设置的回调函数
      if (onLoadNextChapter == null) {
        // ignore: avoid_print
        print('未设置 onLoadNextChapter 回调，停止朗读');
        _status = TtsStatus.idle;
        _statusController.add(_status);
        return;
      }

      final newContentList = await onLoadNextChapter!();

      if (newContentList != null && newContentList.isNotEmpty) {
        // ignore: avoid_print
        print('成功加载下一章，共 ${newContentList.length} 段');

        // 更新朗读列表
        _contentList = newContentList;
        _currentIndex = 0;
        _paragraphStartPos = 0;

        // 继续朗读
        await _speakNextParagraph();
      } else {
        // ignore: avoid_print
        print('没有下一章或内容为空，停止朗读');
        _status = TtsStatus.idle;
        _statusController.add(_status);
      }
    } catch (e) {
      // ignore: avoid_print
      print('加载下一章失败: $e');
      _status = TtsStatus.error;
      _statusController.add(_status);
    }
  }

  /// 移动到上一段（对应原项目 prevParagraph()）
  void _prevParagraph() {
    // 向前移动索引
    _currentIndex--;

    if (_currentIndex < 0) {
      // 加载上一章（对应原项目 BaseReadAloudService.prevChapter Line 682-686）
      _loadPrevChapter();
      return;
    }

    // 重置起始位置为 0（从头开始朗读上一段）
    _paragraphStartPos = 0;

    // 跳过全标点段落（向前查找）
    while (_currentIndex > 0 &&
        _contentList[_currentIndex]
            .replaceAll(AppPattern.notReadAloudRegex, '')
            .isEmpty) {
      _currentIndex--;
    }
  }

  /// 加载上一章（对应原项目 BaseReadAloudService.prevChapter）
  Future<void> _loadPrevChapter() async {
    // ignore: avoid_print
    print('TTS 需要加载上一章');

    try {
      // 调用外部设置的回调函数
      if (onLoadPrevChapter == null) {
        // ignore: avoid_print
        print('未设置 onLoadPrevChapter 回调，保持在第一章');
        _currentIndex = 0;
        _paragraphStartPos = 0;
        return;
      }

      final newContentList = await onLoadPrevChapter!();

      if (newContentList != null && newContentList.isNotEmpty) {
        // ignore: avoid_print
        print('成功加载上一章，共 ${newContentList.length} 段');

        // 更新朗读列表
        _contentList = newContentList;
        _currentIndex = newContentList.length - 1; // 定位到最后一段
        _paragraphStartPos = 0;

        // 继续朗读
        await _speakNextParagraph();
      } else {
        // ignore: avoid_print
        print('没有上一章或内容为空，保持在第一章');
        _currentIndex = 0;
        _paragraphStartPos = 0;
      }
    } catch (e) {
      // ignore: avoid_print
      print('加载上一章失败: $e');
      _status = TtsStatus.error;
      _statusController.add(_status);
    }
  }

  /// Utterance 完成回调（对应原项目 onDone）
  void _onUtteranceCompleted() {
    // ignore: avoid_print
    print('段落朗读完成: $_currentIndex');

    // 移动到下一段
    _nextParagraph();

    // 继续朗读下一段
    _speakNextParagraph();
  }

  // ==================== 播放控制 ====================

  /// 暂停
  Future<void> pause() async {
    if (_status == TtsStatus.speaking) {
      await _flutterTts.pause();
      _status = TtsStatus.paused;
      _statusController.add(_status);
    }
  }

  /// 继续
  Future<void> resume() async {
    if (_status == TtsStatus.paused) {
      await _flutterTts.speak(
        _contentList[_currentIndex].substring(_paragraphStartPos),
      );
      _status = TtsStatus.speaking;
      _statusController.add(_status);
    }
  }

  /// 停止
  Future<void> stop() async {
    await _flutterTts.stop();
    _status = TtsStatus.idle;
    _statusController.add(_status);
    _currentIndex = 0;
    _paragraphStartPos = 0;
    _readAloudNumber = 0;
  }

  /// 跳转到指定位置
  Future<void> seek(int index, {int position = 0}) async {
    if (index >= 0 && index < _contentList.length) {
      _currentIndex = index;
      _paragraphStartPos = position;

      // 停止当前朗读
      await _flutterTts.stop();

      // 重新开始
      await _speakNextParagraph();
    }
  }

  /// 下一段落（对应原项目 ReadAloud.nextParagraph）
  ///
  /// 公开方法，供外部调用
  Future<void> nextParagraph() async {
    if (_status != TtsStatus.speaking && _status != TtsStatus.paused) {
      print('TtsReadAloudService.nextParagraph - 当前不在播放状态');
      return;
    }

    // 停止当前朗读
    await _flutterTts.stop();

    // 移动到下一段
    _nextParagraph();

    // 开始朗读下一段
    await _speakNextParagraph();

    print('TtsReadAloudService.nextParagraph - 已移动到下一段: $_currentIndex');
  }

  /// 上一段落（对应原项目 ReadAloud.prevParagraph）
  ///
  /// 公开方法，供外部调用
  Future<void> prevParagraph() async {
    if (_status != TtsStatus.speaking && _status != TtsStatus.paused) {
      print('TtsReadAloudService.prevParagraph - 当前不在播放状态');
      return;
    }

    // 停止当前朗读
    await _flutterTts.stop();

    // 移动到上一段
    _prevParagraph();

    // 开始朗读上一段
    await _speakNextParagraph();

    print('TtsReadAloudService.prevParagraph - 已移动到上一段: $_currentIndex');
  }

  // ==================== 参数调整 ====================

  /// 调整语速（对应原项目 upSpeechRate）
  Future<void> setSpeechRate(double rate) async {
    _config = _config.copyWith(speechRate: rate);
    await _flutterTts.setSpeechRate(rate);
  }

  /// 调整音调
  Future<void> setPitch(double pitch) async {
    _config = _config.copyWith(pitch: pitch);
    await _flutterTts.setPitch(pitch);
  }

  /// 调整音量
  Future<void> setVolume(double volume) async {
    _config = _config.copyWith(volume: volume);
    await _flutterTts.setVolume(volume);
  }

  /// 更新语速并重新初始化（对应原项目 upSpeechRate with reset）
  Future<void> upSpeechRate({bool reset = false}) async {
    if (reset) {
      // 重新初始化 TTS 引擎
      clearTts();
      await initialize();
    } else {
      // 仅更新语速
      final speechRate = (_config.speechRate + 5) / 10;
      await setSpeechRate(speechRate);
    }
  }

  // ==================== 工具方法 ====================

  /// 清除 TTS 引擎（对应原项目 clearTTS）
  Future<void> clearTts() async {
    await _flutterTts.stop();
    // flutter_tts 没有 shutdown 方法，只需停止即可
    _ttsInitFinish = false;
  }

  /// 获取可用语言列表
  Future<List<String>> getLanguages() async {
    final languages = await _flutterTts.getLanguages;
    return languages.cast<String>();
  }

  /// 获取可用引擎列表
  Future<List<String>> getEngines() async {
    final engines = await _flutterTts.getEngines;
    return engines.cast<String>();
  }

  // ==================== 定时关闭 ====================

  /// 设置定时关闭（对应原项目 BaseReadAloudService.setTimer + doDs）
  ///
  /// [minute] 定时关闭时间（分钟），0 表示取消定时
  void setTimer(int minute) {
    _timeMinute = minute;
    _doDs();
  }

  /// 执行定时逻辑（对应原项目 BaseReadAloudService.doDs Line 401-422）
  void _doDs() {
    // 发送事件通知 UI 更新倒计时显示（对应原项目 Line 402）
    eventBus.emit(event_constants.EventBus.readAloudDs, _timeMinute);

    // 取消之前的定时器（对应原项目 Line 404: dsJob?.cancel()）
    _dsTimer?.cancel();
    _dsTimer = null;

    // 如果时间为 0，不需要创建定时器
    if (_timeMinute <= 0) {
      return;
    }

    // 创建新的定时器（对应原项目 Line 405-421）
    _dsTimer = Timer.periodic(const Duration(minutes: 1), (timer) {
      // 暂停时不递减时间（对应原项目 Line 408: if (!pause)）
      if (_status != TtsStatus.paused) {
        if (_timeMinute > 0) {
          _timeMinute--;
        }

        // 时间到，停止朗读（对应原项目 Line 412-415）
        if (_timeMinute == 0) {
          stop();
          // 发送事件通知 UI（对应原项目 Line 414）
          eventBus.emit(event_constants.EventBus.readAloudDs, _timeMinute);
          timer.cancel();
          _dsTimer = null;
          return;
        }
      }

      // 每分钟发送一次事件更新 UI（对应原项目 Line 418）
      eventBus.emit(event_constants.EventBus.readAloudDs, _timeMinute);
    });
  }

  // ==================== 资源释放 ====================

  /// 释放资源
  Future<void> dispose() async {
    // 取消定时器
    _dsTimer?.cancel();
    _dsTimer = null;

    await _flutterTts.stop();
    await _progressController.close();
    await _statusController.close();
  }
}

/// 全局 TTS 服务实例
final ttsService = TtsReadAloudService();
