/// 沉浸听书页（对应上游 ImmersiveListenActivity.kt）
///
/// MD3 质感界面：模糊材质背景、大号旋转圆形封面、实时双行字幕、
/// 可点选跳转的完整字幕列表、播放/倍速/定时/章节/质感视效开关。
/// 关闭质感视效后可随时回到原音频播放界面。
library;

import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_localization/flutter_localization.dart';

import '../../../helpers/config/app_config.dart';
import '../../../helpers/config/theme_config.dart';
import '../../../utils/app_i18n.dart';
import '../../../view_models/audio_play.dart';
import 'cover_rotation_widget.dart';

/// 一条字幕（毫秒 + 文本）
class ImmersiveSubtitle {
  final int positionMs;
  final String text;

  const ImmersiveSubtitle(this.positionMs, this.text);
}

/// 解析章节变量 `lyric`（LRC 格式）为字幕列表
List<ImmersiveSubtitle> parseImmersiveLyrics(String lyric) {
  final result = <ImmersiveSubtitle>[];
  final stamp = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  for (final line in const LineSplitter().convert(lyric)) {
    final matches = stamp.allMatches(line).toList();
    if (matches.isEmpty) continue;
    final text = line.substring(matches.last.end).trim();
    if (text.isEmpty) continue;
    for (final m in matches) {
      final min = int.parse(m.group(1)!);
      final sec = int.parse(m.group(2)!);
      final frac = m.group(3) ?? '0';
      final millis =
          '$frac'
                  '000'
              .substring(0, 3);
      result.add(
        ImmersiveSubtitle(min * 60000 + sec * 1000 + int.parse(millis), text),
      );
    }
  }
  result.sort((a, b) => a.positionMs.compareTo(b.positionMs));
  return result;
}

class ImmersiveListenPage extends ConsumerStatefulWidget {
  const ImmersiveListenPage({super.key});

  @override
  ConsumerState<ImmersiveListenPage> createState() =>
      _ImmersiveListenPageState();
}

class _ImmersiveListenPageState extends ConsumerState<ImmersiveListenPage> {
  int _currentSubtitleIndex = -1;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(audioPlayProvider);
    final notifier = ref.read(audioPlayProvider.notifier);
    final theme = Theme.of(context);
    final accent = Color(ThemeConfig.getAccentColor());
    final cover = state.book?.coverUrl;
    final subtitles = _lyricsOf(state);
    final position = state.durChapterPos;
    final activeIndex = _indexOfSubtitle(subtitles, position);
    _currentSubtitleIndex = activeIndex;
    final currentText = activeIndex >= 0
        ? subtitles[activeIndex].text
        : (state.currentChapter?.title ?? '');
    final nextText = activeIndex >= 0 && activeIndex + 1 < subtitles.length
        ? subtitles[activeIndex + 1].text
        : '';

