import 'package:flutter/material.dart'; // Canvas
import 'column/base_column.dart';
import 'text_page.dart';
import 'package:legado_flutter/utils/canvasrecorder/canvas_recorder.dart'; // CanvasRecorder
import 'package:legado_flutter/ui/book/read/page/provider/chapter_provider.dart'; // ChapterProvider, FontMetrics
import 'package:legado_flutter/helpers/config/app_config.dart'; // AppConfig
import 'package:legado_flutter/helpers/config/read_book_config.dart'; // ReadBookConfig

/// 文本行实体 - 对应原 Android 项目的 TextLine.kt
class TextLine {
  String text;
  final List<BaseColumn> textColumns;
  double lineTop;
  double lineBase;
  double lineBottom;
  double indentWidth;
  int paragraphNum;
  int chapterPosition;
  int pagePosition;
  bool isTitle;
  bool isParagraphEnd;
  bool isImage;
  double startX;
  int indentSize;
  double extraLetterSpacing;
  double extraLetterSpacingOffsetX;
  double wordSpacing;
  bool exceed;
  bool onlyTextColumn;

  // 计算属性
  List<BaseColumn> get columns => textColumns;
  int get charSize => text.length;
  double get lineStart =>
      textColumns.isNotEmpty ? textColumns.first.start : 0.0;
  double get lineEnd => textColumns.isNotEmpty ? textColumns.last.end : 0.0;
  Iterable<int> get chapterIndices sync* {
    for (int i = chapterPosition; i <= chapterPosition + charSize; i++) {
      yield i;
    }
  }

  double get height => lineBottom - lineTop;

  bool isReadAloud = false;
  TextPage textPage = TextPage.emptyTextPage;
  bool isLeftLine = true;
  late CanvasRecorder canvasRecorder; // 对应原项目 Line 56
  int searchResultColumnCount = 0;

  TextLine({
    this.text = '',
    List<BaseColumn>? textColumns,
    this.lineTop = 0.0,
    this.lineBase = 0.0,
    this.lineBottom = 0.0,
    this.indentWidth = 0.0,
    this.paragraphNum = 0,
    this.chapterPosition = 0,
    this.pagePosition = 0,
    this.isTitle = false,
    this.isParagraphEnd = false,
    this.isImage = false,
    this.startX = 0.0,
    this.indentSize = 0,
    this.extraLetterSpacing = 0.0,
    this.extraLetterSpacingOffsetX = 0.0,
    this.wordSpacing = 0.0,
    this.exceed = false,
    this.onlyTextColumn = true,
  }) : textColumns = textColumns ?? [] {
    // 初始化 CanvasRecorder（对应原项目 Line 56）
    canvasRecorder = CanvasRecorder();
  }

  /// 添加列（对应原项目 Line 71-77）
  void addColumn(BaseColumn column) {
    if (column.runtimeType.toString() != 'TextColumn') {
      onlyTextColumn = false;
    }
    column.textLine = this;
    textColumns.add(column);
  }

  /// 获取指定索引的列（对应原项目 Line 79-83）
  BaseColumn getColumn(int index) {
    if (index >= 0 && index < textColumns.length) {
      return textColumns[index];
    }
    return textColumns.last;
  }

  /// 反向获取列（对应原项目 Line 85-87）
  BaseColumn getColumnReverseAt(int index, {int offset = 0}) {
    return textColumns[textColumns.length - 1 - offset - index];
  }

  /// 获取列数量（对应原项目 Line 89-91）
  int getColumnsCount() => textColumns.length;

  /// 更新顶部和底部位置（对应原项目 TextLine.upTopBottom Line 93-97）
  void upTopBottom(double durY, double textHeight, dynamic fontMetrics) {
    // 对应原项目 Line 94-96
    lineTop = ChapterProvider.paddingTop.toDouble() + durY;
    lineBottom = lineTop + textHeight;

    // 从 fontMetrics 获取 descent（Android 的 FontMetrics.descent）
    // Flutter 的 FontMetrics 没有 descent 字段，使用 bottom 近似
    if (fontMetrics != null) {
      // 尝试通过 MirrorSystem 或其他方式获取 bottom 字段
      // 由于 Dart 限制，这里简化处理：假设 fontMetrics 是 Map 或有 bottom 属性
      double descent = 0.0;

      // 方法 1: 如果是 Map，尝试获取 'bottom' 键
      if (fontMetrics is Map) {
        descent = (fontMetrics['bottom'] as num?)?.toDouble() ?? 0.0;
      }
      // 方法 2: 如果有 bottom getter，需要通过反射或其他方式访问
      // 这里简化为使用默认值

      lineBase = lineBottom - descent;
    } else {
      lineBase = lineBottom;
    }
  }

  /// 判断触摸点是否在此行内（对应原项目 Line 99-104）
  bool isTouch(double x, double y, double relativeOffset) {
    return y > lineTop + relativeOffset &&
        y < lineBottom + relativeOffset &&
        x >= lineStart &&
        x <= lineEnd;
  }

  /// 判断 Y 坐标是否在此行内（对应原项目 Line 106-109）
  bool isTouchY(double y, double relativeOffset) {
    return y > lineTop + relativeOffset && y < lineBottom + relativeOffset;
  }

