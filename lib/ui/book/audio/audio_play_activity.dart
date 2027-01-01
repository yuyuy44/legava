library;

import 'package:legava/helpers/ui/ios_back_gesture.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:legava/view_models/audio_play.dart';
import 'package:legava/helpers/audio/audio_cache_manager.dart';
import 'package:legava/services/audio_cache_service.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/constants/book_type.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/helpers/config/app_config.dart';

import 'cover_rotation_widget.dart';
import 'immersive_listen_page.dart';

import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/source/source_call_back.dart';
import 'package:legava/ui/about/app_log_dialog.dart';
import 'package:legava/ui/login/source_login_activity.dart';
import 'package:legava/ui/book/source/edit/book_source_edit_activity.dart';
import 'package:legava/ui/book/toc/toc_activity.dart';
import 'package:legava/ui/book/audio/audio_play_view_model.dart';
import 'package:legava/ui/book/audio/audio_lyric_view.dart';
import 'package:legava/ui/app_router.dart';
import 'package:legava/utils/throttle.dart';

import '../changesource/change_book_source_dialog.dart'; // ChangeSourceDialog
import 'audio_skip_credits_dialog.dart'; // 跳过片头片尾

import 'package:legava/utils/app_toast.dart';

part 'audio_play_activity_parts.dart';

/// 音频播放界面 - 对应原 Android 项目的 AudioPlayActivity
class AudioPlayActivity extends ConsumerStatefulWidget {
  final String bookUrl;

  /// 是否在书架中打开（对应原项目 AudioPlay.inBookshelf）
  final bool inBookshelf;

  const AudioPlayActivity({
    super.key,
    required this.bookUrl,
    this.inBookshelf = true,
  });

  @override
  ConsumerState<AudioPlayActivity> createState() => _AudioPlayActivityState();
}

class _AudioPlayActivityState extends ConsumerState<AudioPlayActivity> {
  /// 是否在书架中（对应原项目 AudioPlay.inBookshelf）
  bool _inBookshelf = true;

  /// 是否正在拖动进度条（对应原项目 adjustProgress）
  bool _adjustProgress = false;

  /// 拖动进度条时的临时位置（毫秒）
  int _dragPositionMs = 0;

  /// 事件总线订阅列表
  /// 事件总线取消函数集合（observeEvent 返回 void Function()，统一在 dispose 中调用）
  final List<void Function()> _eventSubscriptions = [];

  /// 切歌节流器
  ///
  /// 上/下一曲是异步切换，连点会并发触发多次 prev()/next()，
  /// 表现为「跳过了好几首」或播放状态错乱。
  /// leading=true 保证首次点击立即响应，trailing=false 避免补执行多余点击。
  late final Throttle<void> _prevTrackThrottle;
  late final Throttle<void> _nextTrackThrottle;

