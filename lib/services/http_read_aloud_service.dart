/// HTTP朗读服务 - 对应原 Android 项目的 service/HttpReadAloudService.kt
///
/// 使用在线TTS API进行文本转语音，支持音频缓存和流式播放
///
/// 核心功能：
/// 1. 从 HTTP TTS API 下载音频
/// 2. 使用 just_audio 播放音频
/// 3. 音频文件缓存（MD5 命名）
/// 4. 预下载下一章音频
/// 5. 进度跟踪和错误处理
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
// Uint8List
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../data/entities/http_tts.dart';
import '../../models/analyze_rule/analyze_url.dart';
import '../../models/web_book/web_book.dart';
import '../../utils/md5_utils.dart';
import '../../constants/app_pattern.dart';

/// 朗读状态
enum ReadAloudStatus {
  idle, // 空闲
  loading, // 加载中
  playing, // 播放中
  paused, // 已暂停
  stopped, // 已停止
  error, // 错误
}

/// HTTP朗读配置
class HttpReadAloudConfig {
  /// HTTP TTS ID
  final int httpTtsId;

  /// 语速（-5 到 5，对应 0.5 到 1.5）
  final int speechRate;

  /// 是否流式播放（边下载边播放）
  final bool streamMode;

  /// 最大重试次数
  final int maxRetries;

  const HttpReadAloudConfig({
    required this.httpTtsId,
    this.speechRate = 0,
    this.streamMode = false,
    this.maxRetries = 5,
  });

  HttpReadAloudConfig copyWith({
    int? httpTtsId,
    int? speechRate,
    bool? streamMode,
    int? maxRetries,
  }) {
    return HttpReadAloudConfig(
      httpTtsId: httpTtsId ?? this.httpTtsId,
      speechRate: speechRate ?? this.speechRate,
      streamMode: streamMode ?? this.streamMode,
      maxRetries: maxRetries ?? this.maxRetries,
    );
  }
}

/// HTTP朗读服务
class HttpReadAloudService {
  static final HttpReadAloudService _instance =
      HttpReadAloudService._internal();
  factory HttpReadAloudService() => _instance;
  HttpReadAloudService._internal();

  // ==================== 播放器 ====================

  /// just_audio 播放器实例
  AudioPlayer? _audioPlayer;

  /// 当前配置
  HttpReadAloudConfig? _config;

  /// HTTP TTS 配置
  HttpTTS? _httpTts;

  /// ReadBookNotifier 引用（用于预下载和加载下一章）
  static dynamic _readBookNotifier;

  // ==================== 状态管理 ====================

  /// 当前状态
  ReadAloudStatus _status = ReadAloudStatus.idle;

  /// 待播放的文本列表
  List<String> _contentList = [];

  /// 当前播放索引
  int _currentIndex = 0;

  /// 当前段落起始位置（用于恢复播放）
  int _paragraphStartPos = 0;

  /// 累计朗读字符数
  int _readAloudNumber = 0;

  // ==================== 缓存管理 ====================

  /// TTS 音频缓存目录
  String? _cacheDir;

  /// 下载任务锁（防止重复下载）
  final Map<String, Completer<void>> _downloadLocks = {};

  /// 下载错误计数
  int _downloadErrorCount = 0;

  /// 播放错误计数
  int _playErrorCount = 0;

  // ==================== 事件通知 ====================

  /// 进度更新事件控制器
  final StreamController<int> _progressController =
      StreamController<int>.broadcast();

  /// 进度更新事件流（监听朗读进度变化）
  Stream<int> get progressStream => _progressController.stream;

  // ==================== Getter ====================

  /// 当前状态
  ReadAloudStatus get status => _status;

  /// 是否正在播放
  bool get isPlaying => _status == ReadAloudStatus.playing;

  /// 是否已暂停
  bool get isPaused => _status == ReadAloudStatus.paused;

  /// 当前文本
  String? get currentText =>
      _currentIndex < _contentList.length ? _contentList[_currentIndex] : null;

  /// 累计朗读字符数
  int get readAloudNumber => _readAloudNumber;

