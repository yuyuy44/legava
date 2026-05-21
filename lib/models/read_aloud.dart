/// 朗读服务Model - 对应原 Android 项目的 ReadAloud.kt
///
/// 负责管理TTS朗读状态、朗读控制等功能
library;

import 'dart:async'; // StreamSubscription
import 'package:flutter_riverpod/legacy.dart'; // StateNotifier
import 'package:flutter_riverpod/flutter_riverpod.dart'
    as riverpod; // ProviderContainer
import 'package:legado_flutter/data/app_database.dart';
import '../helpers/config/app_config.dart';
// TtsManager
import '../services/tts_read_aloud_service.dart'; // TtsReadAloudService
// ReadBookNotifier
import '../constants/event_bus.dart' as event_bus; // EventBus
import '../utils/event_bus_extensions.dart'; // eventBus
import 'read_book.dart'; // ReadBookNotifier, readBookProvider

/// 朗读状态
class ReadAloudState {
  /// 是否正在朗读
  final bool isSpeaking;

  /// 当前朗读的章节索引
  final int chapterIndex;

  /// 当前朗读的段落索引
  final int paragraphIndex;

  /// TTS引擎类型（null=系统TTS, 数字=HTTP TTS ID）
  final String? ttsEngine;

  /// 语速
  final double speechRate;

  /// 音调
  final double pitch;

  /// 音量
  final double volume;

  /// 错误信息
  final String? error;

  const ReadAloudState({
    this.isSpeaking = false,
    this.chapterIndex = 0,
    this.paragraphIndex = 0,
    this.ttsEngine,
    this.speechRate = 1.0,
    this.pitch = 1.0,
    this.volume = 1.0,
    this.error,
  });

  ReadAloudState copyWith({
    bool? isSpeaking,
    int? chapterIndex,
    int? paragraphIndex,
    String? ttsEngine,
    double? speechRate,
    double? pitch,
    double? volume,
    String? error,
  }) {
    return ReadAloudState(
      isSpeaking: isSpeaking ?? this.isSpeaking,
      chapterIndex: chapterIndex ?? this.chapterIndex,
      paragraphIndex: paragraphIndex ?? this.paragraphIndex,
      ttsEngine: ttsEngine ?? this.ttsEngine,
      speechRate: speechRate ?? this.speechRate,
      pitch: pitch ?? this.pitch,
      volume: volume ?? this.volume,
      error: error,
    );
  }
}

/// 朗读服务Notifier
class ReadAloudNotifier extends StateNotifier<ReadAloudState> {
  /// 事件订阅者（用于清理）
  StreamSubscription<dynamic>? _subscription;

  ReadAloudNotifier() : super(const ReadAloudState()) {
    // 注册 EventBus 监听（对应原项目 BaseReadAloudService.observeLiveBus Line 171-177）
    _registerEventListeners();
  }

  /// 注册事件监听器（对应原项目 BaseReadAloudService.observeLiveBus Line 171-177）
  void _registerEventListeners() {
    // 监听 readAloudPlay 事件（对应原项目 Line 172-177）
    _subscription = eventBus.listen(event_bus.EventBus.readAloudPlay, (data) {
      if (data is Map<String, dynamic>) {
        final play = data['play'] as bool? ?? true;
        final chapterIndex = data['chapterIndex'] as int? ?? 0;
        final paragraphIndex = data['paragraphIndex'] as int? ?? 0;
        final textContent = data['textContent'] as String?; // 获取文本内容

        print('ReadAloudNotifier - 收到 readAloudPlay 事件');
        print('  - play: $play');
        print('  - chapterIndex: $chapterIndex');
        print('  - paragraphIndex: $paragraphIndex');
        print('  - textContent length: ${textContent?.length ?? 0}');

        // 启动或停止朗读（对应原项目 newReadAloud Line 231-265）
        if (play) {
          // 使用传入的文本内容启动朗读
          start(
            chapterIndex: chapterIndex,
            paragraphIndex: paragraphIndex,
            textContent: textContent,
          );
        } else {
          pause();
        }
      }
    });
  }

  /// 清理事件监听
  @override
  void dispose() {
    super.dispose();
    _subscription?.cancel();
    _subscription = null;
  }

