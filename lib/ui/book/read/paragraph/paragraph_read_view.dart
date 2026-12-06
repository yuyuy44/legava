import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io' show File;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:legava/constants/event_bus.dart';
import 'package:legava/data/entities/book.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/config/theme_config.dart';
import 'package:legava/helpers/read/read_image_loader.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';
import 'package:legava/view_models/read/page/entities/text_chapter.dart';

import 'paragraph_aloud_highlight.dart';
import 'paragraph_item.dart';

/// 段落阅读视图 - 对应原项目 ParagraphReadView.kt
///
/// 用原生可滚动列表替代自绘分页视图：每一段正文、每一张图片各占一个
/// [Semantics] 焦点，读屏软件可逐段朗读，普通用户仍可自由滚动。
/// 视图只负责展示与滚动，翻章、朗读、菜单等动作全部由阅读页通过回调提供。
class ParagraphReadView extends StatefulWidget {
  /// 当前章节；为 null 或尚未排版完成时显示 [message]
  final TextChapter? chapter;

  /// 章节未完成时的提示文字（对应原项目 ReadBook.msg / chapter.title）
  final String message;

  /// 恢复阅读用的章节内字符位置
  final int initialPosition;

  /// 恢复阅读用的段落项 id（上游 paragraphAnchor.itemId）
  final String? initialItemId;

  final int chapterIndex;
  final int chaptersSize;
  final bool isPlaying;
  final Book? book;

  final VoidCallback onMenu;
  final VoidCallback onPreviousChapter;
  final VoidCallback onNextChapter;
  final VoidCallback onPlayPause;
  final ValueChanged<String> onImageTap;

  /// 顶部段落变化（对应原项目 saveParagraphTop / reportTopItem）
  final ValueChanged<ParagraphItem>? onTopItemChanged;

  /// 用户主动滚动（对应原项目 beginUserScroll）
  final VoidCallback? onUserScroll;

  const ParagraphReadView({
    super.key,
    required this.chapter,
    required this.message,
    required this.initialPosition,
    this.initialItemId,
    required this.chapterIndex,
    required this.chaptersSize,
    required this.isPlaying,
    required this.book,
    required this.onMenu,
    required this.onPreviousChapter,
    required this.onNextChapter,
    required this.onPlayPause,
    required this.onImageTap,
    this.onTopItemChanged,
    this.onUserScroll,
  });

  @override
  State<ParagraphReadView> createState() => ParagraphReadViewState();
}

class ParagraphReadViewState extends State<ParagraphReadView> {
  final ScrollController _controller = ScrollController();
  final ValueNotifier<int> _topIndex = ValueNotifier<int>(0);

  /// 当前朗读高亮（对应上游 ParagraphReadView.aloudHighlight）
  ///
  /// 用 ValueNotifier 只刷新受影响的两个段落项，不 rebind 整个列表，
  /// 与上游「只遍历可见 holder、不 rebind」一致。
  final ValueNotifier<ParagraphAloudHighlight?> aloudHighlight =
      ValueNotifier<ParagraphAloudHighlight?>(null);
  final Map<int, double> _heights = {};
  List<double>? _prefixCache;

  List<ParagraphItem> _items = const [];
  TextChapter? _shownChapter;
  double _viewportHeight = 0;
  int? _anchorIndex;
  bool _programmatic = false;
  bool _positioned = false;
  int? _reportedPosition;
  bool _userScrolling = false;
  Timer? _userScrollTimer;
  void Function()? _cancelTtsListener;