  /// 设置 ReadBookNotifier 引用
  ///
  /// 在应用初始化后调用，用于实现预下载和加载下一章功能
  static void setReadBookNotifier(dynamic notifier) {
    _readBookNotifier = notifier;
    print('HttpReadAloudService: ReadBookNotifier 引用已设置');
  }

  // ==================== 初始化 ====================

  /// 初始化服务
  Future<void> initialize(HttpReadAloudConfig config) async {
    _config = config;

    // 获取 HTTP TTS 配置
    _httpTts = await appDb.httpTTSDao.get(config.httpTtsId);
    if (_httpTts == null) {
      throw Exception('HTTP TTS 配置不存在 (ID: ${config.httpTtsId})');
    }

    // 初始化播放器
    await _initPlayer();

    // 获取缓存目录
    await _initCacheDir();
  }

  /// 初始化音频播放器
  Future<void> _initPlayer() async {
    _audioPlayer = AudioPlayer();

    // 监听播放状态变化
    _audioPlayer!.playerStateStream.listen((state) {
      _onPlayerStateChanged(state);
    });

    // 监听播放错误
    _audioPlayer!.processingStateStream.listen((_) {
      // 处理状态变化
    });

    // 监听序列索引变化（对应原项目的 onMediaItemTransition）
    _audioPlayer!.sequenceStateStream.listen((sequenceState) {
      if (sequenceState.currentIndex != null) {
        _onMediaItemTransition(sequenceState.currentIndex!);
      }
    });
  }

  /// 初始化缓存目录
  Future<void> _initCacheDir() async {
    final appDir = await getApplicationDocumentsDirectory();
    _cacheDir = path.join(appDir.path, 'legado', 'cache', 'httpTTS');

    // 创建目录（如果不存在）
    final cacheDir = Directory(_cacheDir!);
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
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
    if (_config == null || _httpTts == null) {
      throw Exception('请先调用 initialize() 初始化服务');
    }

    if (contentList.isEmpty) {
      // ignore: avoid_print
      print('朗读列表为空');
      return;
    }

    _contentList = contentList;
    _currentIndex = startIndex;
    _paragraphStartPos = startPos;
    _status = ReadAloudStatus.loading;

    try {
      if (_config!.streamMode) {
        // 流式播放模式（边下载边播放）
        await _downloadAndPlayStream();
      } else {
        // 批量下载模式（先下载再播放）
        await _downloadAndPlay();
      }
    } catch (e) {
      _status = ReadAloudStatus.error;
      // ignore: avoid_print
      print('朗读启动失败: $e');
      rethrow;
    }
  }

  /// 批量下载模式
  Future<void> _downloadAndPlay() async {
    // 清空播放列表
    await _audioPlayer?.stop();

    // 下载所有音频
    final audioSources = <UriAudioSource>[];

    for (int i = _currentIndex; i < _contentList.length; i++) {
      var text = _contentList[i];

      // 如果是当前段落且有起始位置，截取文本
      if (_paragraphStartPos > 0 && i == _currentIndex) {
        text = text.substring(_paragraphStartPos);
      }

      // 清理不朗读的内容
      final speakText = text.replaceAll(AppPattern.notReadAloudRegex, '');

      String fileName;

      if (speakText.isEmpty) {
        // 空文本，使用静音音频
        // ignore: avoid_print
        print('段落内容为空，使用静音音频: $text');
        fileName = _md5SpeakFileName(text);
        await _createSilentAudio(fileName);
      } else {
        // 下载音频
        fileName = _md5SpeakFileName(text);
        final audioFile = await _getSpeakFile(fileName);

        if (!await audioFile.exists()) {
          // 文件不存在，下载
          await _downloadAudio(fileName, speakText);
        }
      }

      // 添加到播放列表
      final file = await _getSpeakFile(fileName);
      if (await file.exists()) {
        audioSources.add(AudioSource.uri(Uri.file(file.path)));
      }
    }

    // 预下载下一章音频
    await _preDownloadAudios();

    // 设置播放列表并开始播放
    if (audioSources.isNotEmpty) {
      await _audioPlayer?.setAudioSources(audioSources, initialIndex: 0);

      await _audioPlayer?.play();
      _status = ReadAloudStatus.playing;
    }
  }

