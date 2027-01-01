/// 视频播放页 - 对应原项目 ui/video/VideoPlayerActivity.kt
///
/// 已对齐的能力：
/// - 播放配置（[VideoPlayConfig]，对应 model/VideoPlay.kt）：
///   `autoPlay` / `startFull` / `fullBottomProgressBar` / `longPressSpeed`
/// - 分卷 · 选集（[VideoEpisodes]，对应 `volumes` / `episodes` /
///   `durVolumeIndex` / `chapterInVolumeIndex`）
/// - 上/下一集、播完自动连播（跨卷按 toc 顺序推进）
/// - 弹幕（`chapter.variableMap['danmaku']`，B 站 XML / JSON，
///   对应 help/gsyVideo/BiliDanmukuParser.kt）
/// - 手势：右侧上下滑=音量（播放器音量），左右滑=快进/快退预览
/// - 退出保存 `durChapterPos` + 再次进入续播
///
/// 未实现（需要原生能力，见 README/提交说明）：
/// - 悬浮窗播放（`defaultFloatWindow`）：上游是 Android Service + 悬浮窗权限，
///   Flutter 需写原生插件，且 iOS 无等价能力
/// - 亮度手势（系统亮度需要平台通道）、锁屏、竖屏视频识别
library;

import 'package:legava/helpers/ui/system_ui_mode.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:android_intent_plus/android_intent.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:screen_brightness/screen_brightness.dart';
import 'package:video_player/video_player.dart';

import '../../data/app_database.dart';
import '../../data/entities/book.dart';
import '../../data/entities/book_chapter.dart';
import '../../constants/book_type.dart';
import '../../constants/app_log.dart';
import '../../helpers/audio/other_audio_guard.dart';
import '../../helpers/config/app_config.dart';
import '../../helpers/config/video_play_config.dart';
import '../../helpers/source/source_call_back.dart';
import '../../ui/about/app_log_dialog.dart';
import '../../ui/book/source/edit/book_source_edit_activity.dart';
import '../login/source_login_activity.dart';
import '../../helpers/videoplayer/video_pip.dart';
import '../../helpers/videoplayer/video_player_helper.dart';
import '../../helpers/videoplayer/video_cache_manager.dart';
import '../../helpers/videoplayer/local_proxy/http_cache_proxy.dart';
import '../../helpers/videoplayer/mpd_temp_file.dart';
import '../../receivers/media_button_receiver.dart';
import '../../services/audio_service_handler.dart';
import '../../helpers/media_help.dart';

import 'package:audio_session/audio_session.dart';

import '../../data/entities/book_source.dart';
import '../../data/entities/rss_star.dart';
import '../../models/video/danmaku.dart';
import '../../utils/app_i18n.dart';
import '../../utils/network_utils.dart';
import '../../view_models/video/video_episodes.dart';
import '../../view_models/web_book.dart';
import 'video_interaction.dart';
import 'video_mini_window.dart';
import 'video_settings_dialog.dart';
import 'video_speed_menu.dart';

import 'package:legava/ui/widget/mouse_drag_scroll.dart';
import 'package:legava/utils/app_toast.dart';

/// 视频播放页（对应上游 VideoPlayerActivity）
class VideoPlayerActivity extends StatefulWidget {
  const VideoPlayerActivity({
    super.key,
    required this.bookUrl,
    this.inBookshelf = true,
    // RSS 视频模式（对应上游 VideoPlay.initSource 的 sourceType=rss）
    this.origin,
    this.record,
    this.directUrl,
    this.videoTitle,
  });

  final String bookUrl;

  /// 是否在书架中打开（对应上游 VideoPlay.inBookshelf）
  final bool inBookshelf;

  /// RSS 源 URL（sourceType=rss 时的 sourceKey）
  final String? origin;

  /// RSS 记录 link（对应上游 record extra）
  final String? record;

  /// RSS 文章里解析出的视频直链（阶段1：已解析好直接播）
  final String? directUrl;

  /// RSS 视频标题
  final String? videoTitle;

  @override
  State<VideoPlayerActivity> createState() => _VideoPlayerActivityState();
}

class _VideoPlayerActivityState extends State<VideoPlayerActivity> {
  final VideoPlayConfig _config = VideoPlayConfig.instance;

  VideoPlayerController? _controller;
  Book? _book;
  BookChapter? _chapter;

  /// 章节正文解析后的真实播放地址（对应上游 VideoPlay.videoUrl）
  /// 外开/复制/播放器都用它，不能用未解析的章节 URL。
  String? _resolvedPlayUrl;

  /// 当前已注册到 HLS 代理的原始 URL（切集/退出时注销）
  String? _proxyRegisteredUrl;

  /// 音频焦点中断订阅（来电/其它 App 抢占时暂停）
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  bool _wasPlayingBeforeInterruption = false;

  /// RSS 视频模式（直链 + 源 URL 齐全）
  bool get _isRssMode => widget.directUrl != null && widget.origin != null;

  /// HLS 分段流：需走本地代理边播边缓存（progressive 走整文件缓存）
  static bool _isHlsUrl(String url) {
    final path = url.split('?').first.toLowerCase();
    return path.endsWith('.m3u8') || path.endsWith('.m3u');
  }

  List<BookChapter> _toc = const [];
  List<BookChapter> _volumes = const [];
  List<BookChapter> _episodes = const [];
  int _volumeIndex = 0;
  int _episodeIndex = 0;

  List<DanmakuItem> _danmakus = const [];
  bool _danmakuShow = true;

  bool _loading = true;
  bool _loadingEpisode = false;
  String? _error;

  /// 退出动作防重入：失败态返回键、页面按钮、通知栏停止可能同时触发
  bool _exiting = false;

  bool _showControls = true;
  bool _isFullscreen = false;

  /// 是否小窗播放（对应 defaultFloatWindow，跨平台页内小窗）
  bool _miniMode = false;
  Offset? _miniOffset;

  /// 系统是否支持画中画（Android 8.0+ 且设备声明了该特性）
  bool _pipSupported = false;

  /// 当前是否处于画中画
  bool _inPip = false;
  StreamSubscription<bool>? _pipSub;

  bool _dragging = false;
  Duration _dragPosition = Duration.zero;

  double _speedBeforeLongPress = 1.0;

  /// 手势提示（音量 / 快进）
  String? _gestureHint;

  double _volume = 1.0;

  /// 应用内亮度（0~1，左半屏上下滑调整）
  double _brightness = 1.0;

  /// 本次纵向手势是否在左半屏（true=亮度，false=音量）
  bool _verticalIsBrightness = false;

  /// 桌面端不支持亮度调节
  bool get _brightnessSupported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// 锁屏（对应上游 VideoPlay.lockCurScreen）：锁住后所有手势失效，
  /// 避免躺着看视频时误触
  bool _locked = false;

  // 竖屏视频判定见 VideoDisplay.isPortrait（全屏方向由
  // VideoDisplay.fullscreenOrientations 决定，对应上游 isPortraitVideo）

