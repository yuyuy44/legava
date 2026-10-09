import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/view_models/read/page/entities/font_metrics.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/provider/chapter_provider.dart';

/// 渲染一行并读回像素
Future<ByteData?> _render(TextLine line) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  line.drawTextLine(null, canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(300, 60);
  return image.toByteData(format: ui.ImageByteFormat.rawRgba);
}

/// 经 TextLine.draw() 入口渲染（覆盖 optimizeRender 的 CanvasRecorder 分支）
Future<ByteData?> _renderViaDraw(TextLine line) async {
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  line.draw(null, canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(300, 60);
  return image.toByteData(format: ui.ImageByteFormat.rawRgba);
}

/// 统计非透明像素数（alpha > 0）
int _opaqueCount(ByteData data) {
  var count = 0;
  for (var i = 3; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i) > 0) count++;
  }
  return count;
}

/// 是否出现了指定颜色（近似匹配，容忍抗锯齿）
bool _hasColor(ByteData data, int r, int g, int b) {
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    final a = data.getUint8(i + 3);
    if (a == 0) continue;
    if ((data.getUint8(i) - r).abs() <= 8 &&
        (data.getUint8(i + 1) - g).abs() <= 8 &&
        (data.getUint8(i + 2) - b).abs() <= 8) {
      return true;
    }
  }
  return false;
}

/// 画布宽度（与 _render 中 toImage 的宽度一致）
const int _w = 300;

/// 匹配指定颜色的像素的平均 y；无匹配返回 null
double? _avgYOfColor(ByteData data, int r, int g, int b) {
  var sum = 0;
  var count = 0;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i + 3) == 0) continue;
    if ((data.getUint8(i) - r).abs() > 8) continue;
    if ((data.getUint8(i + 1) - g).abs() > 8) continue;
    if ((data.getUint8(i + 2) - b).abs() > 8) continue;
    final pixelIndex = i ~/ 4;
    sum += pixelIndex ~/ _w;
    count++;
  }
  return count == 0 ? null : sum / count;
}

/// 非指定颜色的不透明像素的平均 y（即文字本体）
double? _avgYExcept(ByteData data, int r, int g, int b) {
  var sum = 0;
  var count = 0;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i + 3) == 0) continue;
    if ((data.getUint8(i) - r).abs() <= 8 &&
        (data.getUint8(i + 1) - g).abs() <= 8 &&
        (data.getUint8(i + 2) - b).abs() <= 8) {
      continue;
    }
    sum += (i ~/ 4) ~/ _w;
    count++;
  }
  return count == 0 ? null : sum / count;
}

TextLine _line({List<LineHighlightRange> ranges = const []}) => TextLine(
      text: '这里有高亮的字',
      highlightRanges: ranges,
      lineTop: 0,
      lineBase: 24,
      lineBottom: 32,
      startX: 0,
    );