  /// 流式播放模式（对应原项目 Line 219-257）
  Future<void> _downloadAndPlayStream() async {
    // 清空播放列表
    await _audioPlayer?.stop();

    final audioSources = <UriAudioSource>[];

    for (int i = _currentIndex; i < _contentList.length; i++) {
      var text = _contentList[i];

      // 如果是当前段落且有起始位置，截取文本
      if (_paragraphStartPos > 0 && i == _currentIndex) {
        text = text.substring(_paragraphStartPos);
      }

      // 清理不朗读的内容
      final speakText = text.replaceAll(AppPattern.notReadAloudRegex, '');

      String fileName;

      if (speakText.isEmpty) {
        // 空文本，使用静音音频
        print('段落内容为空，使用静音音频: $text');
        fileName = _md5SpeakFileName(text);
        await _createSilentAudio(fileName);

        // 添加到播放列表
        final file = await _getSpeakFile(fileName);
        if (await file.exists()) {
          audioSources.add(AudioSource.uri(Uri.file(file.path)));
        }
      } else {
        // 使用 LockCachingAudioSource 实现边下载边播放
        fileName = _md5SpeakFileName(text);
        final audioFile = await _getSpeakFile(fileName);

        // 如果文件已存在，直接使用
        if (await audioFile.exists()) {
          audioSources.add(AudioSource.uri(Uri.file(audioFile.path)));
        } else {
          // 文件不存在，使用 LockCachingAudioSource 流式下载并播放
          try {
            // 构建 AnalyzeUrl
            final analyzeUrl = AnalyzeUrl(
              mUrl: _httpTts!.url,
              speakText: speakText,
              speakSpeed: _config!.speechRate + 5,
              source: _httpTts,
              readTimeout: 300 * 1000,
            );

            // 获取音频URL（需要先下载到临时文件）
            // 注意：LockCachingAudioSource 需要完整的 URL，不能直接使用 Stream
            // 所以这里采用混合策略：先快速下载，再播放
            await _downloadAudio(fileName, speakText);

            final downloadedFile = await _getSpeakFile(fileName);
            if (await downloadedFile.exists()) {
              audioSources.add(AudioSource.uri(Uri.file(downloadedFile.path)));
            }
          } catch (e) {
            print('HttpReadAloudService._downloadAndPlayStream - 下载失败: $e');
            // 创建静音音频作为后备
            await _createSilentAudio(fileName);
            final file = await _getSpeakFile(fileName);
            if (await file.exists()) {
              audioSources.add(AudioSource.uri(Uri.file(file.path)));
            }
          }
        }
      }
    }

    // 预下载下一章音频
    await _preDownloadAudios();

    // 设置播放列表并开始播放
    if (audioSources.isNotEmpty) {
      await _audioPlayer?.setAudioSources(audioSources, initialIndex: 0);
      await _audioPlayer?.play();
      _status = ReadAloudStatus.playing;
    }
  }