  Timer? _hideControlsTimer;

  @override
  void initState() {
    super.initState();
    _registerMediaButtons();
    unawaited(_subscribeAudioInterruptions());
    unawaited(_initPip());
    unawaited(_loadBrightness());
    unawaited(_init());
  }

  /// 订阅音频焦点中断（来电/其它 App 播放 → 暂停；结束 → 恢复）
  Future<void> _subscribeAudioInterruptions() async {
    try {
      final stream = await MediaHelp().interruptionEvents();
      _interruptionSub = stream.listen((event) {
        if (!mounted) return;
        final controller = _controller;
        if (controller == null) return;
        if (event.begin) {
          // 仅 pause/unknown 类型暂停；duck 类型（短暂压低音量）继续播放
          if (event.type == AudioInterruptionType.duck) return;
          _wasPlayingBeforeInterruption = controller.value.isPlaying;
          if (_wasPlayingBeforeInterruption) unawaited(controller.pause());
        } else if (_wasPlayingBeforeInterruption) {
          _wasPlayingBeforeInterruption = false;
          unawaited(controller.play());
        }
      });
    } catch (e) {
      AppLog().put('订阅音频焦点中断失败', error: e);
    }
  }

  /// 注册视频媒体按钮（通知栏/耳机按键，对应上游 VideoPlayService MediaSession）
  void _registerMediaButtons() {
    MediaButtonReceiver.isVideoPlaying = () => mounted && _controller != null;
    MediaButtonReceiver.onVideoPlayPause = () async {
      final c = _controller;
      if (c == null) return;
      if (c.value.isPlaying) {
        await c.pause();
      } else {
        await c.play();
      }
      if (mounted) setState(() {});
    };
    MediaButtonReceiver.onVideoPrevious = () async {
      final prev = _prevChapter();
      if (prev != null) await _playChapter(prev);
    };
    MediaButtonReceiver.onVideoNext = () async {
      final next = _nextChapter();
      if (next != null) await _playChapter(next);
    };
    MediaButtonReceiver.onVideoStop = _requestExit;
  }

  void _unregisterMediaButtons() {
    MediaButtonReceiver.isVideoPlaying = null;
    MediaButtonReceiver.onVideoPlayPause = null;
    MediaButtonReceiver.onVideoPrevious = null;
    MediaButtonReceiver.onVideoNext = null;
    MediaButtonReceiver.onVideoStop = null;
  }

  /// 更新通知栏播放状态
  void _updateVideoNotification() {
    final handler = LegavaAudioHandler.instance;
    final controller = _controller;
    if (handler == null || controller == null) return;
    handler.updateVideoNotification(
      title: _chapter?.title ?? widget.videoTitle ?? AppI18n.t('video_play'),
      artist: _book?.name ?? widget.videoTitle,
      isPlaying: controller.value.isPlaying,
      position: controller.value.position,
      duration: controller.value.duration,
    );
  }

  /// 初始化系统级浮窗（画中画）能力检测与状态流
  Future<void> _initPip() async {
    final supported = await VideoPip.isSupported();
    if (!mounted) return;
    setState(() => _pipSupported = supported);
    if (!supported) return;
    _pipSub = VideoPip.stateStream.listen((inPip) {
      if (!mounted) return;
      setState(() {
        _inPip = inPip;
        if (inPip) _showControls = false;
      });
    });
  }

  @override
  void dispose() {
    _hideControlsTimer?.cancel();
    unawaited(_pipSub?.cancel());
    _unregisterMediaButtons();
    unawaited(_interruptionSub?.cancel());
    // 放弃音频焦点
    MediaHelp().abandonAudioFocus();
    // 清理 MPD 临时清单（对应上游 needClearTemp）
    unawaited(MpdTempFile.clearAll());
    // 注销 HLS 代理注册（不关闭服务，其它页可能仍在使用）
    if (_proxyRegisteredUrl != null) {
      HttpCacheProxy.instance.unregister(_proxyRegisteredUrl!);
      _proxyRegisteredUrl = null;
    }
    unawaited(_saveProgress());
    final controller = _controller;
    if (controller != null) {
      controller.removeListener(_onControllerChanged);
      unawaited(controller.dispose());
    }
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(SystemChrome.setPreferredOrientations(DeviceOrientation.values));
    // 退出页面恢复系统亮度（对应上游离开视频页时还原屏幕亮度）
    unawaited(_resetBrightness());
    super.dispose();
  }

  // ==================== 初始化 ====================

  /// 读取 RSS 视频起始进度：优先收藏(star)，其次阅读记录(record)
  /// （对应上游 VideoPlay.initSource 的 durPos 读取顺序）
  Future<int> _loadRssStartPosition() async {
    final origin = widget.origin;
    final record = widget.record;
    if (origin == null || record == null) return 0;
    try {
      final star = await appDb.rssStarDao.get(origin, record);
      if (star != null && star.durPos > 0) return star.durPos;
      final rec = await appDb.rssReadRecordDao.getRecord(record, origin);
      if (rec != null && rec.durPos > 0) return rec.durPos;
    } catch (_) {}
    return 0;
  }

