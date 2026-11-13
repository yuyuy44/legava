/// 音频播放页的歌词视图
///
/// 对应上游 `AudioPlayActivity` 的 `lyricViewX`：
/// 歌词文本来自章节变量 `lyric`（上游 `AudioPlay.durLyric =
/// chapter.getVariable("lyric")`，由书源在播放地址规则里写入 LRC 文本），
/// 逐行高亮并跟随播放进度滚动，点某一行可跳转。
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_lyric/flutter_lyric.dart';

class AudioLyricView extends StatefulWidget {
  const AudioLyricView({
    super.key,
    required this.lyric,
    required this.positionMs,
    this.onSeek,
  });

  /// LRC 文本（空串表示没有歌词，调用方应自行隐藏）
  final String lyric;

  /// 当前播放位置（毫秒）
  final int positionMs;

  /// 点击某行时跳转到该时间点（毫秒）
  final ValueChanged<int>? onSeek;

  @override
  State<AudioLyricView> createState() => _AudioLyricViewState();
}

class _AudioLyricViewState extends State<AudioLyricView> {
  final LyricController _controller = LyricController();

  /// 已载入的歌词文本，避免同一份文本反复解析
  String _loaded = '';

  @override
  void initState() {
    super.initState();
    _loadIfChanged();
  }

  @override
  void didUpdateWidget(covariant AudioLyricView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.lyric != oldWidget.lyric) {
      _loadIfChanged();
    }
    if (widget.positionMs != oldWidget.positionMs) {
      _controller.setPosition(Duration(milliseconds: widget.positionMs));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _loadIfChanged() {
    final text = widget.lyric.trim();
    if (text.isEmpty || text == _loaded) return;
    _loaded = text;
    _controller.load(text);
    _controller.setPosition(Duration(milliseconds: widget.positionMs));
  }

  @override
  Widget build(BuildContext context) {
    return LyricView(
      controller: _controller,
      // aurora 是面向深色背景的预设，播放页正好是封面模糊 + 暗色蒙层
      preset: LyricPresets.aurora,
      onLineTap: (line) {
        widget.onSeek?.call(line.seekPosition.inMilliseconds);
      },
    );
  }
}