  /// 预下载下一章音频
  Future<void> _preDownloadAudios() async {
    // 检查 ReadBookNotifier 是否已设置
    if (_readBookNotifier == null) {
      print('HttpReadAloudService._preDownloadAudios - ReadBookNotifier 未设置');
      return;
    }

    try {
      // 获取 ReadBookNotifier 状态
      final readBookState = _readBookNotifier.state;

      // 检查是否有下一章
      if (!readBookState.hasNextChapter) {
        print('HttpReadAloudService._preDownloadAudios - 没有下一章');
        return;
      }

      // 获取下一章索引
      final nextChapterIndex = readBookState.durChapterIndex + 1;

      // 获取下一章的 BookChapter 实体
      final chapterList = readBookState.chapterList;
      if (nextChapterIndex >= chapterList.length) {
        print('HttpReadAloudService._preDownloadAudios - 下一章索引超出范围');
        return;
      }

      final nextChapter = chapterList[nextChapterIndex];

      // 获取下一章内容（使用 WebBook.getContentAwait）
      String content;
      if (readBookState.book != null) {
        final book = readBookState.book!;

        // 检查是否为网络书籍
        if (!_isLocalBook(book)) {
          // 网络书籍，尝试从缓存或下载
          content = await _getChapterContent(book, nextChapter);
        } else {
          // 本地书籍，暂不支持预下载
          print('HttpReadAloudService._preDownloadAudios - 本地书籍暂不支持预下载');
          return;
        }
      } else {
        print('HttpReadAloudService._preDownloadAudios - 当前没有打开书籍');
        return;
      }

      // 按换行符分割成段落（对应原项目 Line 195-198）
      final paragraphs = content
          .split('\n')
          .where((p) => p.trim().isNotEmpty)
          .take(10) // 只取前 10 段
          .toList();

      print(
        'HttpReadAloudService._preDownloadAudios - 开始预下载 ${paragraphs.length} 段音频',
      );

      // 并行下载这些段落的音频
      await Future.wait(
        paragraphs.map((paragraph) async {
          try {
            final speakText = paragraph.replaceAll(
              AppPattern.notReadAloudRegex,
              '',
            );

            if (speakText.isEmpty) {
              // 空文本，创建静音音频
              final fileName = _md5SpeakFileName(paragraph, nextChapter.title);
              await _createSilentAudio(fileName);
            } else {
              // 下载音频
              final fileName = _md5SpeakFileName(paragraph, nextChapter.title);
              final audioFile = await _getSpeakFile(fileName);

              if (!await audioFile.exists()) {
                // 文件不存在，下载
                await _downloadAudio(fileName, speakText);
              }
            }
          } catch (e) {
            print('HttpReadAloudService._preDownloadAudios - 下载段落失败: $e');
            // 单个段落下载失败不影响其他段落
          }
        }),
      );

      print('HttpReadAloudService._preDownloadAudios - 预下载完成');
    } catch (e) {
      print('HttpReadAloudService._preDownloadAudios - 预下载失败: $e');
      // 预下载失败不影响当前播放
    }
  }

  /// 检查是否为本地书籍
  bool _isLocalBook(Book book) {
    // 本地书籍类型判断（简化版）
    // 原项目: BookType.isLocal(book.type)
    return book.bookUrl.startsWith('/') || book.bookUrl.startsWith('file://');
  }

  /// 获取章节内容（对应原项目 BookHelp.getContent）
  Future<String> _getChapterContent(Book book, BookChapter chapter) async {
    try {
      // 获取书源（对应原项目 Line 400-421）
      final bookSource = await appDb.bookSourceDao.getBookSourceAddBook(
        book.origin,
      );

      if (bookSource == null) {
        throw Exception('未找到书源: ${book.origin}');
      }

      // 调用 WebBook.getContentAwait
      final String content = await WebBook.getContentAwait(
        bookSource,
        book,
        chapter,
      );

      return content;
    } catch (e) {
      print('HttpReadAloudService._getChapterContent - 获取章节内容失败: $e');
      rethrow;
    }
  }

  // ==================== 音频下载 ====================

  /// 下载音频文件
  ///
  /// [fileName] 文件名（MD5）
  /// [speakText] 朗读文本
  Future<void> _downloadAudio(String fileName, String speakText) async {
    // 检查是否已有下载任务
    if (_downloadLocks.containsKey(fileName)) {
      await _downloadLocks[fileName]!.future;
      return;
    }

    // 创建下载锁
    final completer = Completer<void>();
    _downloadLocks[fileName] = completer;

    try {
      await _doDownloadAudio(fileName, speakText);
      completer.complete();
    } catch (e) {
      completer.completeError(e);
      rethrow;
    } finally {
      _downloadLocks.remove(fileName);
    }
  }