  /// 未测量项的估算高度，用于首次定位
  static const double _estimatedItemHeight = 80.0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _syncChapter(restorePosition: true);
    // 对齐上游 followSpeech：朗读进度变化时把当前段落滚入视口，
    // 但用户手动滚动期间不打断。
    _cancelTtsListener = observeEvent(EventBus.ttsProgress, (data) {
      if (!mounted) return;
      int? progress;
      if (data is int) {
        progress = data;
      } else if (data is Map) {
        progress = data['progress'] as int?;
      }
      if (progress != null) followPosition(progress);
    });
  }

  @override
  void didUpdateWidget(ParagraphReadView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chapter != oldWidget.chapter) {
      _heights.clear();
      _prefixCache = null;
      _positioned = false;
      _syncChapter(restorePosition: true);
    } else if (widget.initialPosition != oldWidget.initialPosition &&
        widget.initialPosition != _reportedPosition) {
      // 目录/书签/进度条跳转：同一章节内位置变化也要滚动到对应段落。
      // 排除自己通过 onTopItemChanged 上报的位置，避免滚动回弹。
      scrollToPosition(widget.initialPosition);
    }
  }

  @override
  void dispose() {
    _cancelTtsListener?.call();
    _userScrollTimer?.cancel();
    _controller.removeListener(_onScroll);
    _controller.dispose();
    _topIndex.dispose();
    aloudHighlight.dispose();
    super.dispose();
  }

  void _syncChapter({required bool restorePosition}) {
    final chapter = widget.chapter;
    if (chapter == null || !chapter.isCompleted || chapter.pages.isEmpty) {
      _shownChapter = null;
      _items = const [];
      _anchorIndex = null;
      _prefixCache = null;
      // 对应上游 showMessage/setChapter 开头先清高亮
      aloudHighlight.value = null;
      return;
    }
    _shownChapter = chapter;
    _prefixCache = null;
    _items = buildParagraphItems(chapter);
    if (restorePosition) {
      final byId = widget.initialItemId == null
          ? -1
          : _items.indexWhere((item) => item.id == widget.initialItemId);
      _anchorIndex = byId >= 0
          ? byId
          : ParagraphPosition.findItemIndex(_items, widget.initialPosition);
      _positioned = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyAnchor());
    }
  }

  /// 仅测试使用：校验富文本高亮的切分结果
  @visibleForTesting
  TextSpan testHighlightedSpan(
    ParagraphItem item,
    ParagraphAloudHighlight? highlight,
    TextStyle base,
  ) => _highlightedSpan(item, highlight, base);

  /// 顶部可见段落（对应上游 ParagraphReadView.topItem）
  ParagraphItem? get topItem => _items.isEmpty
      ? null
      : _items[_topIndex.value.clamp(0, _items.length - 1)];

  /// 滚动到指定章节位置对应的段落（对应上游 scrollToPosition）
  ///
  /// 不走 [_applyAnchor]：那是「首次进入章节」的一次性定位，带 _positioned
  /// 守卫；目录/书签跳转属于同章内重定位，必须每次都生效。
  void scrollToPosition(int position) {
    if (_items.isEmpty || !_controller.hasClients) return;
    _anchorIndex = ParagraphPosition.findItemIndex(_items, position);
    _jumpTo(_offsetOf(_anchorIndex!));
    _reportTopItem();
  }

  /// 更新朗读高亮（对应上游 updateReadAloudHighlight）
  ///
  /// 只接受属于当前显示章节的高亮；相同值不触发重建。
  void updateReadAloudHighlight(ParagraphAloudHighlight? highlight) {
    final shown = _shownChapter?.chapter;
    final current =
        highlight != null &&
            highlight.matchesChapter(
              shown == null ? null : shown.bookUrl as String?,
              shown == null ? null : shown.url as String?,
            )
        ? highlight
        : null;
    if (aloudHighlight.value == current) return;
    aloudHighlight.value = current;
  }

  /// 朗读跟随（对应上游 followSpeech）
  ///
  /// 按 itemId 找到显示项，**仅当它不在视口内时**才滚动；用户手动滚动
  /// 期间不打断（上游 ParagraphScrollState.isSpeechRequestCurrent）。
  void followSpeech(String itemId) {
    if (_userScrolling || _items.isEmpty || !_controller.hasClients) return;
    final index = _items.indexWhere((item) => item.id == itemId);
    if (index < 0) return;
    final itemTop = _offsetOf(index);
    final itemBottom = _offsetOf(index) + _heightOf(index);
    final viewTop = _controller.offset;
    final viewBottom = viewTop + _viewportHeight;
    if (itemTop >= viewTop && itemBottom <= viewBottom) return;
    _jumpTo(itemTop);
  }

  /// 按屏滚动（对应上游 scrollScreen，音量键/翻页键在段落模式下改走它）
  void scrollScreen(bool forward) {
    if (!_controller.hasClients) return;
    _beginUserScroll();
    final distance = (_viewportHeight - MediaQuery.viewPaddingOf(context).top)
        .clamp(1.0, double.infinity);
    _controller.animateTo(
      (_controller.offset + (forward ? distance : -distance)).clamp(
        0.0,
        _controller.position.maxScrollExtent,
      ),
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  /// 按像素滚动（对应上游 scrollByPixels，鼠标滚轮在段落模式下改走它）
  void scrollByPixels(double distance) {
    if (distance == 0 || !_controller.hasClients) return;
    _beginUserScroll();
    _jumpTo(_controller.offset + distance);
  }

  /// 捕获当前视口（对应上游 ParagraphReadView.captureViewport）
  double captureViewport() => _controller.hasClients ? _controller.offset : 0.0;

  /// 恢复暂停前的视口（对应上游 restoreViewport）
  ///
  /// 恢复后短暂进入用户滚动静默窗口，避免紧接着到达的 TTS 进度事件
  /// 立刻把列表拉回朗读位置。
  void restoreViewport(double offset) {
    if (!_controller.hasClients) return;
    _jumpTo(offset);
    _userScrolling = true;
    _userScrollTimer?.cancel();
    _userScrollTimer = Timer(const Duration(milliseconds: 300), () {
      _userScrolling = false;
    });
  }

  /// 朗读跟随：仅在列表已布局且不是用户手动滚动时生效
  void followPosition(int position) {
    if (_items.isEmpty || !_controller.hasClients || _userScrolling) return;
    final index = ParagraphPosition.findItemIndex(_items, position);
    if (index == _topIndex.value) return;
    final offset = _offsetOf(index);
    if ((offset - _controller.offset).abs() < 4) return;
    _jumpTo(offset);
  }

  /// 对应上游 ParagraphScrollState.beginUserScroll：用户滚动后的静默窗口内
  /// 暂停朗读跟随，避免用户刚划走就被 TTS 进度强行拉回。
  void _beginUserScroll() {
    _userScrolling = true;
    _userScrollTimer?.cancel();
    _userScrollTimer = Timer(const Duration(seconds: 2), () {
      _userScrolling = false;
    });
    widget.onUserScroll?.call();
  }

  double _heightOf(int index) => _heights[index] ?? _estimatedItemHeight;

  double _offsetOf(int index) {
    if (index <= 0) return 0;
    final cache = _prefixCache ??= _buildPrefix();
    final bounded = index.clamp(0, _items.length);
    if (bounded < cache.length) return cache[bounded];
    var sum = cache.isNotEmpty ? cache.last : 0.0;
    for (var i = cache.length - 1; i < bounded; i++) {
      sum += _heightOf(i);
    }
    return sum;
  }

  List<double> _buildPrefix() {
    final prefix = <double>[0];
    for (var i = 0; i < _items.length; i++) {
      prefix.add(prefix.last + _heightOf(i));
    }
    return prefix;
  }

  void _onHeightChanged(int index, double height) {
    if (!mounted || index >= _items.length) return;
    final old = _heights[index];
    if (old != null && (old - height).abs() < 0.5) return;
    _heights[index] = height;
    _prefixCache = null;
    if (!_positioned) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyAnchor());
    }
  }

  void _applyAnchor() {
    if (!mounted || _positioned || !_controller.hasClients) return;
    final anchor = _anchorIndex;
    if (anchor == null || _items.isEmpty) return;
    _jumpTo(_offsetOf(anchor));
    _positioned = true;
    _reportTopItem();
  }

  void _jumpTo(double offset) {
    if (!_controller.hasClients) return;
    final max = _controller.position.maxScrollExtent;
    final target = offset.clamp(0.0, max > 0 ? max : 0.0);
    if ((_controller.offset - target).abs() < 0.5) return;
    _programmatic = true;
    _controller.jumpTo(target);
    // jumpTo 同步完成，下一帧再放开用户滚动标记，避免把程序滚动误判成手动导航
    WidgetsBinding.instance.addPostFrameCallback((_) => _programmatic = false);
  }

  void _onScroll() {
    if (_items.isEmpty) return;
    if (!_programmatic) _beginUserScroll();
    final offset = _controller.offset;
    int index = 0;
    final cache = _prefixCache ??= _buildPrefix();
    // 二分找最后一个起点不超过滚动位置的段落
    var low = 0;
    var high = _items.length - 1;
    while (low <= high) {
      final mid = (low + high) >> 1;
      if (cache[mid] <= offset) {
        index = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    if (index != _topIndex.value) {
      _topIndex.value = index;
      _reportTopItem();
    }
  }

  void _reportTopItem() {
    final item = topItem;
    if (item != null) {
      _reportedPosition = item.chapterPosition;
      widget.onTopItemChanged?.call(item);
    }
  }

  /// 把「剩余未读部分」[start, text.length) 染色
  ///
  /// 对应上游 `applyReadAloudHighlight`：用 AloudColorSpan 从当前读到的字
  /// 一直染到段末；墨水屏强调色是纯黑，额外叠下划线才看得出来。
  TextSpan _highlightedSpan(
    ParagraphItem item,
    ParagraphAloudHighlight? highlight,
    TextStyle base,
  ) {
    final start = highlight?.textStart(item);
    if (start == null || start <= 0 || start >= item.text.length) {
      return TextSpan(text: item.text, style: base);
    }
    final aloudStyle = TextStyle(
      color: Color(ThemeConfig.getAccentColor()),
      decoration: AppConfig.instance.isEInkMode
          ? TextDecoration.underline
          : TextDecoration.none,
    );
    return TextSpan(
      style: base,
      children: <InlineSpan>[
        TextSpan(text: item.text.substring(0, start)),
        TextSpan(text: item.text.substring(start), style: aloudStyle),
      ],
    );
  }

  TextStyle _textStyle(bool isTitle) {
    final painter = isTitle
        ? ChapterProvider.titlePaint
        : ChapterProvider.contentPaint;
    final span = painter?.text;
    final base = span is TextSpan
        ? (span.style ?? const TextStyle())
        : const TextStyle();
    final color = Color(ReadBookConfig().textColor);
    final fontSize = isTitle
        ? ReadBookConfig().titleSize.toDouble()
        : ReadBookConfig().textSize.toDouble();
    final extra = ReadBookConfig().lineSpacingExtra / 10.0;
    final height = fontSize > 0 ? (1.0 + extra / fontSize) : null;
    return base.copyWith(
      color: color,
      fontSize: fontSize > 0 ? fontSize : base.fontSize,
      height: height,
      letterSpacing: ReadBookConfig().letterSpacing,
    );
  }

  BoxDecoration _backgroundDecoration(double screenWidth) {
    final bg = ReadBookConfig.instance.config.curBgDrawable();
    // 纯色背景用当前 drawable 色，系统夜间切换后无需 upBg() 即可正确
    final baseColor = bg.color != null
        ? Color(bg.color!)
        : Color(
            ReadBookConfig.bgMeanColor != 0
                ? ReadBookConfig.bgMeanColor
                : 0xFFFFFFFF,
          );
    // 上游 ParagraphReadView.upBackground() 给背景 drawable 设置
    // alpha = bgAlpha/100*255，再叠在 bgMeanColor 上；底色不透明、图片层透明。
    // DecorationImage 没有 opacity，用 dstIn 的 ColorFilter 做等价合成。
    final alpha = (ReadBookConfig.instance.config.bgAlpha / 100).clamp(
      0.0,
      1.0,
    );
    final alphaFilter = ColorFilter.mode(
      Color.fromRGBO(0, 0, 0, alpha),
      BlendMode.dstIn,
    );
    DecorationImage? image;
    final targetWidth = (screenWidth * MediaQuery.devicePixelRatioOf(context))
        .round();
    if (bg.isAsset) {
      image = DecorationImage(
        image: ResizeImage(
          AssetImage('assets/${bg.assetPath}'),
          width: targetWidth,
        ),
        fit: BoxFit.cover,
        colorFilter: alphaFilter,
      );
    } else if (bg.isImage) {
      image = DecorationImage(
        image: ResizeImage(FileImage(File(bg.imagePath!)), width: targetWidth),
        fit: BoxFit.cover,
        colorFilter: alphaFilter,
      );
    } else if (bg.isNetwork) {
      image = DecorationImage(
        image: ResizeImage(NetworkImage(bg.networkUrl!), width: targetWidth),
        fit: BoxFit.cover,
        colorFilter: alphaFilter,
      );
    }
    return BoxDecoration(color: baseColor, image: image);
  }

  @override
  Widget build(BuildContext context) {
    // 跟随系统夜间模式时，亮度变化需触发重建以重新解析昼夜背景/文字色
    MediaQuery.platformBrightnessOf(context);
    final config = ReadBookConfig();
    final textColor = Color(config.textColor);
    final enabled = AppConfig.instance.paragraphReadMode;
    final showProgress = enabled && AppConfig.instance.paragraphReadProgress;
    final showControls = enabled && AppConfig.instance.paragraphReadControls;
    final screenWidth = MediaQuery.sizeOf(context).width;

    return DecoratedBox(
      decoration: _backgroundDecoration(screenWidth),
      child: Padding(
        // 对应上游 setPadding(cutout.left, statusInset, cutout.right, navigationInset)
        padding: MediaQuery.viewPaddingOf(context),
        child: Column(
          children: [
            Expanded(child: _buildBody(textColor)),
            if (showProgress) _buildProgress(textColor),
            if (showControls) _buildControls(textColor),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(Color textColor) {
    if (_shownChapter == null || _items.isEmpty) {
      // 对应上游 showMessage：章节未就绪时显示提示，点击打开阅读菜单
      return GestureDetector(
        onTap: widget.onMenu,
        child: Center(
          child: Semantics(
            container: true,
            button: true,
            label: widget.message,
            child: Text(
              widget.message,
              textAlign: TextAlign.center,
              style: _textStyle(false).copyWith(color: textColor),
            ),
          ),
        ),
      );
    }

    final config = ReadBookConfig();
    final paragraphSpacing =
        ChapterProvider.contentPaintTextHeight * config.paragraphSpacing / 10.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportHeight = constraints.maxHeight;
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification is ScrollUpdateNotification &&
                notification.dragDetails != null) {
              _beginUserScroll();
            }
            return false;
          },
          child: ListView.builder(
            controller: _controller,
            padding: EdgeInsets.only(
              left: config.paddingLeft.toDouble(),
              top: config.paddingTop.toDouble(),
              right: config.paddingRight.toDouble(),
              bottom: config.paddingBottom.toDouble(),
            ),
            // 上游通过 ItemDecoration 给最后一项补空白，让短段落也能滚到顶部
            itemCount: _items.length + 1,
            itemBuilder: (context, index) {
              if (index == _items.length) {
                final tail = (_viewportHeight - _heightOf(_items.length - 1))
                    .clamp(0.0, double.infinity);
                return SizedBox(height: tail);
              }
              final item = _items[index];
              return _MeasuredItem(
                index: index,
                onHeight: _onHeightChanged,
                child: Padding(
                  padding: EdgeInsets.only(bottom: paragraphSpacing),
                  child: _buildItem(context, index, item, textColor),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildItem(
    BuildContext context,
    int index,
    ParagraphItem item,
    Color textColor,
  ) {
    final menuLabel = AppI18n.t('paragraph_read_menu');
    final gesture = CustomSemanticsAction(label: menuLabel);
    if (item.isImage) {
      final imageNumber = _items
          .take(index + 1)
          .where((element) => element.isImage)
          .length;
      final label = I18nFmt.paragraphImage(imageNumber);
      return Semantics(
        container: true,
        image: true,
        label: label,
        customSemanticsActions: {gesture: widget.onMenu},
        child: GestureDetector(
          onTap: () => widget.onImageTap(item.imageSrc!),
          child: _ParagraphImage(src: item.imageSrc!, book: widget.book),
        ),
      );
    }

    return Semantics(
      container: true,
      header: item.isTitle,
      label: item.text,
      customSemanticsActions: {gesture: widget.onMenu},
      child: GestureDetector(
        onTap: widget.onMenu,
        child: Container(
          width: double.infinity,
          alignment: item.isTitle && ReadBookConfig().isMiddleTitle
              ? Alignment.center
              : Alignment.centerLeft,
          child: ValueListenableBuilder<ParagraphAloudHighlight?>(
            valueListenable: aloudHighlight,
            builder: (context, highlight, _) {
              return Text.rich(
                _highlightedSpan(item, highlight, _textStyle(item.isTitle)),
                textAlign: item.isTitle && ReadBookConfig().isMiddleTitle
                    ? TextAlign.center
                    : TextAlign.start,
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildProgress(Color textColor) {
    return ValueListenableBuilder<int>(
      valueListenable: _topIndex,
      builder: (context, value, child) {
        final chapter = _shownChapter;
        final item = topItem;
        final text = chapter == null || item == null
            ? ''
            : ParagraphPosition.readProgress(chapter, item);
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Center(
            // 上游刻意关闭 live region，避免每次滚动打断朗读
            child: Text(
              text,
              style: _textStyle(false).copyWith(fontSize: 12, color: textColor),
            ),
          ),
        );
      },
    );
  }

  Widget _buildControls(Color textColor) {
    final style = TextStyle(color: textColor, fontSize: 13);
    return Row(
      children: [
        Expanded(
          child: _buildControlButton(
            label: AppI18n.t('previous_chapter'),
            style: style,
            enabled: widget.chapterIndex > 0,
            onTap: widget.onPreviousChapter,
          ),
        ),
        Expanded(
          child: _buildControlButton(
            label: widget.isPlaying
                ? AppI18n.t('pause')
                : AppI18n.t('paragraph_play'),
            style: style,
            enabled: true,
            onTap: widget.onPlayPause,
          ),
        ),
        Expanded(
          child: _buildControlButton(
            label: AppI18n.t('next_chapter'),
            style: style,
            enabled: widget.chapterIndex < widget.chaptersSize - 1,
            onTap: widget.onNextChapter,
          ),
        ),
      ],
    );
  }

  Widget _buildControlButton({
    required String label,
    required TextStyle style,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 48,
      child: Semantics(
        container: true,
        button: true,
        enabled: enabled,
        label: label,
        child: TextButton(
          onPressed: enabled ? onTap : null,
          style: TextButton.styleFrom(
            foregroundColor: style.color,
            minimumSize: const Size.fromHeight(48),
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: style.copyWith(
              color: enabled
                  ? style.color
                  : style.color?.withValues(alpha: 0.4),
            ),
          ),
        ),
      ),
    );
  }
}

/// 报告段落实际高度，用于精确定位与顶部段落计算
class _MeasuredItem extends SingleChildRenderObjectWidget {
  final int index;
  final ValueChanged2<int, double> onHeight;

  const _MeasuredItem({
    required this.index,
    required this.onHeight,
    required super.child,
  });

  @override
  _RenderMeasuredItem createRenderObject(BuildContext context) =>
      _RenderMeasuredItem(index, onHeight);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasuredItem renderObject,
  ) {
    renderObject
      ..index = index
      ..onHeight = onHeight;
  }
}

typedef ValueChanged2<A, B> = void Function(A a, B b);

class _RenderMeasuredItem extends RenderProxyBox {
  _RenderMeasuredItem(this.index, this.onHeight);

  int index;
  ValueChanged2<int, double> onHeight;
  double? _lastHeight;

  @override
  void performLayout() {
    super.performLayout();
    final height = size.height;
    if (_lastHeight == height) return;
    _lastHeight = height;
    // 布局阶段不能触发 setState，等本帧结束后再上报
    WidgetsBinding.instance.addPostFrameCallback((_) {
      onHeight(index, height);
    });
  }
}

/// 段落图片：复用正文的图片加载/缓存链路（书源 Referer + 磁盘缓存）
class _ParagraphImage extends StatefulWidget {
  final String src;
  final Book? book;

  const _ParagraphImage({required this.src, required this.book});

  @override
  State<_ParagraphImage> createState() => _ParagraphImageState();
}

class _ParagraphImageState extends State<_ParagraphImage> {
  ui.Image? _image;
  Book? _retainedBook;
  String? _retainedSrc;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(_ParagraphImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.src != widget.src || oldWidget.book != widget.book) {
      _release();
      _image = null;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  void _release() {
    final book = _retainedBook;
    if (book == null) return;
    ReadImageLoader.release(_retainedSrc ?? widget.src, book: book);
    _retainedBook = null;
    _retainedSrc = null;
  }

  Future<void> _load() async {
    final book = widget.book;
    if (book == null) return;
    final image = await ReadImageLoader.load(widget.src, book: book);
    if (!mounted || image == null) return;
    final retained = ReadImageLoader.retain(widget.src, book: book);
    if (!mounted || retained == null) return;
    _release();
    _retainedBook = book;
    _retainedSrc = widget.src;
    setState(() => _image = retained);
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = image == null
            ? 64.0
            : width * image.height / (image.width == 0 ? 1 : image.width);
        return SizedBox(
          width: width,
          height: height.clamp(64.0, double.infinity),
          child: image == null
              ? const SizedBox.shrink()
              : RawImage(
                  image: image,
                  fit: BoxFit.contain,
                  width: width,
                  height: height,
                ),
        );
      },
    );
  }
}