  /// 判断是否可见（对应原项目 TextLine.isVisible Line 111-143）
  bool isVisible(double relativeOffset) {
    // 对应原项目 Line 112-142
    final top = lineTop + relativeOffset;
    final bottom = lineBottom + relativeOffset;
    final width = bottom - top;
    final visibleTop = ChapterProvider.paddingTop.toDouble();
    final visibleBottom = ChapterProvider.visibleBottom.toDouble();

    bool visible;

    if (top >= visibleTop && bottom <= visibleBottom) {
      // 完全可视（对应原项目 Line 119）
      visible = true;
    } else if (top <= visibleTop && bottom >= visibleBottom) {
      // 完全覆盖可视区域（对应原项目 Line 120）
      visible = true;
    } else if (top < visibleTop &&
        bottom > visibleTop &&
        bottom < visibleBottom) {
      // 上方第一行部分可视（对应原项目 Line 122-129）
      if (isImage) {
        visible = true;
      } else {
        final visibleRate = (bottom - visibleTop) / width;
        visible = visibleRate > 0.6;
      }
    } else if (top > visibleTop &&
        top < visibleBottom &&
        bottom > visibleBottom) {
      // 下方第一行部分可视（对应原项目 Line 131-138）
      if (isImage) {
        visible = true;
      } else {
        final visibleRate = (visibleBottom - top) / width;
        visible = visibleRate > 0.6;
      }
    } else {
      // 不可视（对应原项目 Line 140）
      visible = false;
    }

    return visible;
  }

  /// 设置朗读状态（对应原项目 Line 58-67）
  set readAloud(bool value) {
    if (isReadAloud != value) {
      invalidate();
    }
    if (value) {
      textPage.hasReadAloudSpan = true;
    }
    isReadAloud = value;
  }

  /// 绘制行（对应原项目 TextLine.draw Line 145-153）
  void draw(dynamic view, dynamic canvas) {
    if (canvas is! Canvas) return;

    // Flutter 中暂不实现优化渲染模式，直接调用 drawTextLine
    drawTextLine(view, canvas);
  }

  /// 绘制文本行（对应原项目 TextLine.drawTextLine Line 155-177）
  void drawTextLine(dynamic view, Canvas canvas) {
    // 遍历所有列，调用列的 draw 方法（对应原项目 Line 159-161）
    for (final column in columns) {
      column.draw(view, canvas);
    }

    // 墨水屏模式下的朗读和搜索下划线（对应原项目 Line 164-172）
    if (AppConfig.instance.isEInkMode &&
        (isReadAloud || searchResultColumnCount > 0)) {
      final underlinePaint = Paint()
        ..color =
            const Color(0xFF666666) // 默认灰色，与原项目一致
        ..strokeWidth = 1.0; // Flutter 中 1dp = 1.0
      final lineY = height - 1.0;
      canvas.drawLine(
        Offset(lineStart + indentWidth, lineY),
        Offset(lineEnd, lineY),
        underlinePaint,
      );
    }

    // 下划线模式（对应原项目 Line 174-176）
    if (ReadBookConfig.instance.underline && !isImage) {
      // 检查书籍是否为图片类型（需要 ReadBook.book?.isImage）
      // 这里简化处理，假设非图片书籍
      drawUnderline(canvas);
    }
  }

  /// 绘制下划线（对应原项目 TextLine.drawUnderline Line 218-227）
  void drawUnderline(Canvas canvas) {
    final underlinePaint = Paint()
      ..color =
          const Color(0xFF666666) // 默认灰色，与原项目一致
      ..strokeWidth = 1.0;
    final lineY = height - 1.0;
    canvas.drawLine(
      Offset(lineStart + indentWidth, lineY),
      Offset(lineEnd, lineY),
      underlinePaint,
    );
  }

  /// 使此行失效（对应原项目 Line 239-242）
  void invalidate() {
    invalidateSelf();
    textPage.invalidate();
  }

  /// 使自身失效（对应原项目 Line 244-246）
  void invalidateSelf() {
    // CanvasRecorder 缓存失效（对应原项目 Line 245）
    canvasRecorder.invalidate();
  }

  /// 回收记录器（对应原项目 TextLine.recycleRecorder Line 248-250）
  void recycleRecorder() {
    // 回收 CanvasRecorder（对应原项目 Line 249）
    canvasRecorder.recycle();
  }

  /// 复制文本行（对应原项目 TextLine.copy Line 252-273）
  TextLine copy() {
    return TextLine(
      text: text,
      textColumns: List<BaseColumn>.from(textColumns),
      lineTop: lineTop,
      lineBase: lineBase,
      lineBottom: lineBottom,
      indentWidth: indentWidth,
      paragraphNum: paragraphNum,
      chapterPosition: chapterPosition,
      pagePosition: pagePosition,
      isTitle: isTitle,
      isParagraphEnd: isParagraphEnd,
      isImage: isImage,
      startX: startX,
      indentSize: indentSize,
      extraLetterSpacing: extraLetterSpacing,
      extraLetterSpacingOffsetX: extraLetterSpacingOffsetX,
      wordSpacing: wordSpacing,
      exceed: exceed,
      onlyTextColumn: onlyTextColumn,
    );
  }

  static final TextLine emptyTextLine = TextLine();
}