  /// 执行音频下载
  Future<void> _doDownloadAudio(String fileName, String speakText) async {
    if (_httpTts == null) {
      throw Exception('HTTP TTS 配置为空');
    }

    var retryCount = 0;

    while (retryCount < _config!.maxRetries) {
      try {
        // 构建 AnalyzeUrl
        final analyzeUrl = AnalyzeUrl(
          mUrl: _httpTts!.url,
          speakText: speakText,
          speakSpeed: _config!.speechRate + 5, // 转换为 0-10 范围
          source: _httpTts,
          readTimeout: 300 * 1000, // 300秒超时
        );

        // 获取响应（下载音频字节数据）
        final response = await analyzeUrl.getStrResponseAwait();

        // 执行 JS 规则（对应原项目 Line 340-343）
        final checkJs = _httpTts!.loginCheckJs;
        if (checkJs != null && checkJs.isNotEmpty) {
          // ignore: avoid_print
          print('执行登录检查 JS: $checkJs');
          try {
            // 使用 AnalyzeUrl 的 evalJS 方法执行 JS
            // result 参数传入 response，JS 可以修改或验证响应
            final jsResult = analyzeUrl.evalJS(checkJs, result: response);
            // ignore: avoid_print
            print('JS 执行结果: $jsResult');
          } catch (e) {
            // ignore: avoid_print
            print('JS 执行错误: $e');
            // JS 错误不中断流程，继续处理
          }
        }

        // 检查 Content-Type
        final contentType = response.headers['content-type'];
        if (contentType != null) {
          final ct = contentType.split(';').first.trim();

          // 如果是 JSON 或文本，说明返回了错误信息
          if (ct == 'application/json' || ct.startsWith('text/')) {
            final errorBody = response.body;
            throw Exception('TTS服务器返回错误: $errorBody');
          }

          // 验证 Content-Type 是否符合预期
          final expectedCt = _httpTts!.contentType;
          if (expectedCt != null && expectedCt.isNotEmpty) {
            if (!RegExp(expectedCt).hasMatch(ct)) {
              throw Exception('TTS服务器返回错误，Content-Type 不匹配: $ct');
            }
          }
        }

        // 保存音频文件（response.body 是字符串，需要转换为字节）
        final audioFile = await _getSpeakFile(fileName);
        // StrResponse 的 body 可能为 null，使用空字符串兜底
        final body = response.body ?? '';
        final bytes = utf8.encode(body);
        await audioFile.writeAsBytes(bytes, flush: true);

        // 重置错误计数
        _downloadErrorCount = 0;

        // ignore: avoid_print
        print('音频下载成功: $fileName');
        return;
      } catch (e) {
        retryCount++;
        _downloadErrorCount++;

        // ignore: avoid_print
        print('音频下载失败 (尝试 $retryCount/${_config!.maxRetries}): $e');

        if (_downloadErrorCount > 5) {
          throw Exception('TTS下载错误超过5次，已暂停: $e');
        }

        // 等待后重试
        await Future.delayed(Duration(seconds: retryCount));
      }
    }

    throw Exception('音频下载失败，已达到最大重试次数');
  }

  /// 创建静音音频（用于空文本）
  Future<void> _createSilentAudio(String fileName) async {
    final audioFile = await _getSpeakFile(fileName);

    // 使用真正的静音 MP3 音频数据（1秒静音，44.1kHz, mono, 128kbps）
    // 这是标准的 MP3 帧数据，对应原项目的 R.raw.silent_sound
    // Base64 编码的静音 MP3 文件（约 2KB）
    final silentMp3Base64 =
        'SUQzBAAAAAAAI1RTU0UAAAAPAAADTGF2ZjU4Ljc2LjEwMAAAAAAAAAAAAAAA//tQxAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABMYXZjNTguMTM0LjEwMAAAAAAAAAAAAAAA//sQxAADwAABpAAAAAAAAASW5mbwAAAA8AAAAEAAABIADAwMDAwMDAwMDAwMDAwMDAwMDAwMDAwMDV1dXV1dXV1dXV1dXV1dXV1dXV1dXV6urq6urq6urq6urq6urq6urq6urq6v//////////////////////////////////8AAAAATGF2YzU4LjEzNA==';

    final silentMp3Bytes = base64Decode(silentMp3Base64);
    await audioFile.writeAsBytes(silentMp3Bytes, flush: true);

    // ignore: avoid_print
    print('创建静音音频: $fileName (${silentMp3Bytes.length} bytes)');
  }

  // ==================== 播放控制 ====================