    return Scaffold(
      body: Stack(
        children: [
          // 模糊材质背景（上游 QualityBackdrop：封面 + 48dp 模糊 + tint）
          if (cover != null && cover.isNotEmpty)
            Positioned.fill(
              child: Image(
                image: ResizeImage(NetworkImage(cover), width: 15),
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          Positioned.fill(
            child: Container(
              color: theme.scaffoldBackgroundColor.withValues(alpha: 0.62),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        state.currentChapter?.title ??
                            'immersive_listen'.getString(context),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (value) {
                        if (value == 'quality_visual') {
                          setState(
                            () => AppConfig.instance.qualityVisual =
                                !AppConfig.instance.qualityVisual,
                          );
                        } else if (value == 'cover_rotation') {
                          setState(
                            () => AppConfig.instance.coverRotation =
                                !AppConfig.instance.coverRotation,
                          );
                        }
                      },
                      itemBuilder: (ctx) => [
                        CheckedPopupMenuItem<String>(
                          value: 'quality_visual',
                          checked: AppConfig.instance.qualityVisual,
                          child: Text('quality_visual'.getString(ctx)),
                        ),
                        CheckedPopupMenuItem<String>(
                          value: 'cover_rotation',
                          checked: AppConfig.instance.coverRotation,
                          child: Text('cover_rotation'.getString(ctx)),
                        ),
                      ],
                    ),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: RotatingCover(
                      coverUrl: cover,
                      title: state.book?.name,
                      author: state.book?.author,
                      isPlaying: state.isPlaying,
                      size: 260,
                    ),
                  ),
                ),
                // 实时双行字幕
                GestureDetector(
                  onTap: () => _showSubtitleList(subtitles, position),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    child: Column(
                      children: [
                        Text(
                          currentText,
                          maxLines: 2,
                          textAlign: TextAlign.center,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (nextText.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            nextText,
                            maxLines: 1,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                // 进度条
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Slider(
                    value: state.durAudioSize > 0
                        ? (position.clamp(0, state.durAudioSize)).toDouble()
                        : 0,
                    max: state.durAudioSize > 0
                        ? state.durAudioSize.toDouble()
                        : 1,
                    activeColor: accent,
                    onChanged: (v) =>
                        unawaited(notifier.adjustProgress(v.round())),
                  ),
                ),
                // 播放控制
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.skip_previous),
                        onPressed: state.hasPrevChapter
                            ? () => unawaited(notifier.prev())
                            : null,
                      ),
                      IconButton(
                        icon: const Icon(Icons.replay_10),
                        onPressed: () => unawaited(
                          notifier.adjustProgress(position - 10000),
                        ),
                      ),
                      FloatingActionButton.small(
                        heroTag: 'immersive_play',
                        backgroundColor: accent,
                        onPressed: () => unawaited(
                          state.isPlaying ? notifier.pause() : notifier.play(),
                        ),
                        child: Icon(
                          state.isPlaying ? Icons.pause : Icons.play_arrow,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.forward_10),
                        onPressed: () => unawaited(
                          notifier.adjustProgress(position + 10000),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.skip_next),
                        onPressed: state.hasNextChapter
                            ? () => unawaited(notifier.next())
                            : null,
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton(
                      onPressed: () => _pickSpeed(notifier, state.speed),
                      child: Text('${state.speed}x'),
                    ),
                    TextButton(
                      onPressed: () => _pickTimer(notifier, state.timeMinute),
                      child: Text(
                        state.timeMinute > 0
                            ? '${state.timeMinute}m'
                            : 'timer'.getString(context),
                      ),
                    ),
                    Text(
                      AppI18n.tFormat('immersive_chapter_progress', [
                        state.currentIndex + 1,
                        state.chapterSize,
                      ]),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<ImmersiveSubtitle> _lyricsOf(AudioPlayState state) {
    final chapter = state.currentChapter;
    if (chapter == null) return const [];
    try {
      return parseImmersiveLyrics(chapter.getVariable('lyric'));
    } catch (_) {
      return const [];
    }
  }

  int _indexOfSubtitle(List<ImmersiveSubtitle> subtitles, int positionMs) {
    if (subtitles.isEmpty) return -1;
    var index = -1;
    for (var i = 0; i < subtitles.length; i++) {
      if (subtitles[i].positionMs <= positionMs) {
        index = i;
      } else {
        break;
      }
    }
    return index;
  }

  void _showSubtitleList(List<ImmersiveSubtitle> subtitles, int position) {
    if (subtitles.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView.builder(
          itemCount: subtitles.length,
          itemBuilder: (_, i) => ListTile(
            title: Text(subtitles[i].text),
            selected: i == _currentSubtitleIndex,
            onTap: () {
              Navigator.of(ctx).pop();
              unawaited(
                ref
                    .read(audioPlayProvider.notifier)
                    .adjustProgress(subtitles[i].positionMs),
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _pickSpeed(AudioPlayNotifier notifier, double current) async {
    final picked = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('speed'.getString(ctx)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final speed in const [0.75, 1.0, 1.25, 1.5, 2.0])
              ListTile(
                title: Text('${speed}x'),
                selected: speed == current,
                onTap: () => Navigator.of(ctx).pop(speed),
              ),
          ],
        ),
      ),
    );
    if (picked != null) notifier.adjustSpeed(picked);
  }

  Future<void> _pickTimer(AudioPlayNotifier notifier, int current) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('timer'.getString(ctx)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final minute in const [0, 5, 10, 15, 30, 60])
              ListTile(
                title: Text(
                  minute == 0
                      ? 'cancel'.getString(ctx)
                      : '$minute ${'minute'.getString(ctx)}',
                ),
                selected: minute == current,
                onTap: () => Navigator.of(ctx).pop(minute),
              ),
          ],
        ),
      ),
    );
    if (picked != null) notifier.setTimer(picked);
  }
}