  @override
  void initState() {
    super.initState();
    _inBookshelf = widget.inBookshelf;
    _prevTrackThrottle = throttle<void>(
      wait: 400,
      trailing: false,
      func: () => ref.read(audioPlayProvider.notifier).prev(),
    );
    _nextTrackThrottle = throttle<void>(
      wait: 400,
      trailing: false,
      func: () => ref.read(audioPlayProvider.notifier).next(),
    );
    _initEventListeners();
    // 监听换源后跳转阅读界面（对应原项目非音频分支 startActivityForBook + finish）
    ref.listen<AudioPlayActivityState>(
      audioPlayViewModelProvider(widget.bookUrl),
      (previous, next) {
        final bookUrl = next.navigateToReaderBookUrl;
        if (bookUrl != null && bookUrl.isNotEmpty) {
          // 清除标记，避免重复跳转
          ref
              .read(audioPlayViewModelProvider(widget.bookUrl).notifier)
              .clearNavigateToReader();
          if (!mounted) return;
          // 跳转阅读界面（对应原项目 startActivityForBook(book)）
          context.goToReader(bookUrl);
          // 关闭音频播放页（对应原项目 finish()）
          Navigator.of(context).pop();
        }
      },
    );

    // 加载书籍（对应原项目 AudioPlayActivity.onActivityCreated -> viewModel.initData(intent)）
    //
    // 这一步此前**从未被调用**，而 initData 是唯一会走到
    // AudioPlayNotifier.initBook 的入口（该方法全项目仅此一处调用）。
    // 缺失时页面不会加载任何书籍数据，表现为书名/封面/章节全空且无法播放，
    // 只有执行「换源」后（changeTo -> setBook）才会突然出现数据。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref
            .read(audioPlayViewModelProvider(widget.bookUrl).notifier)
            .initData(inBookshelf: widget.inBookshelf),
      );
    });
  }

  @override
  void dispose() {
    for (final cancel in _eventSubscriptions) {
      cancel();
    }
    _eventSubscriptions.clear();
    _prevTrackThrottle.cancel();
    _nextTrackThrottle.cancel();
    super.dispose();
  }

  /// 初始化事件总线监听（对应原项目 observeLiveBus）
  void _initEventListeners() {
    // 监听媒体按钮事件（对应原项目 observeEvent<Boolean>(EventBus.MEDIA_BUTTON)）
    // 收到媒体按钮事件时触发播放/暂停切换
    _eventSubscriptions.add(
      observeEvent(EventBus.mediaButton, (data) {
        if (!mounted) return;
        if (data == true) {
          _playButton();
        }
      }),
    );

    // 监听音频副标题（对应原项目 observeEventSticky<AUDIO_SUB_TITLE>）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioSubTitle, (data) {
        if (!mounted) return;
        setState(() {});
      }),
    );

    // 监听音频大小/总时长（对应原项目 observeEventSticky<AUDIO_SIZE>）
    // Riverpod 已通过 AudioPlayNotifier._durationSub → saveDurChapter 更新 state，
    // ref.watch(audioPlayProvider) 会自动触发重建，无需 setState（避免每秒冗余整页重建）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioSize, (_) {
        if (!mounted) return;
        // setState 已移除：Riverpod state 变更自动触发重建
      }),
    );

    // 监听音频进度（对应原项目 observeEventSticky<AUDIO_PROGRESS>）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioProgress, (data) {
        if (!mounted) return;
        // 拖动进度条时不更新进度（对应原项目 if (!adjustProgress)）
        if (!_adjustProgress) {
          setState(() {});
        }
      }),
    );

    // 监听音频状态（对应原项目 observeEventSticky<AUDIO_STATE>）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioState, (data) {
        if (!mounted) return;
        setState(() {});
      }),
    );

    // 监听播放模式变更（对应原项目 observeEventSticky<PLAY_MODE_CHANGED>）
    _eventSubscriptions.add(
      observeEvent(EventBus.playModeChanged, (data) {
        if (!mounted) return;
        setState(() {});
      }),
    );

    // 监听音频速度（对应原项目 observeEventSticky<AUDIO_SPEED>）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioSpeed, (data) {
        if (!mounted) return;
        setState(() {});
      }),
    );

    // 监听定时倒计时（对应原项目 observeEventSticky<AUDIO_DS>）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioDs, (data) {
        if (!mounted) return;
        setState(() {});
      }),
    );

    // 监听缓冲进度（对应原项目 observeEventSticky<AUDIO_BUFFER_PROGRESS>）
    // Riverpod 已通过 AudioPlayNotifier._bufferSub → state.copyWith(bufferProgress) 更新 state，
    // ref.watch(audioPlayProvider) 会自动触发重建，无需 setState（避免冗余整页重建）
    _eventSubscriptions.add(
      observeEvent(EventBus.audioBufferProgress, (_) {
        if (!mounted) return;
        // setState 已移除：Riverpod state 变更自动触发重建
      }),
    );
  }

  /// 毫秒转时长字符串（对应原项目 toDurationTime 扩展函数）
  String _toDurationTime(int milliseconds) {
    final totalSeconds = milliseconds ~/ 1000;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    if (hours > 0) {
      return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  /// 播放按钮处理（对应原项目 playButton）
  ///
  /// 根据当前播放状态执行不同操作：
  /// - PLAY -> 暂停
  /// - PAUSE -> 恢复播放
  /// - 其他 -> 加载或获取播放地址
  void _playButton() {
    final audioState = ref.read(audioPlayProvider);
    if (audioState.isPlaying) {
      unawaited(ref.read(audioPlayProvider.notifier).pause());
    } else if (audioState.isPaused) {
      unawaited(ref.read(audioPlayProvider.notifier).play());
    } else {
      unawaited(ref.read(audioPlayProvider.notifier).loadOrUpPlayUrl());
    }
  }

  /// 当前章节的歌词文本（对应上游 `chapter.getVariable("lyric")`）
  ///
  /// 书源在播放地址规则里把 LRC 写进章节变量；没有就是空串。
  /// 只在低频重建时调用（播放进度由内层 Consumer 隔离）。
  String _lyricOf(AudioPlayState state) {
    final chapter = state.currentChapter;
    if (chapter == null) return '';
    try {
      return chapter.getVariable('lyric');
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    // outer 仅订阅低/中频字段，高频 durChapterPos/bufferProgress 通过 Consumer 隔离避免播放进度触发整页重建
    // AudioPlayState 无 == override，用 record selector 做结构比较，再重构 AudioPlayState 保留 audioState.xxx 引用
    final audioFields = ref.watch(
      audioPlayProvider.select(
        (s) => (
          s.book,
          s.bookSource,
          s.currentChapter,
          s.isLoading,
          s.status,
          s.currentIndex,
          s.simulatedChapterSize,
          s.playMode,
          s.speed,
        ),
      ),
    );
    final audioState = AudioPlayState(
      book: audioFields.$1,
      bookSource: audioFields.$2,
      currentChapter: audioFields.$3,
      isLoading: audioFields.$4,
      status: audioFields.$5,
      currentIndex: audioFields.$6,
      simulatedChapterSize: audioFields.$7,
      playMode: audioFields.$8,
      speed: audioFields.$9,
    );

    return PopScope(
      canPop: allowIosSystemBack(false),
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) {
          // 结束听书（对应上游 AudioPlayActivity END_READ）
          final audio = ref.read(audioPlayProvider);
          SourceCallBack.callBackBook(
            event: SourceCallBack.endRead,
            source: audio.bookSource,
            book: audio.book,
            chapter: audio.currentChapter,
          );
          return;
        }
        unawaited(_handleBackPress());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            audioState.currentChapter?.title ?? 'audio_play'.getString(context),
          ),
          actions: [
            // 书源自定义按钮（对应上游 AudioPlayActivity menu_custom_btn）
            if (audioState.bookSource?.customButton == true)
              IconButton(
                icon: const Icon(Icons.extension),
                tooltip: 'custom_button'.getString(context),
                onPressed: () {
                  final audio = ref.read(audioPlayProvider);
                  final book = audio.book;
                  if (book == null) return;
                  unawaited(
                    SourceCallBack.callBackBtn(
                      event: SourceCallBack.clickCustomButton,
                      source: audio.bookSource,
                      book: book,
                      chapter: audio.currentChapter,
                      bookType: BookType.audio,
                    ),
                  );
                },
              ),
            // 沉浸听书入口（对应上游 ImmersiveListenActivity）
            if (AppConfig.instance.qualityVisual)
              IconButton(
                icon: const Icon(Icons.fullscreen),
                tooltip: 'immersive_listen'.getString(context),
                onPressed: () => _openImmersiveListen(),
              ),
            // 换源按钮（对应原项目 menu_change_source，showAsAction="always"）
            IconButton(
              icon: const Icon(Icons.swap_horiz),
              tooltip: 'change_origin'.getString(context),
              onPressed: () => _changeSource(),
            ),
            PopupMenuButton<String>(
              onSelected: (value) => _onMenuSelected(value),
              itemBuilder: (context) => [
                // 音频缓存：缓存/清除本章（对应上游 audio_play 缓存菜单）
                CheckedPopupMenuItem<String>(
                  value: 'quality_visual',
                  checked: AppConfig.instance.qualityVisual,
                  child: Text('quality_visual'.getString(context)),
                ),
                CheckedPopupMenuItem<String>(
                  value: 'cover_rotation',
                  checked: AppConfig.instance.coverRotation,
                  child: Text('cover_rotation'.getString(context)),
                ),
                PopupMenuItem<String>(
                  value: 'immersive_listen',
                  child: Row(
                    children: [
                      const Icon(Icons.fullscreen),
                      const SizedBox(width: 8),
                      Text('immersive_listen'.getString(context)),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'cache_chapter',
                  child: Row(
                    children: [
                      const Icon(Icons.download_for_offline),
                      const SizedBox(width: 8),
                      Text('audio_cache_current_chapter'.getString(context)),
                    ],
                  ),
                ),
                // 批量缓存后续 10 章（阶段D：队列+取消，不做通知/前台服务）
                PopupMenuItem<String>(
                  value: 'cache_next_10',
                  child: Row(
                    children: [
                      const Icon(Icons.download),
                      const SizedBox(width: 8),
                      Text('audio_cache_range'.getString(context)),
                    ],
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'clear_chapter_cache',
                  child: Row(
                    children: [
                      const Icon(Icons.delete_outline),
                      const SizedBox(width: 8),
                      Text(
                        'audio_cache_clear_current_chapter'.getString(context),
                      ),
                    ],
                  ),
                ),
                // 登录源（对应原项目 menu_login，当源有 loginUrl 时显示）
                if (audioState.bookSource?.loginUrl?.isNotEmpty ?? false)
                  PopupMenuItem<String>(
                    value: 'login',
                    child: Row(
                      children: [
                        const Icon(Icons.login),
                        const SizedBox(width: 8),
                        Text('login'.getString(context)),
                      ],
                    ),
                  ),
                // 复制音频URL（对应原项目 menu_copy_audio_url）
                PopupMenuItem<String>(
                  value: 'copy_audio_url',
                  child: Row(
                    children: [
                      const Icon(Icons.content_copy),
                      const SizedBox(width: 8),
                      Text('copy_play_url'.getString(context)),
                    ],
                  ),
                ),
                // 编辑书源（对应原项目 menu_edit_source）
                PopupMenuItem<String>(
                  value: 'edit_source',
                  child: Row(
                    children: [
                      const Icon(Icons.edit),
                      const SizedBox(width: 8),
                      Text('edit_book_source'.getString(context)),
                    ],
                  ),
                ),
                // WakeLock开关（对应原项目 menu_wake_lock，checkable）
                PopupMenuItem<String>(
                  value: 'wake_lock',
                  child: Row(
                    children: [
                      Icon(
                        AppConfig.instance.audioPlayUseWakeLock
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                      ),
                      const SizedBox(width: 8),
                      Text('keep_awake'.getString(context)),
                    ],
                  ),
                ),
                // 应用日志（对应原项目 menu_log）
                PopupMenuItem<String>(
                  value: 'log',
                  child: Row(
                    children: [
                      const Icon(Icons.article),
                      const SizedBox(width: 8),
                      Text('log'.getString(context)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Stack(
          children: [
            // 封面模糊背景（对应原项目 ivBg，使用封面图片模糊效果）
            // 使用极小尺寸解码 + GPU 双线性插值放大实现模糊，避免 ImageFilter.blur 在软件渲染下阻塞主线程
            if (audioState.book != null &&
                (audioState.book!.coverUrl?.isNotEmpty ?? false))
              Positioned.fill(
                child: RepaintBoundary(
                  child: Image(
                    image: ResizeImage(
                      NetworkImage(audioState.book!.coverUrl!),
                      width: 15,
                    ),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox.shrink(),
                  ),
                ),
              ),
            // 半透明遮罩层
            if (audioState.book != null &&
                (audioState.book!.coverUrl?.isNotEmpty ?? false))
              Positioned.fill(
                child: Container(
                  color: Theme.of(context).scaffoldBackgroundColor
                      .withValues(alpha: 0.6),
                ),
              ),
            // 加载进度指示器（对应原项目 progressLoading，通过 upLoading 回调控制显示/隐藏）
            if (audioState.isLoading)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(
                  backgroundColor: Colors.transparent,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    Color(ThemeConfig.getAccentColor()),
                  ),
                ),
              ),
            // 前景内容
            Column(
              children: [
                // 封面 + 歌词
                //
                // 对应上游 activity_audio_play.xml：ivCover 在上、lyricViewX 在下，
                // 歌词来自章节变量 `lyric`（LRC 文本，由书源写入）。
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Center(
                          child:
                              audioState.book != null &&
                                  (audioState.book!.coverUrl?.isNotEmpty ??
                                      false)
                              ? AppConfig.instance.qualityVisual
                                    ? GestureDetector(
                                        onTap: _openImmersiveListen,
                                        child: RotatingCover(
                                          coverUrl: audioState.book!.coverUrl,
                                          title: audioState.book!.name,
                                          author: audioState.book!.author,
                                          isPlaying: audioState.isPlaying,
                                          size: 220,
                                        ),
                                      )
                                    : Image(
                                        image: ResizeImage(
                                          NetworkImage(
                                            audioState.book!.coverUrl!,
                                          ),
                                          width: 600,
                                        ),
                                        fit: BoxFit.contain,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                              return const Icon(
                                                Icons.music_note,
                                                size: 100,
                                              );
                                            },
                                      )
                              : const Icon(Icons.music_note, size: 100),
                        ),
                      ),
                      if (_lyricOf(audioState).isNotEmpty)
                        Expanded(
                          flex: 2,
                          child: Consumer(
                            builder: (context, ref, _) {
                              final position = ref.watch(
                                audioPlayProvider.select(
                                  (s) => s.durChapterPos,
                                ),
                              );
                              return AudioLyricView(
                                lyric: _lyricOf(audioState),
                                positionMs: position,
                                onSeek: (ms) => unawaited(
                                  ref
                                      .read(audioPlayProvider.notifier)
                                      .adjustProgress(ms),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),

                // 播放控制区域
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // 章节标题
                        Text(
                          audioState.currentChapter?.title ??
                              'unknown_chapter'.getString(context),
                          style: Theme.of(context).textTheme.titleLarge,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),

                        // 进度条（包含缓冲进度）（对应原项目 Line 293-295）
                        // 使用毫秒为单位的 Slider，对齐原项目 SeekBar 逻辑
                        // Consumer 隔离高频字段 durChapterPos/bufferProgress，避免播放进度触发整页重建
                        Consumer(
                          builder: (context, ref, _) {
                            final prog = ref.watch(
                              audioPlayProvider.select(
                                (s) => (
                                  s.durChapterPos,
                                  s.durAudioSize,
                                  s.bufferProgress,
                                ),
                              ),
                            );
                            final durChapterPos = prog.$1;
                            final durAudioSize = prog.$2;
                            final bufferProgress = prog.$3;
                            final sliderPos = _adjustProgress
                                ? _dragPositionMs
                                : durChapterPos;
                            final sliderMax = durAudioSize > 0
                                ? durAudioSize.toDouble()
                                : 1.0;
                            final sliderValue = sliderPos.toDouble().clamp(
                              0.0,
                              sliderMax,
                            );

                            return Stack(
                              children: [
                                Slider(
                                  value: sliderValue,
                                  max: sliderMax,
                                  onChangeStart: (value) {
                                    // 对应原项目 onStartTrackingTouch -> adjustProgress = true
                                    _adjustProgress = true;
                                    _dragPositionMs = value.toInt();
                                  },
                                  onChanged: (value) {
                                    // 对应原项目 onProgressChanged -> 更新时间显示
                                    setState(() {
                                      _dragPositionMs = value.toInt();
                                    });
                                  },
                                  onChangeEnd: (value) {
                                    // 对应原项目 onStopTrackingTouch -> adjustProgress = false, AudioPlay.adjustProgress
                                    _adjustProgress = false;
                                    unawaited(
                                      ref
                                          .read(audioPlayProvider.notifier)
                                          .adjustProgress(value.toInt()),
                                    );
                                  },
                                ),
                                // 缓冲进度指示器
                                if (bufferProgress > 0)
                                  Positioned.fill(
                                    child: LinearProgressIndicator(
                                      value: bufferProgress / 100.0,
                                      backgroundColor: Colors.transparent,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Theme.of(context).colorScheme.onSurface
                                            .withValues(alpha: 0.3),
                                      ),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),

                        // 时间显示和定时倒计时（对应原项目 Line 301-304）
                        // Consumer 隔离高频字段 durChapterPos，避免播放进度触发整页重建
                        Consumer(
                          builder: (context, ref, _) {
                            final prog = ref.watch(
                              audioPlayProvider.select(
                                (s) => (
                                  s.durChapterPos,
                                  s.durAudioSize,
                                  s.timeMinute,
                                ),
                              ),
                            );
                            final durChapterPos = prog.$1;
                            final durAudioSize = prog.$2;
                            final timeMinute = prog.$3;
                            final displayPos = _adjustProgress
                                ? _dragPositionMs
                                : durChapterPos;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_toDurationTime(displayPos)),
                                Row(
                                  children: [
                                    if (timeMinute > 0)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                        ),
                                        child: Text(
                                          '${timeMinute}m',
                                          // 与同一行其它时间文字一致，继承主题色
                                        ),
                                      ),
                                    Text(_toDurationTime(durAudioSize)),
                                  ],
                                ),
                              ],
                            );
                          },
                        ),

                        const SizedBox(height: 16),

                        // 播放控制按钮
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // 上一曲按钮（对应原项目 ivSkipPrevious，根据 durChapterIndex 禁用）
                            IconButton(
                              icon: const Icon(Icons.skip_previous),
                              tooltip: 'previous_chapter'.getString(context),
                              onPressed: audioState.currentIndex > 0
                                  ? _prevTrackThrottle.call
                                  : null,
                            ),
                            // 播放按钮（对应原项目 fabPlayStop，长按停止）
                            GestureDetector(
                              onLongPress: () {
                                unawaited(
                                  ref.read(audioPlayProvider.notifier).stop(),
                                );
                              },
                              child: IconButton(
                                icon: Icon(
                                  audioState.isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_filled,
                                  size: 64,
                                ),
                                // 主播放按钮此前无 tooltip，与同排其它按钮不一致
                                tooltip:
                                    (audioState.isPlaying
                                            ? 'pause'
                                            : 'audio_play')
                                        .getString(context),
                                onPressed: () {
                                  if (audioState.isPlaying) {
                                    unawaited(
                                      ref
                                          .read(audioPlayProvider.notifier)
                                          .pause(),
                                    );
                                  } else {
                                    unawaited(
                                      ref
                                          .read(audioPlayProvider.notifier)
                                          .play(),
                                    );
                                  }
                                },
                              ),
                            ),
                            // 下一曲按钮（对应原项目 ivSkipNext，根据 durChapterIndex 禁用）
                            IconButton(
                              icon: const Icon(Icons.skip_next),
                              tooltip: 'next_chapter'.getString(context),
                              onPressed:
                                  audioState.currentIndex <
                                      audioState.simulatedChapterSize - 1
                                  ? _nextTrackThrottle.call
                                  : null,
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),

                        // 功能按钮（对应原项目 ll_play_menu）
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // 播放模式切换（对应原项目 ivPlayMode）
                            IconButton(
                              icon: Icon(_getPlayModeIcon(audioState.playMode)),
                              tooltip: audioState.playMode.name,
                              onPressed: () {
                                ref
                                    .read(audioPlayProvider.notifier)
                                    .changePlayMode();
                              },
                            ),
                            // 定时关闭（对应原项目 ivTimer）
                            IconButton(
                              icon: const Icon(Icons.timer),
                              tooltip: 'timer_off'.getString(context),
                              onPressed: () {
                                unawaited(_showTimerDialog());
                              },
                            ),
                            // 跳过片头片尾（对应上游 menu_skip_book_credits）
                            IconButton(
                              icon: const Icon(Icons.content_cut),
                              tooltip: 'skip_book_credits'.getString(context),
                              onPressed: () => unawaited(
                                showAudioSkipCreditsDialog(context, ref),
                              ),
                            ),
                            // 快退/减速（对应原项目 ivFastRewind）
                            IconButton(
                              icon: const Icon(Icons.fast_rewind),
                              tooltip: 'slow_down'.getString(context),
                              onPressed: () {
                                ref
                                    .read(audioPlayProvider.notifier)
                                    .adjustSpeed(-0.1);
                              },
                            ),
                            // 播放速度显示
                            Text(
                              '${audioState.speed.toStringAsFixed(1)}X',
                              style: const TextStyle(fontSize: 14),
                            ),
                            // 快进/加速（对应原项目 ivFastForward）
                            IconButton(
                              icon: const Icon(Icons.fast_forward),
                              tooltip: 'speed_up'.getString(context),
                              onPressed: () {
                                ref
                                    .read(audioPlayProvider.notifier)
                                    .adjustSpeed(0.1);
                              },
                            ),
                            // 章节导航（对应原项目 ivChapter）
                            IconButton(
                              icon: const Icon(Icons.list),
                              tooltip: 'chapter_list'.getString(context),
                              onPressed: () {
                                _openToc();
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 获取播放模式图标（对应原项目 updatePlayModeIcon / playMode.iconRes）
  IconData _getPlayModeIcon(PlayMode mode) {
    switch (mode) {
      case PlayMode.listEndStop:
        return Icons.stop_circle_outlined;
      case PlayMode.singleLoop:
        return Icons.repeat_one;
      case PlayMode.random:
        return Icons.shuffle;
      case PlayMode.listLoop:
        return Icons.repeat;
    }
  }

  /// 菜单项选择处理（对应原项目 onCompatOptionsItemSelected）
  /// 复制播放地址：书源可接管（对应上游 CLICK_COPY_PLAY_URL 的 noCall）
  Future<void> _handleCopyPlayUrl(AudioPlayState audioState) async {
    final playUrl =
        audioState.currentPlayUrl ?? audioState.currentChapter?.url ?? '';
    final audio = ref.read(audioPlayProvider);
    final book = audio.book;
    if (book != null) {
      final outcome = await SourceCallBack.callBackBtn(
        event: SourceCallBack.clickCopyPlayUrl,
        source: audio.bookSource,
        book: book,
        chapter: audio.currentChapter,
        bookType: BookType.audio,
        result: playUrl,
      );
      if (outcome.skipsDefaultAction) return;
    }
    if (!mounted) return;
    if (playUrl.isNotEmpty) {
      unawaited(Clipboard.setData(ClipboardData(text: playUrl)));
      AppToast.showMessage('copied_play_url'.getString(context));
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('no_play_url'.getString(context))));
    }
  }

  /// 缓存当前章节（对应上游 AudioPlayActivity.cacheCurrentChapter）
  Future<void> _handleCacheChapter(dynamic audioState) async {
    final book = audioState.book;
    final bookSource = audioState.bookSource;
    final chapter = audioState.currentChapter;
    if (book == null || bookSource == null || chapter == null) return;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('audio_cache_start_range'.getString(context)),
        duration: const Duration(seconds: 1),
      ),
    );
    try {
      await AudioCacheManager.cacheChapter(bookSource, book, chapter);
    } catch (e) {
      if (!mounted) return;
      AppToast.showMessage('$e');
    }
  }

  /// 批量缓存当前章之后 10 章（阶段D 简化入口）
  Future<void> _handleCacheNextRange(dynamic audioState) async {
    final book = audioState.book;
    final source = audioState.bookSource;
    final chapter = audioState.currentChapter;
    if (book == null || source == null || chapter == null) return;

    if (AudioCacheService.instance.isRunning) {
      AudioCacheService.instance.cancel();
      return;
    }
    final chapters = await appDb.bookChapterDao.getChapterList(book.bookUrl);
    if (chapters.isEmpty || !mounted) return;

    final start = chapter.index + 1;
    final end = start + 9;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('audio_cache_start_range'.getString(context)),
        duration: const Duration(seconds: 1),
      ),
    );
    await AudioCacheService.instance.start(
      AudioCacheTask(
        book: book,
        source: source,
        startIndex: start,
        endIndex: end,
      ),
      getChapters: () async => chapters,
    );
  }

  /// 清除当前章节缓存（对应上游 clearCurrentAudioCache）
  Future<void> _handleClearChapterCache(dynamic audioState) async {
    final book = audioState.book;
    final chapter = audioState.currentChapter;
    if (book == null || chapter == null) return;
    final removed = await AudioCacheManager.removeCachedChapter(
      book.bookUrl,
      chapter,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          (removed
                  ? 'audio_cache_current_chapter_cleared'
                  : 'audio_cache_current_chapter_not_found')
              .getString(context),
        ),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _onMenuSelected(String value) {
    final audioState = ref.read(audioPlayProvider);
    switch (value) {
      case 'quality_visual':
        AppConfig.instance.qualityVisual = !AppConfig.instance.qualityVisual;
        setState(() {});
        break;
      case 'cover_rotation':
        AppConfig.instance.coverRotation = !AppConfig.instance.coverRotation;
        setState(() {});
        break;
      case 'immersive_listen':
        _openImmersiveListen();
        break;
      // 缓存本章（对应上游 cacheCurrentChapter）
      case 'cache_chapter':
        unawaited(_handleCacheChapter(audioState));
        break;
      // 清除本章缓存（对应上游 clearCurrentAudioCache）
      // 批量缓存后续 10 章（对应上游 showAudioCacheRange 的简化入口）
      case 'cache_next_10':
        unawaited(_handleCacheNextRange(audioState));
        break;
      case 'clear_chapter_cache':
        unawaited(_handleClearChapterCache(audioState));
        break;
      // 登录源（对应原项目 menu_login）
      case 'login':
        final bookSource = audioState.bookSource;
        if (bookSource != null) {
          // 统一走 SourceLoginActivity 分派 v1/v2/WebView，
          // 直接弹 V2Dialog 会让 v1 源和纯 WebView 源的入口失效。
          unawaited(
            Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => SourceLoginActivity(
                  sourceKey: bookSource.bookSourceUrl,
                  sourceType: 'bookSource',
                ),
              ),
            ),
          );
        }
        break;
      // 复制音频URL（对应原项目 menu_copy_audio_url）
      case 'copy_audio_url':
        // 对应原项目 sendToClip(AudioPlayService.url)。
        // 抽出异步方法，避免把整个 _onMenuSelected 改成 async 后
        // 其它分支的 context 使用出现跨 await 的 lint。
        unawaited(_handleCopyPlayUrl(audioState));
        break;
      // 编辑书源（对应原项目 menu_edit_source）
      case 'edit_source':
        final bookSource = audioState.bookSource;
        if (bookSource != null) {
          unawaited(
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BookSourceEditActivity(
                  bookSourceUrl: bookSource.bookSourceUrl,
                ),
              ),
            ).then((_) {
              // 编辑完成后更新书源（对应原项目 sourceEditResult）
              unawaited(
                ref
                    .read(audioPlayViewModelProvider(widget.bookUrl).notifier)
                    .upSource(),
              );
            }),
          );
        }
        break;
      // WakeLock开关（对应原项目 menu_wake_lock）
      case 'wake_lock':
        AppConfig.instance.audioPlayUseWakeLock =
            !AppConfig.instance.audioPlayUseWakeLock;
        // 切换 WakeLock 配置后，根据当前播放状态立即生效
        if (AppConfig.instance.audioPlayUseWakeLock) {
          unawaited(WakelockPlus.enable());
        } else {
          unawaited(WakelockPlus.disable());
        }
        setState(() {});
        break;
      // 应用日志（对应原项目 menu_log）
      case 'log':
        unawaited(
          showDialog(
            context: context,
            builder: (context) => const AppLogDialog(),
          ),
        );
        break;
    }
  }

  /// 处理返回键（对应原项目 AudioPlayActivity.finish）
  Future<void> _handleBackPress() async {
    if (!mounted) return;
    final book = ref.read(audioPlayProvider).book;
    if (book == null) {
      Navigator.of(context).pop();
      return;
    }

    // 已在书架中，直接退出（对应原项目 if (AudioPlay.inBookshelf) return super.finish()）
    if (_inBookshelf) {
      Navigator.of(context).pop();
      return;
    }

    // 不显示加入书架提示，直接从书架移除并退出（对应原项目 if (!AppConfig.showAddToShelfAlert)）
    if (!AppConfig.instance.showAddToShelfAlert) {
      await ref
          .read(audioPlayViewModelProvider(widget.bookUrl).notifier)
          .removeFromBookshelf();
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    // 显示加入书架提示对话框（对应原项目 alert(title = getString(R.string.add_to_bookshelf))）
    _showAddToShelfDialog();
  }

  /// 显示加入书架提示对话框（对应原项目 AudioPlayActivity.finish 中的 alert）
  void _showAddToShelfDialog() =>
      _showAddToShelfDialogImpl(context: context, state: this);

  /// 打开章节目录（对应原项目 ivChapter.setOnClickListener -> tocActivityResult.launch）
  void _openToc() {
    final book = ref.read(audioPlayProvider).book;
    if (book == null) return;

    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TocScreen(bookUrl: book.bookUrl),
        ),
      ).then((result) {
        // 对应原项目 tocActivityResult 回调
        if (result != null && result is (int, int)) {
          final chapterIndex = result.$1;
          final pageIndex = result.$2;
          final audioState = ref.read(audioPlayProvider);
          if (chapterIndex != audioState.currentIndex || pageIndex == 0) {
            unawaited(
              ref.read(audioPlayProvider.notifier).jumpToChapter(chapterIndex),
            );
          }
        }
      }),
    );
  }

  /// 显示定时关闭对话框（对应原项目 TimerSliderPopup）
  Future<void> _showTimerDialog() =>
      _showTimerDialogImpl(context: context, state: this);

  /// 供分片文件触发重建（避免在 part 中直接调用受保护的 setState）
  void _openImmersiveListen() {
    unawaited(
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(builder: (_) => const ImmersiveListenPage()),
      ),
    );
  }

  void _requestRebuild() {
    if (mounted) setState(() {});
  }

  /// 换源（对应原项目 AudioPlayActivity.onCompatOptionsItemSelected Line 113）
  void _changeSource() {
    final audioState = ref.read(audioPlayProvider);

    if (audioState.book == null) {
      AppToast.showMessage('book_info_not_exist'.getString(context));
      return;
    }

    // 显示换源对话框（对应原项目 showDialogFragment(ChangeBookSourceDialog(it.name, it.author))）
    unawaited(
      showDialog(
        context: context,
        builder: (context) => ChangeSourceDialog(currentBook: audioState.book!),
      ),
    );
  }
}