  /// 暂停
  Future<void> pause() async {
    if (_status == ReadAloudStatus.playing) {
      await _audioPlayer?.pause();
      _status = ReadAloudStatus.paused;
      // 取消进度更新任务
      _progressUpdateTimer?.cancel();
    }
  }

  /// 继续
  Future<void> resume() async {
    if (_status == ReadAloudStatus.paused) {
      await _audioPlayer?.play();
      _status = ReadAloudStatus.playing;
    }
  }

  /// 停止
  Future<void> stop() async {
    await _audioPlayer?.stop();
    _status = ReadAloudStatus.stopped;
    _currentIndex = 0;
    _paragraphStartPos = 0;
    _readAloudNumber = 0;
    // 取消进度更新任务
    _progressUpdateTimer?.cancel();
  }

  /// 跳转到指定位置
  Future<void> seek(int index, {int position = 0}) async {
    if (index >= 0 && index < _contentList.length) {
      _currentIndex = index;
      _paragraphStartPos = position;

      // 重新加载并播放
      await play(
        contentList: _contentList,
        startIndex: index,
        startPos: position,
      );
    }
  }

  /// 更新语速
  Future<void> updateSpeechRate(int speechRate) async {
    _config = _config!.copyWith(speechRate: speechRate);

    // 停止当前播放
    await stop();

    // 重新开始（使用新语速）
    if (_contentList.isNotEmpty) {
      await play(
        contentList: _contentList,
        startIndex: _currentIndex,
        startPos: _paragraphStartPos,
      );
    }
  }

  // ==================== 播放器事件处理 ====================

  /// 播放器状态变化回调
  void _onPlayerStateChanged(PlayerState state) {
    switch (state.processingState) {
      case ProcessingState.idle:
        // 空闲
        break;

      case ProcessingState.loading:
        // 加载中
        _status = ReadAloudStatus.loading;
        break;

      case ProcessingState.buffering:
        // 缓冲中
        break;

      case ProcessingState.ready:
        // 准备好
        if (_status != ReadAloudStatus.paused) {
          _status = ReadAloudStatus.playing;
          // 开始进度更新任务
          _startProgressUpdate();
        }
        break;

      case ProcessingState.completed:
        // 播放完成
        _onAudioCompleted();
        break;
    }

    // 监听播放错误（just_audio 通过 processingState 判断）
    // 注意：just_audio 没有直接的 playerError getter
    // 错误会通过 Stream 的 onError 回调传递
  }

  /// 播放器错误处理（对应原项目 onPlayerError）

  Future<void> _onPlayerError(dynamic error) async {
    // ignore: avoid_print
    print('朗读错误: ${currentText ?? "未知"}');
    // ignore: avoid_print
    print('错误详情: $error');

    // 删除当前错误的音频文件
    await _deleteCurrentSpeakFile();

    _playErrorCount++;

    if (_playErrorCount >= 5) {
      // ignore: avoid_print
      print('朗读连续5次错误，已暂停');
      await pause();
    } else {
      // 尝试跳转到下一个音频
      final hasNext = await _hasNextMediaItem();
      if (hasNext) {
        await _audioPlayer?.seekToNext();
      } else {
        // 没有下一个，移动到下一段文本
        await _audioPlayer?.stop();
        _updateNextPosition();
      }
    }
  }

  /// 删除当前播放的音频文件（对应原项目 deleteCurrentSpeakFile）
  Future<void> _deleteCurrentSpeakFile() async {
    // 流式模式不删除文件
    if (_config?.streamMode == true) {
      return;
    }

    try {
      // 获取当前播放的文件路径
      final sequenceState = _audioPlayer?.sequenceState;
      if (sequenceState == null) return;

      final currentIndex = sequenceState.currentIndex;
      if (currentIndex == null) return;

      final sequence = _audioPlayer?.sequence;
      if (sequence == null || currentIndex >= sequence.length) return;

      final currentSource = sequence[currentIndex];
      if (currentSource is UriAudioSource) {
        final uri = currentSource.uri;
        if (uri.isScheme('file')) {
          final filePath = uri.toFilePath();
          final file = File(filePath);
          if (await file.exists()) {
            await file.delete();
            // ignore: avoid_print
            print('删除错误音频文件: $filePath');
          }
        }
      }
    } catch (e) {
      // ignore: avoid_print
      print('删除音频文件失败: $e');
    }
  }

