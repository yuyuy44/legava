import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';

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