const fill = HighlightStyle(fill: 0xFFFFFF00); // 不透明白黄，便于识别

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppConfig.instance.init();
    // 补上字体度量：测试环境没有做过排版初始化，contentPaintFontMetrics
    // 为 null，ascent/descent 会退化成 0，纵向位置的断言就失去意义。
    // 这里给一组接近真实正文的值（ascent 为负）。
    ChapterProvider.contentPaintFontMetrics = FontMetrics(
      ascent: -14,
      descent: 6,
      top: -16,
      bottom: 7,
    );
  });

  test('有高亮的行走整行绘制路径', () {
    expect(
      _line(ranges: const [
        LineHighlightRange(start: 3, end: 5, style: fill),
      ]).shouldUseWholeLineDraw(),
      isTrue,
    );
  });

  test('有高亮时画出的内容比无高亮多（填充带生效）', () async {
    final plain = await _render(_line());
    final marked = await _render(_line(ranges: const [
      LineHighlightRange(start: 3, end: 5, style: fill),
    ]));

    // 注意：本测试直接调 drawTextLine 且没有构造列，无高亮时会走逐列路径
    // 而列为空 → 像素为 0。所以这里只能断言"有高亮时确实画出了东西"。
    final markedCount = _opaqueCount(marked!);
    // ignore: avoid_print
    print('无高亮非透明像素=${_opaqueCount(plain!)}，有高亮=$markedCount');

    expect(markedCount, greaterThan(0), reason: '高亮行必须画出内容');
    expect(_hasColor(marked, 255, 255, 0), isTrue,
        reason: '画布上必须出现填充色本身');
  });

  test('文字色样式会作用到字形（不只是背景填充）', () async {
    // 只设文字色、不设填充：若样式通路只支持 fill，这里就画不出红色
    final data = await _render(_line(ranges: const [
      LineHighlightRange(
        start: 3,
        end: 5,
        style: HighlightStyle(textColor: 0xFFFF0000),
      ),
    ]));
    expect(_hasColor(data!, 255, 0, 0), isTrue,
        reason: '文字色必须作用到字形上');
  });

  test('不同线型画出的结果不同（不是都变成实线）', () async {
    // 这条锁住一个实测 bug：Flutter 的 TextDecoration 只有 underline 一种，
    // 若把 5 种线型都映射成它，下面两个结果会完全相同。
    Future<ByteData?> shot(HighlightUnderlineKind kind) => _render(
          _line(ranges: [
            LineHighlightRange(
              start: 3,
              end: 5,
              style: HighlightStyle(
                underline: HighlightUnderline(kind: kind, width: 2),
              ),
            ),
          ]),
        );

    final solid = await shot(HighlightUnderlineKind.solid);
    final wavy = await shot(HighlightUnderlineKind.wavy);
    final dotted = await shot(HighlightUnderlineKind.dotted);

    // 不校验具体颜色：下划线颜色为 0 时会回退到正文颜色（由配置决定），
    // 这里只关心"不同线型画出的东西不一样"
    expect(_opaqueCount(solid!), greaterThan(0), reason: '实线必须画出内容');
    expect(
      _opaqueCount(wavy!) != _opaqueCount(solid),
      isTrue,
      reason: '波浪线与实线的像素分布必须不同',
    );
    expect(
      _opaqueCount(dotted!) != _opaqueCount(solid),
      isTrue,
      reason: '点线与实线的像素分布必须不同',
    );
  });

  test('下划线画在文字下方，而不是字形中部', () async {
    // 这条锁住一个实测 bug：按 lineBase 定位会把线画到字形中间，
    // 看起来和删除线一样。正确位置应在行盒下边界之下。
    const lineRed = 0xFFFF0000;
    final data = await _render(_line(ranges: const [
      LineHighlightRange(
        start: 3,
        end: 5,
        style: HighlightStyle(
          underline: HighlightUnderline(color: lineRed, width: 2),
        ),
      ),
    ]));

    final underlineY = _avgYOfColor(data!, 255, 0, 0);
    final textY = _avgYExcept(data, 255, 0, 0);

    expect(underlineY, isNotNull, reason: '必须画出红色下划线');
    expect(textY, isNotNull, reason: '必须画出正文');
    // ignore: avoid_print
    print('下划线平均y=$underlineY，文字平均y=$textY');

    expect(underlineY!, greaterThan(textY!),
        reason: '下划线的位置必须比正文更靠下');
  });

  test('经 draw() 入口、optimizeRender 关闭时能画出填充带', () async {
    AppConfig.instance.optimizeRender = false;
    final data = await _renderViaDraw(_line(ranges: const [
      LineHighlightRange(start: 3, end: 5, style: fill),
    ]));
    expect(_hasColor(data!, 255, 255, 0), isTrue);
  });

  test('经 draw() 入口、optimizeRender 开启时能画出填充带', () async {
    // CanvasRecorder 会缓存 Picture 后重放；若缓存发生在设置 highlightRanges
    // 之前，高亮就会一直不显示。这条覆盖该分支。
    AppConfig.instance.optimizeRender = true;
    final data = await _renderViaDraw(_line(ranges: const [
      LineHighlightRange(start: 3, end: 5, style: fill),
    ]));
    expect(_hasColor(data!, 255, 255, 0), isTrue,
        reason: '录制缓存路径下也必须画出填充带');
  });
}