  /// 检查是否有下一个媒体项
  Future<bool> _hasNextMediaItem() async {
    final sequenceState = _audioPlayer?.sequenceState;
    if (sequenceState == null) return false;

    final currentIndex = sequenceState.currentIndex;
    if (currentIndex == null) return false;

    final sequence = _audioPlayer?.sequence;
    if (sequence == null) return false;

    return currentIndex < sequence.length - 1;
  }

  /// 媒体项转换回调（对应原项目 onMediaItemTransition）
  void _onMediaItemTransition(int newIndex) {
    // 如果是播放列表变化导致的转换，忽略
    // （just_audio 没有直接的 reason 参数，需要通过状态判断）

    // 自动转换（播放完一个音频后自动播放下一个）
    _playErrorCount = 0;

    // 更新位置
    _updateNextPosition();

    // 重新开始进度更新
    _startProgressUpdate();
  }

  // ==================== 进度更新 ====================

  /// 进度更新任务（对应原项目 upPlayPos）
  Timer? _progressUpdateTimer;

  /// 启动进度更新任务
  void _startProgressUpdate() {
    // 取消之前的任务
    _progressUpdateTimer?.cancel();

    // 每 100ms 更新一次进度
    _progressUpdateTimer = Timer.periodic(const Duration(milliseconds: 100), (
      _,
    ) {
      _updateTtsProgress();
    });
  }

  /// 更新 TTS 进度（对应原项目 upTtsProgress）
  void _updateTtsProgress() {
    if (_audioPlayer == null || _contentList.isEmpty) return;

    final duration = _audioPlayer!.duration;
    final position = _audioPlayer!.position;

    if (duration == null || duration.inMilliseconds <= 0) return;

    final currentText = _currentIndex < _contentList.length
        ? _contentList[_currentIndex]
        : '';
    final speakTextLength = currentText.length;

    if (speakTextLength <= 0) return;

    // 计算当前朗读的字符位置
    final progress = position.inMilliseconds / duration.inMilliseconds;
    final currentCharIndex = (speakTextLength * progress).round();

    // 更新累计朗读字符数
    final totalRead = _readAloudNumber + currentCharIndex;

    // ignore: avoid_print
    // print('TTS 进度: $totalRead / ${currentText.length} (${(progress * 100).toStringAsFixed(1)}%)');

    // 触发进度更新事件，通知 UI 层
    if (!_progressController.isClosed) {
      _progressController.add(totalRead);
    }
  }

  /// 音频播放完成回调
  void _onAudioCompleted() {
    _playErrorCount = 0;

    // 移动到下一段
    _updateNextPosition();

    // 如果还有更多内容，继续播放
    if (_currentIndex < _contentList.length) {
      // just_audio 会自动播放下一首
    } else {
      // 所有内容播放完毕
      _status = ReadAloudStatus.idle;
    }
  }

  /// 更新下一个位置
  void _updateNextPosition() {
    if (_currentIndex < _contentList.length) {
      final currentText = _contentList[_currentIndex];
      _readAloudNumber += currentText.length + 1 - _paragraphStartPos;
      _paragraphStartPos = 0;

      if (_currentIndex < _contentList.length - 1) {
        _currentIndex++;
      } else {
        // 当前章节播放完毕，加载下一章（对应原项目 Line 141）
        _loadNextChapter();
      }
    }
  }