  Future<void> _init() async {
    try {
      // RSS 视频：直链播放，不读 Book/章节/选集（对应上游 sourceType=rss）
      if (_isRssMode) {
        final pos = await _loadRssStartPosition();
        if (!mounted) return;
        setState(() => _loading = false);
        await _playChapter(
          BookChapter(
            index: 0,
            title: widget.videoTitle ?? '视频',
            url: widget.directUrl!,
          ),
          startPosition: pos,
        );
        return;
      }

      final book = await appDb.bookDao.getBook(widget.bookUrl);
      if (book == null) {
        _fail(AppI18n.t('book_not_found'));
        return;
      }
      final toc = await appDb.bookChapterDao.getChapterList(book.bookUrl);
      final volumes = VideoEpisodes.buildVolumes(toc);
      final chapter = await appDb.bookChapterDao.getChapterByIndex(
        book.bookUrl,
        book.durChapterIndex,
      );
      final located = VideoEpisodes.locate(
        toc,
        volumes,
        chapterUrl: chapter?.url,
        chapterIndex: book.durChapterIndex,
      );
      if (!mounted) return;
      _book = book;
      _toc = toc;
      _volumes = volumes;
      _volumeIndex = located.volumeIndex;
      _episodeIndex = located.episodeIndex;
      _episodes = VideoEpisodes.episodesOf(toc, volumes, _volumeIndex);

      final target = chapter ?? _episodes.firstOrNull;
      if (target == null) {
        _fail(AppI18n.t('video_url_empty'));
        return;
      }
      // 开始观影（对应上游 VideoPlay.kt:434 START_READ，只在初始化时触发一次）
      unawaited(_notifyVideoEvent(SourceCallBack.startRead));
      await _playChapter(target, startPosition: book.durChapterPos);
    } catch (e) {
      _fail(e.toString());
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadingEpisode = false;
      _error = message;
    });
  }

  /// 切换到某一集（对应上游 startPlay）
  Future<void> _playChapter(
    BookChapter chapter, {
    int startPosition = 0,
  }) async {
    setState(() {
      _loadingEpisode = true;
      _error = null;
    });
    try {
      // 切集前先保存上一集进度（对应上游 upDurIndex 先 saveRead(0)），
      // 否则看到一半点下一集会永久丢失当前集位置。
      if (_chapter != null && _chapter!.index != chapter.index) {
        await _saveProgress();
      }

      final info = await _resolvePlayInfo(chapter);
      if (info == null || info.url.isEmpty) {
        _fail(AppI18n.t('video_url_empty'));
        return;
      }
      // progressive 命中本地缓存 → file:// 快路径；
      // HLS(.m3u8) 无法整文件缓存 → 走本地代理边播边缓存分片。
      final cached = await VideoCacheManager.getCachedFile(info.url);
      String playUrl;
      Map<String, String> playHeaders;
      if (cached != null) {
        playUrl = 'file://${cached.path}';
        playHeaders = const {};
      } else if (_isHlsUrl(info.url)) {
        // 注销上一集注册，避免代理表无界增长
        if (_proxyRegisteredUrl != null) {
          HttpCacheProxy.instance.unregister(_proxyRegisteredUrl!);
        }
        // source 用于回源 header；RSS 模式无 BookSource，代理用 null 源
        final source = _book != null
            ? await appDb.bookSourceDao.getBookSource(_book!.origin)
            : null;
        playUrl = await HttpCacheProxy.instance.register(info.url, source);
        _proxyRegisteredUrl = info.url;
        // header 由代理回源时注入，播放器请求本地地址无需鉴权头
        playHeaders = const {};
      } else {
        playUrl = info.url;
        playHeaders = info.headers;
      }
      _resolvedPlayUrl = info.url; // 外开/复制仍给真实网络地址

      final old = _controller;
      if (old != null) {
        old.removeListener(_onControllerChanged);
        unawaited(old.dispose());
        _controller = null;
      }

      final controller = await VideoPlayerHelper.createController(
        playUrl,
        headers: playHeaders,
      );
      controller.addListener(_onControllerChanged);
      // 申请音频焦点（来电/其它 App 播放时让出，对齐上游 AudioFocus）
      unawaited(MediaHelp().requestAudioFocus());
      await controller.setVolume(_volume);
      if (startPosition > 0) {
        await controller.seekTo(Duration(seconds: startPosition));
      }

      if (!mounted) {
        unawaited(controller.dispose());
        return;
      }

      // 弹幕：书源副文写入 chapter.variableMap['danmaku']
      final danmakuText = chapter.getVariable('danmaku');
      setState(() {
        _controller = controller;
        _chapter = chapter;
        _danmakus = DanmakuParser.parse(danmakuText);
        _loading = false;
        _loadingEpisode = false;
        _showControls = true;
      });

      if (_config.autoPlay) {
        unawaited(controller.play());
        // 直接全屏播放（对应上游 ctStartFull）：必须先开 autoPlay，
        // 且不能与「默认小窗」同时生效——全屏优先，避免启动即被 PiP 接管。
        if (_config.startFull &&
            !_config.defaultFloatWindow &&
            !_isFullscreen) {
          unawaited(_toggleFullscreen());
        }
      }
      // 默认小窗播放（对应上游 defaultFloatWindow）
      if (_config.defaultFloatWindow) {
        unawaited(_enterPipOrMini());
      }
      _syncEpisodeIndex(chapter);
      _scheduleHideControls();
    } catch (e) {
      _fail(e.toString());
    }
  }

  /// 同步「第几卷 / 卷内第几集」（切集、跨卷后都要重算）
  void _syncEpisodeIndex(BookChapter chapter) {
    final located = VideoEpisodes.locate(
      _toc,
      _volumes,
      chapterUrl: chapter.url,
      chapterIndex: chapter.index,
    );
    setState(() {
      _volumeIndex = located.volumeIndex;
      _episodeIndex = located.episodeIndex;
      _episodes = VideoEpisodes.episodesOf(_toc, _volumes, _volumeIndex);
    });
  }

  /// 解析章节正文得到真实播放地址与请求头（对应上游 VideoPlay.videoUrl + headerMap）
  Future<_PlayInfo?> _resolvePlayInfo(BookChapter chapter) async {
    // RSS 模式：直接用已解析的直链，不再走书源正文解析
    if (_isRssMode) {
      final source = widget.origin == null
          ? null
          : await appDb.rssSourceDao.getByKey(widget.origin!);
      return _PlayInfo(
        url: widget.directUrl!,
        headers: source?.getHeaderMap(hasLoginHeader: true) ?? const {},
      );
    }
    final book = _book;
    if (book == null) return null;
    if (book.isLocal) {
      return _PlayInfo(url: chapter.url, headers: const {});
    }
    final source = await appDb.bookSourceDao.getBookSource(book.origin);
    if (source == null) return null;
    var url = (await WebBook.getContentAwait(source, book, chapter)).trim();
    // 上游 VideoPlay.kt：正文以 `<` 开头视为 MPD 文本，落盘为临时 .mpd
    // 再以 file:// 播放（不走网络/代理重写）。
    if (MpdTempFile.isMpdText(url)) {
      return _PlayInfo(url: await MpdTempFile.write(url), headers: const {});
    }
    // 上游 VideoPlay：相对地址按书源 baseUrl 补全（DASH/相对 m3u8 必需）
    if (url.isNotEmpty && !url.contains('://')) {
      url = NetworkUtils.getAbsoluteURL(source.bookSourceUrl, url);
    }
    return _PlayInfo(
      url: url,
      headers: source.getHeaderMap(hasLoginHeader: true),
    );
  }

  /// 下一集（跨卷按 toc 顺序推进，对应上游 moveToNextChapter）
  BookChapter? _nextChapter() {
    final current = _chapter;
    if (current == null) return null;
    final index = _toc.indexWhere((c) => c.url == current.url);
    for (var i = index + 1; i < _toc.length; i++) {
      if (!_toc[i].isVolume) return _toc[i];
    }
    return null;
  }

  /// 上一集
  BookChapter? _prevChapter() {
    final current = _chapter;
    if (current == null) return null;
    final index = _toc.indexWhere((c) => c.url == current.url);
    for (var i = index - 1; i >= 0; i--) {
      if (!_toc[i].isVolume) return _toc[i];
    }
    return null;
  }

  void _playNext() {
    final next = _nextChapter();
    if (next == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.t('no_more_chapter')),
            duration: const Duration(seconds: 1),
          ),
        );
      }
      return;
    }
    unawaited(_playChapter(next));
  }

  void _playPrev() {
    final prev = _prevChapter();
    if (prev == null) return;
    unawaited(_playChapter(prev));
  }

  // ==================== 状态 ====================

  void _onControllerChanged() {
    if (!mounted) return;
    final controller = _controller;
    if (controller == null) return;

    // 播放结束 → 自动连播下一集（对应上游 autoPlay 的连播行为）
    if (controller.value.isCompleted && !_loadingEpisode) {
      final next = _nextChapter();
      if (next != null) {
        unawaited(_playChapter(next));
        return;
      }
    }
    _updateVideoNotification();
    setState(() {});
  }

  Future<void> _saveProgress() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final position = controller.value.position.inSeconds;

    // RSS 视频：进度写 rssReadRecord/rssStar，不碰 Book
    if (_isRssMode) {
      final origin = widget.origin;
      final record = widget.record;
      if (origin == null || record == null) return;
      try {
        await appDb.rssReadRecordDao.updateRecordDurPos(
          record: record,
          origin: origin,
          durPos: position,
        );
      } catch (_) {}
      return;
    }

    final book = _book;
    final chapter = _chapter;
    if (book == null || chapter == null) return;
    if (!controller.value.isInitialized) return;
    try {
      book
        ..durChapterIndex = chapter.index
        ..durChapterTitle = chapter.title
        ..durChapterPos = controller.value.position.inSeconds
        // 上游 VideoPlay.kt:513 同步写入，否则书架「最近阅读」排序不刷新
        ..durChapterTime = DateTime.now().millisecondsSinceEpoch;
      await appDb.bookDao.updateBook(book: book);
      // 保存观影进度（对应上游 VideoPlay.kt:523 SAVE_READ）
      unawaited(
        _notifyVideoEvent(
          SourceCallBack.saveRead,
          result: controller.value.position.inSeconds.toString(),
        ),
      );
    } catch (_) {
      // 保存失败不影响使用
    }
  }

  /// 按 book.origin 取书源后通知事件（对应上游 callBackBook）
  Future<void> _notifyVideoEvent(String event, {String? result}) async {
    final book = _book;
    if (book == null) return;
    try {
      final source = await appDb.bookSourceDao.getBookSource(book.origin);
      if (!SourceCallBack.isEnabled(source)) return;
      SourceCallBack.callBackBook(
        event: event,
        source: source,
        book: book,
        chapter: _chapter,
        result: result,
      );
    } catch (_) {
      // 事件通知失败不影响播放
    }
  }

  // ==================== 交互 ====================

  /// 读取应用当前亮度（桌面端不支持，保持默认 1.0）
  Future<void> _loadBrightness() async {
    if (!_brightnessSupported) return;
    try {
      final value = await ScreenBrightness().application;
      if (!mounted) return;
      setState(() => _brightness = value);
    } catch (_) {
      // 读取失败就用默认值，不阻塞播放
    }
  }

  /// 设置应用亮度（只影响本 App，不改系统亮度）
  Future<void> _setBrightness(double value) async {
    _brightness = value.clamp(0.0, 1.0);
    if (!_brightnessSupported) return;
    try {
      await ScreenBrightness().setApplicationScreenBrightness(_brightness);
    } catch (_) {
      // 桌面/权限受限时忽略
    }
  }

  /// 恢复系统亮度
  Future<void> _resetBrightness() async {
    if (!_brightnessSupported) return;
    try {
      await ScreenBrightness().resetApplicationScreenBrightness();
    } catch (_) {
      // 忽略
    }
  }

  /// 纵向手势起点：决定调亮度（左半屏）还是音量（右半屏）
  void _onVerticalDragStart(DragStartDetails details) {
    if (_locked || !_config.gesturesEnabled) return;
    _verticalIsBrightness =
        details.localPosition.dx < MediaQuery.sizeOf(context).width / 2;
  }

  /// 纵向拖动：左半屏调亮度、右半屏调音量（对应上游左右分区手势）
  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (_locked || !_config.gesturesEnabled) return;
    if (_verticalIsBrightness) {
      final next = VideoGestureMath.adjust(_brightness, details.delta.dy);
      unawaited(_setBrightness(next));
      setState(() {
        _gestureHint = '亮度 ${VideoGestureMath.percent(_brightness)}%';
      });
      return;
    }
    _onVolumeDrag(details);
  }

  /// 锁屏 / 解锁（对应上游 lockCurScreen）
  ///
  /// 锁住后点击、双击、长按、滑动全部失效，只留右上角一个解锁按钮，
  /// 避免躺着看视频时误触进度条。
  /// 选择播放倍速（对应上游 VideoPlayer.kt 速度抽屉）
  ///
  /// 选完弹一条 2 秒提示，复用长按倍速已有的 [_gestureHint] 通道，
  /// 不额外引入 Toast/SnackBar。
  Future<void> _pickSpeed(VideoPlayerController controller) async {
    final speed = await showVideoSpeedMenu(
      context,
      current: controller.value.playbackSpeed,
    );
    if (speed == null || !mounted) return;
    await controller.setPlaybackSpeed(speed);
    if (!mounted) return;
    setState(() => _gestureHint = '${videoSpeedLabel(speed)}倍播放中');
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _gestureHint = null);
    });
  }

  /// 失败页重试：清掉错误态后重新走完整初始化/解析链路。
  Future<void> _retryAfterError() async {
    if (!mounted) return;
    setState(() {
      _error = null;
      _loading = true;
    });
    await _init();
  }

  /// 统一退出入口：失败态、返回键、通知栏停止都走这里。
  Future<void> _requestExit() async {
    if (_exiting) return;
    _exiting = true;
    try {
      await _handleExit();
    } finally {
      if (mounted) setState(() => _exiting = false);
    }
  }

  /// 真正退出视频页（对应上游 VideoPlayerActivity.finish 的加书架流程）
  ///
  /// 上游：inBookshelf 直接退出；否则按 showAddToShelfAlert 决定静默移除
  /// 还是弹确认框，取消则移除。本端与 audio 页保持一致。
  Future<void> _handleExit() async {
    final book = _book;
    final navigator = Navigator.of(context);
    if (book == null || widget.inBookshelf) {
      // 上游 VideoPlayerActivity:756-760：已在书架也必须先回调 END_READ
      // 再退出；此前这条主流路径反而漏发，书源脚本收不到结束事件。
      if (book != null) {
        unawaited(_notifyVideoEvent(SourceCallBack.endRead));
      }
      navigator.maybePop();
      return;
    }
    if (!AppConfig.instance.showAddToShelfAlert) {
      unawaited(_notifyVideoEvent(SourceCallBack.endRead));
      await appDb.bookDao.deleteBook(book: book);
      if (mounted) navigator.maybePop();
      return;
    }
    if (!mounted) return;
    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(AppI18n.t('add_to_bookshelf')),
        content: Text(I18nFmt.checkAddBookshelf(book.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppI18n.t('not_add')),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(AppI18n.t('add')),
          ),
        ],
      ),
    );
    if (added == true) {
      final toSave = book.copyWith(origin: book.origin);
      toSave.removeType([BookType.notShelf]);
      await appDb.bookDao.updateBook(book: toSave);
      _book = toSave;
      if (mounted) setState(() {});
      navigator.maybePop();
      return;
    }
    unawaited(_notifyVideoEvent(SourceCallBack.endRead));
    await appDb.bookDao.deleteBook(book: book);
    if (mounted) navigator.maybePop();
  }

  /// 用其它播放器打开当前视频（对应上游 menu_open_other_video_player）
  ///
  /// 上游是 Android `ACTION_VIEW + setDataAndType(url, "video/*")`；iOS 没有
  /// ACTION_VIEW，改用系统分享面板（UIActivityViewController）——它会列出
  /// 能处理该 URL 的第三方播放器（VLC / Infuse 等），是 iOS 上等价的
  /// 「选择其它应用打开」。桌面端交给系统默认应用。
  Future<void> _openWithOtherPlayer() async {
    // 必须用解析后的真实播放地址（上游 VideoPlay.videoUrl），
    // 章节原始 URL 常是网页/m3u8 文本，第三方播放器打不开。
    final url = _resolvedPlayUrl ?? _chapter?.url;
    if (url == null || url.isEmpty) {
      if (mounted) {
        AppToast.showMessage(AppI18n.t('no_play_url'));
      }
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    try {
      if (Platform.isAndroid) {
        await AndroidIntent(
          action: 'android.intent.action.VIEW',
          data: url,
          type: 'video/*',
        ).launch();
      } else if (Platform.isIOS) {
        await SharePlus.instance.share(ShareParams(uri: uri));
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      AppLog().put('用其它播放器打开失败：$e', error: e);
      if (mounted) {
        AppToast.showMessage(I18nFmt.webdavBackupFailedArg(e));
      }
    }
  }

  /// 更多菜单（对应上游 video_play.xml 的书源相关入口）
  ///
  /// 只纳入 Flutter 端已有等价实现、且不影响播放状态的 4 项；
  /// 「其它播放器打开」依赖 Android ACTION_VIEW，跨端无法等价，暂不提供。
  /// 切换 RSS 收藏（对应上游 VideoPlayerActivity menu_rss_star）
  Future<void> _handleToggleRssStar() async {
    final origin = widget.origin;
    final record = widget.record;
    if (origin == null || record == null) return;
    try {
      final existing = await appDb.rssStarDao.get(origin, record);
      if (existing != null) {
        await appDb.rssStarDao.deleteRssStar(origin: origin, link: record);
      } else {
        final rec = await appDb.rssReadRecordDao.getRecord(record, origin);
        final star =
            rec?.toStar() ??
            RssStar(
              origin: origin,
              link: record,
              title: widget.videoTitle ?? '',
              type: 2,
              durPos: _controller?.value.position.inSeconds ?? 0,
            );
        await appDb.rssStarDao.insertRssStar(star: star);
      }
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppI18n.t('favorite')),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  /// 缓存当前视频到磁盘（progressive 文件，HLS/DASH 不支持）
  Future<void> _handleCacheVideo() async {
    final url = _resolvedPlayUrl;
    if (url == null || url.isEmpty) return;
    BookSource? source;
    if (_isRssMode) {
      if (widget.origin != null) {
        final rssSource = await appDb.rssSourceDao.getByKey(widget.origin!);
        if (rssSource != null) {
          // RSS 源与书源共享 getHeaderMap，缓存下载复用 AnalyzeUrl；
          // 用最小适配：把 rssSource 的 header 交给临时 BookSource
          source = BookSource(
            bookSourceUrl: rssSource.sourceUrl,
            header: rssSource.header,
            enabledCookieJar: rssSource.enabledCookieJar,
          );
        }
      }
    } else {
      source = await appDb.bookSourceDao.getBookSource(_book?.origin ?? '');
    }
    if (source == null) {
      if (mounted) {
        AppToast.showMessage(AppI18n.t('video_url_empty'));
      }
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppI18n.t('download')),
        duration: const Duration(seconds: 1),
      ),
    );
    try {
      await VideoCacheManager.cacheVideo(url: url, source: source);
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage('$e');
    }
  }

  /// 清除当前视频缓存
  Future<void> _handleClearVideoCache() async {
    final url = _resolvedPlayUrl;
    if (url == null) return;
    final removed = await VideoCacheManager.remove(url);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppI18n.t(removed ? 'video_cache_cleared' : 'video_cache_not_found'),
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  Future<void> _openMoreMenu() async {
    final book = _book;
    if (book == null) return;
    // 先取好 BuildContext 派生数据，避免跨 await 使用 context
    final menuContext = context;
    final menuPosition = RelativeRect.fromLTRB(
      MediaQuery.sizeOf(menuContext).width - 12,
      kToolbarHeight + 8,
      12,
      0,
    );
    // 上游 menu_custom_btn/menu_login：都按书源能力决定可见性
    final menuBook = _book;
    final menuSource = menuBook == null
        ? null
        : await appDb.bookSourceDao.getBookSource(menuBook.origin);
    final showCustomButton = menuSource?.customButton ?? false;
    if (!mounted) return;
    final value = await showMenu<String>(
      context: context,
      position: menuPosition,
      items: [
        if (showCustomButton)
          PopupMenuItem(
            value: 'custom_button',
            child: Text(AppI18n.t('custom_button')),
          ),
        // 上游 video_play.xml：仅书源有登录配置时才显示登录入口
        if (menuSource?.hasLogin() == true)
          PopupMenuItem(value: 'login', child: Text(AppI18n.t('login'))),
        // RSS 模式：收藏/取消收藏（对应上游 menu_rss_star）
        if (_isRssMode)
          PopupMenuItem(
            value: 'toggle_rss_star',
            child: Text(AppI18n.t('favorite')),
          ),
        PopupMenuItem(
          value: 'cache_video',
          child: Text(AppI18n.t('video_cache_current')),
        ),
        PopupMenuItem(
          value: 'clear_video_cache',
          child: Text(AppI18n.t('clear_cache')),
        ),
        PopupMenuItem(
          value: 'copy_url',
          child: Text(AppI18n.t('copy_play_url')),
        ),
        PopupMenuItem(
          value: 'edit_source',
          child: Text(AppI18n.t('edit_source')),
        ),
        PopupMenuItem(value: 'log', child: Text(AppI18n.t('app_log'))),
        PopupMenuItem(
          value: 'open_other',
          child: Text(AppI18n.t('open_other_player')),
        ),
      ],
    );
    if (value == null || !mounted) return;
    final source = await appDb.bookSourceDao.getBookSource(book.origin);
    if (!mounted) return;
    switch (value) {
      case 'toggle_rss_star':
        unawaited(_handleToggleRssStar());
        break;
      case 'cache_video':
        unawaited(_handleCacheVideo());
        break;
      case 'clear_video_cache':
        unawaited(_handleClearVideoCache());
        break;
      case 'custom_button':
        // 对应上游 VideoPlayerActivity menu_custom_btn → callBackBtn
        unawaited(
          SourceCallBack.callBackBtn(
            event: SourceCallBack.clickCustomButton,
            source: source,
            book: book,
            chapter: _chapter,
            bookType: BookType.video,
          ),
        );
      case 'login':
        if (source != null) {
          // 统一走 SourceLoginActivity 分派 v1/v2/WebView，
          // 直接弹 V2Dialog 会让 v1 源和纯 WebView 源的入口失效。
          unawaited(
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => SourceLoginActivity(
                  sourceKey: source.bookSourceUrl,
                  sourceType: 'bookSource',
                ),
              ),
            ),
          );
        }
      case 'copy_url':
        final controller = _controller;
        final url = controller != null && controller.value.isInitialized
            ? _resolvedPlayUrl ?? _chapter?.url ?? ''
            : '';
        if (url.isNotEmpty) {
          unawaited(Clipboard.setData(ClipboardData(text: url)));
          if (mounted) {
            AppToast.showMessage(AppI18n.t('copied_play_url'));
          }
        }
      case 'edit_source':
        if (source != null) {
          unawaited(
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    BookSourceEditActivity(bookSourceUrl: source.bookSourceUrl),
              ),
            ),
          );
        }
      case 'log':
        unawaited(
          showDialog(
            context: context,
            builder: (context) => const AppLogDialog(),
          ),
        );
      case 'open_other':
        await _openWithOtherPlayer();
    }
  }

  void _toggleLock() {
    setState(() {
      _locked = !_locked;
      if (_locked) {
        _showControls = false;
        _gestureHint = null;
        _hideControlsTimer?.cancel();
      }
    });
  }

  void _toggleControls() {
    if (_locked || !_config.gesturesEnabled) return;
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHideControls();
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 4), () {
      if (!mounted) return;
      if (_controller?.value.isPlaying != true) return;
      setState(() => _showControls = false);
    });
  }

  void _togglePlay() {
    final controller = _controller;
    if (controller == null) return;
    if (controller.value.isPlaying) {
      unawaited(controller.pause());
      _hideControlsTimer?.cancel();
    } else {
      unawaited(controller.play());
      _scheduleHideControls();
    }
    setState(() {});
  }

  /// 按设置里的步长快进/快退（本端扩展，让 seekStepMs 不再只存不用）
  void _seekByStep(int direction) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    if (_locked || !_config.gesturesEnabled) return;
    final target = videoSeekByStep(
      controller.value.position,
      controller.value.duration,
      _config.seekStepMs,
      direction,
    );
    unawaited(controller.seekTo(target));
    setState(() {
      _gestureHint =
          '${_formatDuration(target)} / ${_formatDuration(controller.value.duration)}';
    });
  }

  void _onLongPressStart(LongPressStartDetails details) {
    if (_locked || !_config.gesturesEnabled) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    _speedBeforeLongPress = controller.value.playbackSpeed;
    unawaited(controller.setPlaybackSpeed(_config.longPressSpeedValue));
    setState(() {});
  }

  void _onLongPressEnd(LongPressEndDetails details) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    unawaited(controller.setPlaybackSpeed(_speedBeforeLongPress));
    setState(() {});
  }

  /// 右侧上下滑 → 音量（对应上游右侧音量手势）
  void _onVolumeDrag(DragUpdateDetails details) {
    if (_locked || !_config.gesturesEnabled) return;
    if (details.localPosition.dx < MediaQuery.sizeOf(context).width / 2) {
      return;
    }
    _volume = VideoGestureMath.adjust(_volume, details.delta.dy);
    final controller = _controller;
    if (controller != null) {
      unawaited(controller.setVolume(_volume));
    }
    setState(() {
      _gestureHint = '${VideoGestureMath.percent(_volume)}%';
    });
  }

  /// 左右滑 → 快进/快退预览（对应上游横向手势）
  void _onSeekDrag(DragUpdateDetails details) {
    if (_locked || !_config.gesturesEnabled) return;
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    final duration = controller.value.duration;
    final base = _dragging ? _dragPosition : controller.value.position;
    final next =
        base + Duration(milliseconds: (details.delta.dx * 200).round());
    final clamped = Duration(
      milliseconds: next.inMilliseconds.clamp(0, duration.inMilliseconds),
    );
    setState(() {
      _dragging = true;
      _dragPosition = clamped;
      _gestureHint = _formatDuration(clamped);
    });
  }

  void _onSeekDragEnd(DragEndDetails details) {
    final controller = _controller;
    if (_dragging && controller != null) {
      unawaited(controller.seekTo(_dragPosition));
    }
    setState(() {
      _dragging = false;
      _gestureHint = null;
      _scheduleHideControls();
    });
  }

  Future<void> _toggleFullscreen() async {
    final next = !_isFullscreen;
    setState(() => _isFullscreen = next);
    if (next) {
      await setImmersiveSystemUi();
      // 竖屏视频（对应上游 isPortraitVideo）保持竖屏，否则两侧全是黑边
      await SystemChrome.setPreferredOrientations(
        VideoDisplay.fullscreenOrientations(
          _controller?.value.aspectRatio ?? (16 / 9),
        ),
      );
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  // ==================== 选集面板 ====================

  void _openEpisodeSheet() {
    _hideControlsTimer?.cancel();
    // 列表滚到当前集附近（对应上游 ChapterAdapter 高亮当前集）
    final scrollController = ScrollController(
      initialScrollOffset: (_episodeIndex - 2).clamp(0, 1 << 20) * 40.0,
    );
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: const Color(0xFF1E1E1E),
        isScrollControlled: true,
        builder: (sheetContext) {
          return StatefulBuilder(
            builder: (context, setSheetState) => SizedBox(
              height: MediaQuery.sizeOf(sheetContext).height * 0.6,
              child: Column(
                children: [
                  if (_volumes.isNotEmpty)
                    SizedBox(
                      height: 48,
                      child: MouseDragScroll(
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: _volumes.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final selected = index == _volumeIndex;
                            return Center(
                              child: ChoiceChip(
                                label: Text(
                                  _volumes[index].title,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: selected
                                        ? Colors.white
                                        : Colors.white70,
                                  ),
                                ),
                                selected: selected,
                                onSelected: (_) {
                                  setState(() {
                                    _volumeIndex = index;
                                    _episodes = VideoEpisodes.episodesOf(
                                      _toc,
                                      _volumes,
                                      index,
                                    );
                                  });
                                  setSheetState(() {});
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  const Divider(height: 1, color: Colors.white12),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollController,
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewPaddingOf(sheetContext).bottom,
                      ),
                      itemCount: _episodes.length,
                      itemBuilder: (context, index) {
                        final episode = _episodes[index];
                        final selected = episode.url == _chapter?.url;
                        return ListTile(
                          dense: true,
                          title: Text(
                            episode.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: selected
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.white70,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(sheetContext);
                            unawaited(_playChapter(episode));
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ==================== 构建 ====================

  /// 大屏播放区域（含手势 + 弹幕层）
  Widget _buildBigVideo(VideoPlayerController controller) {
    return Center(
      child: AspectRatio(
        aspectRatio: controller.value.aspectRatio,
        child: GestureDetector(
          onTap: _toggleControls,
          // 锁屏时双击也不能播放/暂停（避免误触）
          onDoubleTap: () {
            if (!_locked && _config.gesturesEnabled) _togglePlay();
          },
          onLongPressStart: _onLongPressStart,
          onLongPressEnd: _onLongPressEnd,
          onVerticalDragStart: _onVerticalDragStart,
          onVerticalDragUpdate: _onVerticalDragUpdate,
          onVerticalDragEnd: (_) => setState(() => _gestureHint = null),
          onHorizontalDragUpdate: _onSeekDrag,
          onHorizontalDragEnd: _onSeekDragEnd,
          child: Stack(
            fit: StackFit.expand,
            children: [
              VideoPlayer(controller),
              if (_danmakuShow && _danmakus.isNotEmpty)
                _buildDanmakuLayer(controller),
            ],
          ),
        ),
      ),
    );
  }

  /// 进入「悬浮窗」：优先系统画中画（Android），否则退回页内小窗
  ///
  /// 返回 true 表示已进入系统画中画。
  Future<bool> _enterPipOrMini() async {
    final controller = _controller;
    if (controller != null && controller.value.isInitialized) {
      // iOS 的系统画中画会激活 .playback 音频会话，**打断**其它 App 正在放的音乐。
      // 进入前先探测一下，用户不同意就中止（Android 的 PiP 不动音频会话，无需询问）。
      if (!kIsWeb &&
          Platform.isIOS &&
          await VideoPip.isSupported() &&
          !await _confirmInterruptOtherAudio()) {
        return false;
      }
      final ratio = controller.value.aspectRatio;
      final ok = await VideoPip.enter(
        // iOS：pip_kit 会把「屏幕上这个 widget 里的 AVPlayerLayer」交给系统，
        // 所以必须给它正在显示的播放器；Android 忽略该参数（整页缩进 PiP）
        builder: (_) =>
            AspectRatio(aspectRatio: ratio, child: VideoPlayer(controller)),
        contentSize: Size(ratio * 1000, 1000),
        width: (ratio * 1000).round().clamp(1, 1 << 20),
        height: 1000,
      );
      if (ok && mounted) {
        setState(() {
          _inPip = true;
          _showControls = false;
        });
        return true;
      }
    }
    if (mounted) setState(() => _miniMode = true);
    return false;
  }

  /// 其它 App 正在放音频时弹确认框
  ///
  /// 返回 false 表示用户选择取消 —— 调用方不要进入画中画
  /// （否则会把用户的音乐打断，且没有任何提示）。
  Future<bool> _confirmInterruptOtherAudio() async {
    final playing = await OtherAudioGuard.isOtherAudioPlaying();
    if (!playing || !mounted) return true;
    final go = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppI18n.t('float_window')),
        content: Text(AppI18n.t('pip_audio_interrupt_message')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppI18n.t('ok')),
          ),
        ],
      ),
    );
    return go ?? false;
  }

  /// 小窗（对应配置 defaultFloatWindow 的跨平台实现，见 video_mini_window.dart）
  Widget _buildMiniWindow(VideoPlayerController controller) {
    final size = MediaQuery.sizeOf(context);
    final windowSize = MiniWindowGeometry.sizeFor(
      size,
      aspectRatio: controller.value.aspectRatio,
    );
    final offset = MiniWindowGeometry.clampOffset(
      _miniOffset ?? MiniWindowGeometry.defaultOffset(windowSize, size),
      windowSize,
      size,
    );
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => setState(() => _miniMode = false),
            child: const ColoredBox(
              color: Colors.black,
              child: Center(
                child: Text(
                  '小窗播放中，点击画面还原',
                  style: TextStyle(color: Colors.white24, fontSize: 13),
                ),
              ),
            ),
          ),
        ),
        VideoMiniWindow(
          offset: offset,
          size: windowSize,
          bounds: size,
          onMove: (value) => setState(() => _miniOffset = value),
          onRestore: () => setState(() => _miniMode = false),
          onClose: () => Navigator.maybePop(context),
          child: AspectRatio(
            aspectRatio: controller.value.aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                VideoPlayer(controller),
                if (_danmakuShow && _danmakus.isNotEmpty)
                  _buildDanmakuLayer(controller),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    final unplayable = _error != null || controller == null;
    return PopScope(
      // 无可播放控制器时不能劫持返回键，否则会误入小窗模式造成死界面
      canPop: !_isFullscreen && (!_pipSupported || unplayable),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (unplayable) {
          unawaited(_requestExit());
          return;
        }
        if (_isFullscreen) {
          unawaited(_toggleFullscreen());
          return;
        }
        unawaited(
          _enterPipOrMini().then((entered) {
            // 系统拒绝/不支持时按普通返回处理，避免页面卡住
            if (!entered) unawaited(_handleExit());
          }),
        );
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          top: !_isFullscreen,
          bottom: !_isFullscreen,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (controller != null && controller.value.isInitialized)
                if (_miniMode)
                  _buildMiniWindow(controller)
                else
                  _buildBigVideo(controller),
              if (_loading)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              if (_error != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          style: const TextStyle(color: Colors.white70),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            TextButton(
                              onPressed: _requestExit,
                              child: Text(
                                AppI18n.t('back'),
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            const SizedBox(width: 12),
                            TextButton(
                              onPressed: _retryAfterError,
                              child: Text(
                                AppI18n.t('retry'),
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (_gestureHint != null)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _gestureHint!,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ),
              if (_isFullscreen &&
                  _config.fullBottomProgressBar &&
                  controller != null &&
                  controller.value.isInitialized)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: VideoProgressIndicator(
                    controller,
                    allowScrubbing: false,
                    colors: const VideoProgressColors(
                      playedColor: Colors.white,
                      bufferedColor: Colors.white24,
                      backgroundColor: Colors.white12,
                    ),
                  ),
                ),
              // 小窗模式下不铺全屏控制层（否则会盖住整块黑底页面）
              // 锁屏：只保留一个解锁按钮，其余手势/控件全部隐藏
              if (_locked)
                Positioned(
                  right: 16,
                  bottom: 96,
                  child: IconButton(
                    iconSize: 32,
                    tooltip: AppI18n.t('unlock_screen'),
                    icon: const Icon(Icons.lock, color: Colors.white70),
                    onPressed: _toggleLock,
                  ),
                ),
              if (_showControls &&
                  !_miniMode &&
                  !_inPip &&
                  !_locked &&
                  controller != null)
                _buildControls(context, controller),
            ],
          ),
        ),
      ),
    );
  }

  /// 弹幕层：滚动（右→左）、顶部、底部三类
  Widget _buildDanmakuLayer(VideoPlayerController controller) {
    final position = controller.value.position.inMilliseconds / 1000.0;
    const visibleSeconds = 8.0;
    final width = MediaQuery.sizeOf(context).width;
    final visible = _danmakus.where((item) {
      final delta = position - item.time;
      return delta >= 0 && delta <= visibleSeconds;
    }).toList();

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final items = <Widget>[];
          var topRow = 0;
          var bottomRow = 0;
          for (final item in visible) {
            final progress = (position - item.time) / visibleSeconds;
            final color = Color(0xFF000000 | item.color);
            final text = Text(
              item.text,
              maxLines: 1,
              style: TextStyle(
                color: color,
                fontSize: 14,
                shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
              ),
            );
            if (item.isTop) {
              items.add(
                Positioned(
                  left: 0,
                  right: 0,
                  top: 8.0 + (topRow % 3) * 22,
                  child: Text(
                    item.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 2),
                      ],
                    ),
                  ),
                ),
              );
              topRow++;
            } else if (item.isBottom) {
              items.add(
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 8.0 + (bottomRow % 3) * 22,
                  child: Text(
                    item.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: color,
                      fontSize: 14,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 2),
                      ],
                    ),
                  ),
                ),
              );
              bottomRow++;
            } else {
              items.add(
                Positioned(
                  top: 8.0 + (topRow % 5) * 22,
                  left: width * (1 - progress),
                  child: text,
                ),
              );
              topRow++;
            }
          }
          return Stack(children: items);
        },
      ),
    );
  }

  Widget _buildControls(
    BuildContext context,
    VideoPlayerController controller,
  ) {
    final value = controller.value;
    final duration = value.duration;
    final position = _dragging ? _dragPosition : value.position;
    final hasPrev = _prevChapter() != null;
    final hasNext = _nextChapter() != null;

    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.maybePop(context),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _book?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                        ),
                      ),
                      if (_chapter != null)
                        Text(
                          _chapter!.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                // 倍速（对应上游 VideoPlayer.kt 右侧速度抽屉，8 档）
                IconButton(
                  tooltip: AppI18n.t('playback_speed'),
                  icon: const Icon(Icons.speed, color: Colors.white),
                  onPressed: () => unawaited(_pickSpeed(controller)),
                ),
                IconButton(
                  tooltip: 'danmaku',
                  icon: Icon(
                    _danmakuShow ? Icons.subtitles : Icons.subtitles_off,
                    color: Colors.white,
                  ),
                  onPressed: () => setState(() => _danmakuShow = !_danmakuShow),
                ),
                IconButton(
                  tooltip: 'float_window',
                  icon: Icon(
                    _miniMode
                        ? Icons.picture_in_picture_alt
                        : Icons.picture_in_picture_alt_outlined,
                    color: Colors.white,
                  ),
                  onPressed: () => unawaited(_enterPipOrMini()),
                ),
                // 锁屏（对应上游 VideoPlay.lockCurScreen）：锁住后所有手势失效
                IconButton(
                  tooltip: AppI18n.t('lock_screen'),
                  icon: const Icon(Icons.lock_open, color: Colors.white),
                  onPressed: _toggleLock,
                ),
                IconButton(
                  icon: const Icon(Icons.list, color: Colors.white),
                  onPressed: _openEpisodeSheet,
                ),
                IconButton(
                  tooltip: AppI18n.t('action_show_menu'),
                  icon: const Icon(Icons.more_vert, color: Colors.white),
                  onPressed: () => unawaited(_openMoreMenu()),
                ),
                IconButton(
                  icon: const Icon(Icons.settings, color: Colors.white),
                  onPressed: () => unawaited(showVideoSettingsDialog(context)),
                ),
              ],
            ),
          ),
        ),
        Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                iconSize: 36,
                icon: Icon(
                  Icons.skip_previous,
                  color: hasPrev ? Colors.white : Colors.white24,
                ),
                onPressed: hasPrev ? _playPrev : null,
              ),
              const SizedBox(width: 12),
              IconButton(
                tooltip: AppI18n.t('seek_back'),
                iconSize: 32,
                icon: const Icon(Icons.replay, color: Colors.white),
                onPressed: () => _seekByStep(-1),
              ),
              IconButton(
                iconSize: 56,
                icon: Icon(
                  value.isPlaying ? Icons.pause_circle : Icons.play_circle,
                  color: Colors.white,
                ),
                onPressed: _togglePlay,
              ),
              IconButton(
                tooltip: AppI18n.t('seek_forward'),
                iconSize: 32,
                icon: const Icon(Icons.forward, color: Colors.white),
                onPressed: () => _seekByStep(1),
              ),
              const SizedBox(width: 12),
              IconButton(
                iconSize: 36,
                icon: Icon(
                  Icons.skip_next,
                  color: hasNext ? Colors.white : Colors.white24,
                ),
                onPressed: hasNext ? _playNext : null,
              ),
            ],
          ),
        ),
        if (value.playbackSpeed > 1.0)
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 96),
              child: Text(
                '${value.playbackSpeed.toStringAsFixed(1)}x',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        if (_loadingEpisode)
          const Center(child: CircularProgressIndicator(color: Colors.white70)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.only(
              left: 8,
              right: 8,
              top: 4,
              bottom: 4 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
            child: Row(
              children: [
                Text(
                  _formatDuration(position),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Expanded(
                  child: Slider(
                    value: duration.inMilliseconds == 0
                        ? 0
                        : position.inMilliseconds
                                  .clamp(0, duration.inMilliseconds)
                                  .toDouble() /
                              duration.inMilliseconds,
                    onChangeStart: (v) {
                      setState(() {
                        _dragging = true;
                        _dragPosition = Duration(
                          milliseconds: (duration.inMilliseconds * v).round(),
                        );
                      });
                    },
                    onChanged: (v) {
                      setState(() {
                        _dragPosition = Duration(
                          milliseconds: (duration.inMilliseconds * v).round(),
                        );
                      });
                    },
                    onChangeEnd: (v) {
                      unawaited(
                        controller.seekTo(
                          Duration(
                            milliseconds: (duration.inMilliseconds * v).round(),
                          ),
                        ),
                      );
                      setState(() {
                        _dragging = false;
                        _hideControlsTimer?.cancel();
                        _scheduleHideControls();
                      });
                    },
                  ),
                ),
                Text(
                  _formatDuration(duration),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                IconButton(
                  icon: Icon(
                    _isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen,
                    color: Colors.white,
                  ),
                  onPressed: () => unawaited(_toggleFullscreen()),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}

/// 解析后的播放信息（对应上游 VideoPlay.videoUrl + mapHeadData）
class _PlayInfo {
  const _PlayInfo({required this.url, required this.headers});

  final String url;
  final Map<String, String> headers;
}