  /// 开始朗读（对应原项目 ReadAloud.play Line 46-65）
  Future<void> start({
    int chapterIndex = 0,
    int paragraphIndex = 0,
    String? textContent, // 文本内容（可选，由调用方传入）
  }) async {
    state = state.copyWith(
      isSpeaking: true,
      chapterIndex: chapterIndex,
      paragraphIndex: paragraphIndex,
    );

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 更新配置
      await ttsService.updateConfig(
        TtsConfig(
          speechRate: state.speechRate,
          pitch: state.pitch,
          volume: state.volume,
        ),
      );

      // 从 ReadBook 获取当前章节内容（如果未传入）
      final text =
          textContent ??
          await _getCurrentParagraphText(chapterIndex, paragraphIndex);

      if (text.isEmpty) {
        throw Exception('无法获取章节内容');
      }

      final paragraphs = text
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList();
      if (paragraphs.isEmpty) {
        throw Exception('无法获取章节内容');
      }

      // 开始朗读
      await ttsService.play(
        contentList: paragraphs,
        startIndex: paragraphIndex.clamp(0, paragraphs.length - 1),
        startPos: 0,
      );

      print('ReadAloudNotifier.start - 开始朗读');

      event_bus.postEvent(event_bus.EventBus.aloudState, 1);
    } catch (e) {
      state = state.copyWith(isSpeaking: false, error: '开始朗读失败: $e');
      print('ReadAloudNotifier.start - 失败: $e');
    }
  }

  /// 获取当前段落文本（内部方法）
  ///
  /// [chapterIndex] 章节索引
  /// [paragraphIndex] 段落索引
  /// 返回段落文本
  Future<String> _getCurrentParagraphText(
    int chapterIndex,
    int paragraphIndex,
  ) async {
    try {
      // 对应原项目 BaseReadAloudService.newReadAloud Line 234-241
      // 原项目：textChapter = ReadBook.curTextChapter
      //        contentList = textChapter.getNeedReadAloud(0, readAloudByPage, 0)
      //              .split("\n")
      //              .filter { it.isNotEmpty() }
      //
      // Flutter 实现：
      // - 从 ReadBookNotifier 获取 chapterContent
      // - 按段落分割，返回指定段落的内容

      print(
        'ReadAloudNotifier._getCurrentParagraphText - '
        '从 ReadBook 获取章节 $chapterIndex 段落 $paragraphIndex 的内容',
      );

      // 通过全局 ProviderContainer 读取 ReadBook 状态
      // 注意：这不是最佳实践，但可以让功能完整
      // 更好的方案是重构为 Notifier 或通过 EventBus 传递文本
      final container = riverpod.ProviderContainer();
      final readBookState = container.read(readBookProvider);

      if (readBookState.chapterContent == null ||
          readBookState.chapterContent!.isEmpty) {
        print('ReadAloudNotifier._getCurrentParagraphText - 章节内容为空');
        return '';
      }

      // 按段落分割（对应原项目 .split("\n").filter { it.isNotEmpty() }）
      final paragraphs = readBookState.chapterContent!
          .split('\n')
          .where((p) => p.trim().isNotEmpty)
          .toList();

      if (paragraphs.isEmpty) {
        print('ReadAloudNotifier._getCurrentParagraphText - 没有段落');
        return '';
      }

      // 获取指定段落（对应原项目 Line 253: nowSpeak = ...）
      if (paragraphIndex >= 0 && paragraphIndex < paragraphs.length) {
        final paragraph = paragraphs[paragraphIndex];
        print(
          'ReadAloudNotifier._getCurrentParagraphText - '
          '获取到段落 $paragraphIndex，长度: ${paragraph.length}',
        );
        return paragraph;
      } else {
        print(
          'ReadAloudNotifier._getCurrentParagraphText - '
          '段落索引 $paragraphIndex 超出范围 (0-${paragraphs.length - 1})',
        );
        // 如果索引超出范围，返回第一个段落
        return paragraphs.isNotEmpty ? paragraphs.first : '';
      }
    } catch (e) {
      print('ReadAloudNotifier._getCurrentParagraphText - 错误: $e');
      return '';
    }
  }

  /// 停止朗读（对应原项目 ReadAloud.stop Line 96-102）
  Future<void> stop() async {
    if (!state.isSpeaking) return;

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 停止朗读
      await ttsService.stop();

      state = state.copyWith(isSpeaking: false);

      print('ReadAloudNotifier.stop - 停止朗读');

      event_bus.postEvent(event_bus.EventBus.aloudState, 0);
    } catch (e) {
      state = state.copyWith(error: '停止朗读失败: $e');
      print('ReadAloudNotifier.stop - 失败: $e');
    }
  }

  /// 更新朗读引擎类（对应原项目 ReadAloud.upReadAloudClass Line 41-44）
  ///
  /// 功能：
  /// 1. 停止当前朗读服务
  /// 2. 根据配置重新选择朗读引擎（系统TTS 或 HTTP TTS）
  ///
  /// 对应原项目:
  /// ```kotlin
  /// fun upReadAloudClass() {
  ///     stop(appCtx)
  ///     aloudClass = getReadAloudClass()
  /// }
  /// ```
  Future<void> upReadAloudClass() async {
    print('ReadAloudNotifier.upReadAloudClass - 开始更新朗读引擎');

    try {
      // 1. 停止当前朗读服务
      if (state.isSpeaking) {
        await stop();
        print('ReadAloudNotifier.upReadAloudClass - 已停止当前朗读');
      }

      // 2. 根据配置重新选择朗读引擎
      final config = AppConfig();
      final selectedEngine = await _getReadAloudEngine(config);

      print('ReadAloudNotifier.upReadAloudClass - 选择朗读引擎: $selectedEngine');

      // 3. 更新状态中的引擎类型
      state = state.copyWith(ttsEngine: selectedEngine, isSpeaking: false);

      print('ReadAloudNotifier.upReadAloudClass - 更新完成');
    } catch (e) {
      print('ReadAloudNotifier.upReadAloudClass - 失败: $e');
      state = state.copyWith(error: '更新朗读引擎失败: $e');
    }
  }

  /// 获取朗读引擎类型（内部方法）
  ///
  /// 对应原项目 ReadAloud.getReadAloudClass() Line 27-39
  ///
  /// 返回：
  /// - 'system_tts': 系统 TTS
  /// - 'http_tts_{id}': HTTP TTS（{id} 为 HTTP TTS 的 ID）
  Future<String> _getReadAloudEngine(AppConfig config) async {
    try {
      // 1. 检查是否使用 HTTP TTS
      if (config.ttsEngine == 'httpTTS') {
        // 2. 检查 HTTP TTS ID 是否有效
        final httpTTSId = config.httpTTSId;
        if (httpTTSId > 0) {
          // 3. 查询 HTTP TTS 是否存在
          final httpTTS = await appDb.httpTTSDao.get(httpTTSId);

          if (httpTTS != null) {
            print(
              'ReadAloudNotifier._getReadAloudEngine - 使用 HTTP TTS: ${httpTTS.name} (ID: $httpTTSId)',
            );
            return 'http_tts_$httpTTSId';
          } else {
            print(
              'ReadAloudNotifier._getReadAloudEngine - HTTP TTS 不存在，回退到系统 TTS',
            );
          }
        } else {
          print(
            'ReadAloudNotifier._getReadAloudEngine - HTTP TTS ID 无效，回退到系统 TTS',
          );
        }
      }

      // 4. 默认使用系统 TTS
      print('ReadAloudNotifier._getReadAloudEngine - 使用系统 TTS');
      return 'system_tts';
    } catch (e) {
      print('ReadAloudNotifier._getReadAloudEngine - 错误: $e，回退到系统 TTS');
      return 'system_tts';
    }
  }

  /// 暂停朗读（对应原项目 ReadAloud.pause Line 80-86）
  Future<void> pause() async {
    if (!state.isSpeaking) return;

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 暂停朗读
      await ttsService.pause();

      state = state.copyWith(isSpeaking: false);

      print('ReadAloudNotifier.pause - 暂停朗读');

      event_bus.postEvent(event_bus.EventBus.aloudState, 0);
    } catch (e) {
      state = state.copyWith(error: '暂停朗读失败: $e');
      print('ReadAloudNotifier.pause - 失败: $e');
    }
  }

  /// 恢复朗读（对应原项目 ReadAloud.resume Line 88-94）
  Future<void> resume() async {
    if (state.isSpeaking) return;

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 继续朗读
      await ttsService.resume();

      state = state.copyWith(isSpeaking: true);

      print('ReadAloudNotifier.resume - 恢复朗读');

      event_bus.postEvent(event_bus.EventBus.aloudState, 1);
    } catch (e) {
      state = state.copyWith(error: '恢复朗读失败: $e');
      print('ReadAloudNotifier.resume - 失败: $e');
    }
  }

  /// 切换朗读状态
  Future<void> toggle() async {
    if (state.isSpeaking) {
      await pause();
    } else {
      await resume();
    }
  }

  /// 下一段落（对应原项目 ReadAloud.nextParagraph Line 112-118）
  Future<void> nextParagraph() async {
    if (!state.isSpeaking) {
      print('ReadAloudNotifier.nextParagraph - 当前不在播放状态');
      return;
    }

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 调用 TtsReadAloudService 的公共方法
      await ttsService.nextParagraph();

      // 更新段落索引（+1）
      state = state.copyWith(paragraphIndex: state.paragraphIndex + 1);

      print('ReadAloudNotifier.nextParagraph - 下一段落: ${state.paragraphIndex}');

      // 发送事件总线通知
      // EventBus.emit(EventBus.nextParagraph);
    } catch (e) {
      state = state.copyWith(error: '下一段落失败: $e');
      print('ReadAloudNotifier.nextParagraph - 失败: $e');
    }
  }

  /// 上一段落（对应原项目 ReadAloud.prevParagraph Line 104-110）
  Future<void> prevParagraph() async {
    if (!state.isSpeaking) {
      print('ReadAloudNotifier.prevParagraph - 当前不在播放状态');
      return;
    }

    if (state.paragraphIndex <= 0) {
      print('ReadAloudNotifier.prevParagraph - 已在第一段');
      return;
    }

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 调用 TtsReadAloudService 的公共方法
      await ttsService.prevParagraph();

      // 更新段落索引（-1）
      state = state.copyWith(paragraphIndex: state.paragraphIndex - 1);

      print('ReadAloudNotifier.prevParagraph - 上一段落: ${state.paragraphIndex}');

      // 发送事件总线通知
      // EventBus.emit(EventBus.prevParagraph);
    } catch (e) {
      state = state.copyWith(error: '上一段落失败: $e');
      print('ReadAloudNotifier.prevParagraph - 失败: $e');
    }
  }

  /// 更新语速并刷新播放（对应原项目 ReadAloud.upTtsSpeechRate）
  Future<void> upTtsSpeechRate() async {
    final rate = (AppConfig.instance.speechRatePlay + 5) / 10.0;
    await adjustSpeechRate(rate);
    if (state.isSpeaking) {
      await pause();
      await resume();
    }
  }

  /// 调整语速（对应原项目 ReadAloud.upTtsSpeechRate Line 120-126）
  Future<void> adjustSpeechRate(double rate) async {
    if (rate < 0.5 || rate > 3.0) {
      state = state.copyWith(error: '语速范围为 0.5 - 3.0');
      return;
    }

    state = state.copyWith(speechRate: rate);

    try {
      final ttsService = TtsReadAloudService();
      await ttsService.setSpeechRate(rate);
    } catch (e) {
      state = state.copyWith(error: '调整语速失败: $e');
    }
  }

  /// 调整音调
  void adjustPitch(double pitch) {
    if (pitch < 0.5 || pitch > 2.0) {
      state = state.copyWith(error: '音调范围为 0.5 - 2.0');
      return;
    }

    state = state.copyWith(pitch: pitch);

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 更新音调
      ttsService.setPitch(pitch);

      print('ReadAloudNotifier.adjustPitch - 音调: $pitch');
    } catch (e) {
      state = state.copyWith(error: '调整音调失败: $e');
      print('ReadAloudNotifier.adjustPitch - 失败: $e');
    }
  }

  /// 设置TTS引擎
  void setTtsEngine(String? engine) {
    state = state.copyWith(ttsEngine: engine);

    // 更新朗读引擎类
    upReadAloudClass();
  }

  /// 设置定时关闭（对应原项目 ReadAloud.setTimer Line 128-135）
  ///
  /// [minute] 定时关闭时间（分钟），0 表示取消定时
  void setTimer(int minute) {
    if (!state.isSpeaking) {
      print('ReadAloudNotifier.setTimer - 当前不在播放状态，忽略定时设置');
      return;
    }

    try {
      // 获取 TTS 朗读服务实例
      final ttsService = TtsReadAloudService();

      // 设置定时器
      ttsService.setTimer(minute);

      print('ReadAloudNotifier.setTimer - 设置定时关闭: $minute 分钟');
    } catch (e) {
      state = state.copyWith(error: '设置定时关闭失败: $e');
      print('ReadAloudNotifier.setTimer - 失败: $e');
    }
  }

  /// 清除朗读状态
  void clear() {
    state = const ReadAloudState();
  }
}

/// ReadAloud Provider
final readAloudProvider =
    StateNotifierProvider<ReadAloudNotifier, ReadAloudState>((ref) {
      return ReadAloudNotifier();
    });