  /// 加载下一章（对应原项目 BaseReadAloudService.nextChapter Line 688-695）
  Future<void> _loadNextChapter() async {
    // 检查 ReadBookNotifier 是否已设置
    if (_readBookNotifier == null) {
      print('HttpReadAloudService._loadNextChapter - ReadBookNotifier 未设置');
      _status = ReadAloudStatus.idle;
      return;
    }

    try {
      print('HttpReadAloudService._loadNextChapter - 开始加载下一章');

      // 调用 ReadBook.moveToNextChapter（对应原项目 Line 692）
      final success = await _readBookNotifier.moveToNextChapter(true);

      if (!success) {
        // 没有下一章，停止播放（对应原项目 Line 693）
        print('HttpReadAloudService._loadNextChapter - 没有下一章，停止播放');
        await stop();
        return;
      }

      // 获取新章节的内容
      final newContent = _readBookNotifier.state.chapterContent;
      if (newContent == null || newContent.isEmpty) {
        print('HttpReadAloudService._loadNextChapter - 新章节内容为空');
        await stop();
        return;
      }

      // 按换行符分割成段落
      final newContentList = newContent
          .split('\n')
          .where((p) => p.trim().isNotEmpty)
          .toList();

      if (newContentList.isEmpty) {
        print('HttpReadAloudService._loadNextChapter - 新章节段落列表为空');
        await stop();
        return;
      }

      // 更新内容列表和索引
      _contentList = newContentList;
      _currentIndex = 0;
      _paragraphStartPos = 0;

      print(
        'HttpReadAloudService._loadNextChapter - 成功加载下一章，共 ${newContentList.length} 段',
      );

      // 重新开始播放
      await play(contentList: _contentList, startIndex: 0, startPos: 0);
    } catch (e) {
      print('HttpReadAloudService._loadNextChapter - 加载下一章失败: $e');
      _status = ReadAloudStatus.error;
    }
  }

  // ==================== 文件管理 ====================

  /// 生成 MD5 文件名
  ///
  /// [content] 文本内容
  /// [chapterTitle] 章节标题（可选）
  String _md5SpeakFileName(String content, [String? chapterTitle]) {
    final titleMd5 = MD5Utils.md5Encode16(chapterTitle ?? '');
    final contentMd5 = MD5Utils.md5Encode16(
      '${_httpTts?.url}-|-${_config!.speechRate}-|-$content',
    );
    return '${titleMd5}_$contentMd5.mp3';
  }

  /// 获取音频文件路径
  Future<File> _getSpeakFile(String fileName) async {
    if (_cacheDir == null) {
      throw Exception('缓存目录未初始化');
    }
    return File(path.join(_cacheDir!, fileName));
  }

  /// 检查音频文件是否存在
  Future<bool> _hasSpeakFile(String fileName) async {
    final file = await _getSpeakFile(fileName);
    return await file.exists();
  }

  /// 清理缓存文件
  ///
  /// [chapterTitle] 当前章节标题（保留该章节的音频）
  Future<void> cleanCache([String? chapterTitle]) async {
    if (_cacheDir == null) return;

    final cacheDir = Directory(_cacheDir!);
    if (!await cacheDir.exists()) return;

    final titleMd5 = chapterTitle != null
        ? MD5Utils.md5Encode16(chapterTitle)
        : '';

    final now = DateTime.now().millisecondsSinceEpoch;

    await for (final entity in cacheDir.list()) {
      if (entity is File) {
        final fileName = path.basename(entity.path);
        final lastModified = await entity.lastModified();
        final age = now - lastModified.millisecondsSinceEpoch;

        // 删除条件：
        // 1. 不是当前章节的音频且超过10分钟
        // 2. 是静音音频文件
        final isCurrentChapter =
            titleMd5.isNotEmpty && fileName.startsWith(titleMd5);
        final isOld = age > 600000; // 10分钟
        final isSilent = await entity.length() == 2160; // 静音文件大小

        if ((!isCurrentChapter && isOld) || isSilent) {
          await entity.delete();
          // ignore: avoid_print
          print('删除缓存文件: $fileName');
        }
      }
    }
  }

  // ==================== 资源释放 ====================

  /// 释放资源
  Future<void> dispose() async {
    await stop();
    await _audioPlayer?.dispose();
    _audioPlayer = null;
    _config = null;
    _httpTts = null;
    _contentList.clear();
    _downloadLocks.clear();
    // 取消进度更新任务
    _progressUpdateTimer?.cancel();
    // 关闭事件控制器
    await _progressController.close();
  }
}

/// 全局 HTTP 朗读服务实例
final httpReadAloudService = HttpReadAloudService();
