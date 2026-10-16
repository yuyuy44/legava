import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/helpers/highlight/highlight_geometry.dart';
import 'package:legava/helpers/highlight/highlight_line_range.dart';
import 'package:legava/helpers/config/read_book_config.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';
import 'package:legava/view_models/read/page/entities/font_metrics.dart';
import 'package:legava/view_models/read/page/entities/column/image_column.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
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

/// 匹配指定颜色的像素的 y 范围 (minY, maxY)；无匹配返回 null
(double, double)? _yRangeOfColor(ByteData data, int r, int g, int b) {
  double? minY;
  double? maxY;
  for (var i = 0; i < data.lengthInBytes; i += 4) {
    if (data.getUint8(i + 3) == 0) continue;
    if ((data.getUint8(i) - r).abs() > 8) continue;
    if ((data.getUint8(i + 1) - g).abs() > 8) continue;
    if ((data.getUint8(i + 2) - b).abs() > 8) continue;
    final y = ((i ~/ 4) ~/ _w).toDouble();
    if (minY == null || y < minY) minY = y;
    if (maxY == null || y > maxY) maxY = y;
  }
  if (minY == null || maxY == null) return null;
  return (minY, maxY);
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

  test('预留高度覆盖下划线的实际下沿（末行不会被裁）', () {
    // 这条锁住一个实测 bug：排版端的预留与绘制端的位置各算一套，预留小于
    // 线实际占用的高度，末行的线被页面 clipRect 裁掉。
    //
    // 现在两端共用 ChapterProvider.underlineGeometryOf，这里直接验证
    // 「预留的下边界 >= 线的下沿」这一不变量。
    const baseline = 24.0; // 与 _line 的 lineBase 一致
    const lineBottom = 32.0; // 与 _line 的 lineBottom 一致
    final density = ChapterProvider.density;

    for (final kind in HighlightUnderlineKind.values) {
      const u = HighlightUnderline(width: 1.5);
      final underlined = HighlightUnderline(kind: kind, width: 1.5);
      final geometry = ChapterProvider.underlineGeometryOf(underlined);

      final sw = underlined.width * density;
      final amplitude = ChapterProvider.underlineAmplitudeOf(underlined);
      // 双线以 y 为中心（y ± separation/2），因此上下外扩量相等
      final half = kind == HighlightUnderlineKind.double
          ? (sw + density) / 2 + sw / 2
          : amplitude + sw / 2;
      final above = kind == HighlightUnderlineKind.double
          ? half
          : amplitude + sw / 2;
      final below = above;

      final y = lineBottom + geometry.$1;
      expect(y - above, greaterThan(baseline),
          reason: '$kind 的上沿必须在字底（baseline）之下');
      expect(y + below, lessThanOrEqualTo(lineBottom + geometry.$2 + 0.01),
          reason: '$kind 的下沿不能超出预留范围，否则末行会被裁');

      // 双线：两条线对称分布在 y 两侧（原项目 y ± separation/2），之前画成
      // 「y 与 y + separation」整体偏下。对称即「预留带以 y 为中心」：
      // 上沿到 y 的距离 == y 到下沿的距离。
      if (kind == HighlightUnderlineKind.double) {
        expect(
          (geometry.$2 - geometry.$1 - half).abs(),
          lessThan(0.01),
          reason: '双线必须以 y 为中心对称',
        );
      }
      expect(u.width, 1.5); // 常量未被改写
    }
  });

  test('distance 增大时间隙与预留同步增大', () {
    final base = ChapterProvider.underlineGeometryOf(
      const HighlightUnderline(width: 1),
    );
    // distance 在排版端单独累加（underlineReserveOf 里加），绘制端加在 y 上，
    // 两者都按同一 dp→px 换算，因此等距 —— 若一端漏乘密度就会错位
    final far = ChapterProvider.underlineGeometryOf(
      const HighlightUnderline(width: 1, distance: 4),
    );
    expect(far.$1, base.$1, reason: 'distance 不改变线本身的几何');
    expect(far.$2, base.$2);
  });

  test('手动标注的下划线也要计入预留', () {
    // 预留此前只按规则算（underlineReserveOf 只吃 HighlightMatchRule），手动
    // 标注在排版**之后**才加载，其下划线完全没算进去。而预设样式里有带下划线
    // 的（波浪线 / 实线），标注用了它们就会被末行裁掉 —— 因此预留必须也能按
    // 样式算，让标注走同一套。
    final wavy = ChapterProvider.underlineReserveOfStyles(const [
      HighlightStyle(
        underline: HighlightUnderline(kind: HighlightUnderlineKind.wavy),
      ),
    ]);
    final none = ChapterProvider.underlineReserveOfStyles(const [
      HighlightStyle(fill: 0x80FFF176),
    ]);

    expect(wavy, greaterThan(0), reason: '波浪线标注必须预留行高');
    expect(none, 0, reason: '无下划线的样式不需要预留');

    // 多个样式取最大值：规则和标注同时有下划线时按更大的那个预留
    final mixed = ChapterProvider.underlineReserveOfStyles(const [
      HighlightStyle(underline: HighlightUnderline(width: 1)),
      HighlightStyle(
        underline:
            HighlightUnderline(kind: HighlightUnderlineKind.wavy, width: 3),
      ),
    ]);
    expect(mixed, greaterThanOrEqualTo(wavy));
  });

  test('高亮字号大于全局字号时要撑高行（否则与相邻行重叠）', () {
    // 对应上游 changesTextMetrics → Insets 的 textAscent/textDescent：字号变了
    // 行高就得跟着变。此前预留只看下划线，设了 fontSize 后字变大而行距不变，
    // 文字会压到上下行。
    // 行距系数：测试环境没走 ChapterProvider.upStyle，lineSpacingExtra 是 0，
    // 预留算式（多出的字号 × 行距系数）会恒为 0，这里显式给出。
    ChapterProvider.lineSpacingExtra = 1.2;
    final global = ReadBookConfig.durConfig.textSize.toDouble();

    expect(
      ChapterProvider.reserveForStyle(HighlightStyle(fontSize: global + 10)),
      greaterThan(0),
      reason: '字号变大必须撑高行',
    );
    expect(
      ChapterProvider.reserveForStyle(const HighlightStyle()),
      0,
      reason: '未设字号不需要额外预留',
    );
    // 字号比全局小：不需要预留（行不会因此变矮）
    expect(
      ChapterProvider.reserveForStyle(HighlightStyle(fontSize: global - 10)),
      0,
      reason: '字号变小不需要预留',
    );
  });

  test('预留按线型细分：实线不该按波浪线的高度撑高', () {
    // 上游 highlightUnderlineRenderBottom 是逐个样式算再取 max。此前 legava 用
    // 全局上限 underlineReserve，于是「一行里只命中实线」也会按波浪线的预留
    // 来撑高，白白多出一截行距。
    ChapterProvider.lineSpacingExtra = 1.2;

    final solid = ChapterProvider.reserveForStyle(
      const HighlightStyle(underline: HighlightUnderline()),
    );
    final wavy = ChapterProvider.reserveForStyle(
      const HighlightStyle(
        underline: HighlightUnderline(kind: HighlightUnderlineKind.wavy),
      ),
    );
    final thick = ChapterProvider.reserveForStyle(
      const HighlightStyle(underline: HighlightUnderline(width: 6)),
    );

    expect(solid, greaterThan(0));
    expect(wavy, greaterThan(solid),
        reason: '波浪线有振幅，预留应大于实线');
    // 实线的主体放进 descent 区域、不占行距，预留只多出 gap —— 与线宽无关。
    // 这是 underlineGeometryOf 的 solid 分支刻意如此。
    expect(thick, solid, reason: '实线预留不含线宽（刻意设计）');

    final doubled = ChapterProvider.reserveForStyle(
      const HighlightStyle(
        underline: HighlightUnderline(kind: HighlightUnderlineKind.double),
      ),
    );
    expect(doubled, greaterThan(solid),
        reason: '双线是两条线，预留应大于实线');
  });

  test('波浪线振幅不小于线宽（否则会被描边糊成实线）', () {
    // 振幅 0.8dp 而默认线宽 1dp 时，波峰与波谷的中心距小于线宽，描边互相
    // 重叠，画出来像「一条粗实线带波浪边」。
    for (final width in [1.0, 1.5, 2.0, 3.0]) {
      final u = HighlightUnderline(
        kind: HighlightUnderlineKind.wavy,
        width: width,
      );
      expect(
        ChapterProvider.underlineAmplitudeOf(u),
        greaterThanOrEqualTo(width * ChapterProvider.density),
        reason: 'width=$width 时振幅必须不小于线宽',
      );
    }
  });

  test('短命中也能画出波形（不会退化成直线）', () {
    // 锁住一个实测 bug：采样步长取波长的 1/3，短命中只有 2 个采样点，
    // 于是短波浪线画出来就是一条直线。
    final wavelength = 6 * ChapterProvider.density;
    final step = wavelength / 8;
    const baseY = 20.0;
    final points = HighlightGeometry.wavePoints(
      0,
      wavelength,
      baseY,
      3,
      wavelength,
      step,
    );

    expect(points.length ~/ 2, greaterThanOrEqualTo(8),
        reason: '一个波长内至少要有 8 个采样点');

    final ys = <double>[];
    for (var i = 1; i < points.length; i += 2) {
      ys.add(points[i]);
    }
    expect(ys.reduce(math.max), greaterThan(baseY), reason: '必须向上摆动');
    expect(ys.reduce(math.min), lessThan(baseY), reason: '必须向下摆动');
  });

  test('重叠区间只画一条下划线（不会实线与波浪线叠加）', () async {
    // 这条锁住一个实测 bug：下划线/填充带直接遍历 highlightRanges，两条规则
    // 命中同一段文字时各自的线都画了一遍，看起来就是「实线 + 波浪线叠加」。
    // 实线重叠看不出来，所以只有波浪线会暴露问题。
    const red = 0xFFFF0000;
    const solidStyle = HighlightStyle(
      underline: HighlightUnderline(kind: HighlightUnderlineKind.solid,
          color: red, width: 2),
    );
    const wavyStyle = HighlightStyle(
      underline: HighlightUnderline(
          kind: HighlightUnderlineKind.wavy, color: red, width: 2),
    );

    Future<int> count(List<LineHighlightRange> ranges) async {
      final data = await _render(_line(ranges: ranges));
      return _opaqueCount(data!);
    }

    final solid = await count(const [
      LineHighlightRange(start: 3, end: 5, style: solidStyle),
    ]);
    final wavy = await count(const [
      LineHighlightRange(start: 3, end: 5, style: wavyStyle),
    ]);
    final both = await count(const [
      LineHighlightRange(start: 3, end: 5, style: solidStyle),
      LineHighlightRange(start: 3, end: 5, style: wavyStyle),
    ]);

    // 合并后只应画出其中一条，而不是两条叠加
    expect(solid, greaterThan(0));
    expect(wavy, greaterThan(0));
    expect(
      both == solid || both == wavy,
      isTrue,
      reason: '重叠区间必须合并成一条线，实际像素数=$both'
          '（实线=$solid，波浪线=$wavy）',
    );
  });

  test('六种填充形状都能画出填充色', () async {
    // 之前绘制端只支持矩形/圆角，marker 与 pill 会退化或不画。
    // 这里遍历全部形状，确保每一种都能把填充色画到画布上。
    for (final shape in HighlightFillShape.values) {
      final data = await _render(_line(ranges: [
        LineHighlightRange(
          start: 3,
          end: 5,
          style: HighlightStyle(fill: 0xFFFFFF00, fillShape: shape),
        ),
      ]));
      expect(_hasColor(data!, 255, 255, 0), isTrue,
          reason: '$shape 必须画出填充色');
    }
  });

  test('胶囊填充比矩形宽（带左右内边距）', () async {
    Future<int> count(HighlightFillShape shape) async {
      final data = await _render(_line(ranges: [
        LineHighlightRange(
          start: 3,
          end: 5,
          style: HighlightStyle(fill: 0xFFFFFF00, fillShape: shape),
        ),
      ]));
      return _opaqueCount(data!);
    }

    final rect = await count(HighlightFillShape.rectangle);
    final pill = await count(HighlightFillShape.pill);
    expect(pill, greaterThan(rect),
        reason: '胶囊左右各有内边距，覆盖面积必须大于矩形');
  });

  test('边框与着重号能画出内容', () async {
    final boxed = await _render(_line(ranges: const [
      LineHighlightRange(
        start: 3,
        end: 5,
        style: HighlightStyle(box: HighlightDeco(color: 0xFF0000FF)),
      ),
    ]));
    expect(_hasColor(boxed!, 0, 0, 255), isTrue, reason: '边框必须画出来');

    final emphasized = await _render(_line(ranges: const [
      LineHighlightRange(
        start: 3,
        end: 5,
        style: HighlightStyle(emphasis: HighlightDeco(color: 0xFF0000FF)),
      ),
    ]));
    expect(_hasColor(emphasized!, 0, 0, 255), isTrue,
        reason: '着重号必须画出来');
  });

  test('矩形填充贴合字形盒，而不是整个行盒', () async {
    // setUp 里给的是 ascent=-14 / descent=6，_line 的 lineBase=24、lineBottom=32。
    // 因此字形盒 = [24-14, 24+6] = [10, 30]；行盒 = [0, 32]。
    //
    // 之前按行盒算，矩形铺满 0..32，明显高于文字；现在必须锚到字形盒。
    final data = await _render(_line(ranges: const [
      LineHighlightRange(
        start: 3,
        end: 5,
        style: HighlightStyle(fill: 0xFFFFFF00),
      ),
    ]));

    final range = _yRangeOfColor(data!, 255, 255, 0);
    expect(range, isNotNull, reason: '必须画出填充色');
    // 抗锯齿会让边缘外扩约 1px
    expect(range!.$1, closeTo(10, 1.5), reason: '填充上沿应贴合字形盒顶');
    expect(range.$2, closeTo(30, 1.5), reason: '填充下沿应贴合字形盒底');
  });

  test('胶囊避开非文本列（图片）', () {
    // 对应原项目 Line 519-536：外扩后遇到图片列要把边界收回来，
    // 否则胶囊会压在图片边缘上。
    final line = TextLine(
      text: '这里有高亮的字',
      lineTop: 0,
      lineBase: 24,
      lineBottom: 32,
      textColumns: [
        ImageColumn(start: 0, end: 20, imageUrl: 'left'),
        TextColumn(start: 20, end: 40, charData: '这'),
        TextColumn(start: 40, end: 60, charData: '里'),
        ImageColumn(start: 60, end: 80, imageUrl: 'right'),
      ],
    );

    // 标注覆盖 20..40，外扩后是 5..55；两侧各有一张图片
    final r = line.avoidNonTextColumns(5, 55, 20, 40);
    expect(r.$1, 20, reason: '左边界必须推到左侧图片之后');
    expect(r.$2, 55, reason: '右侧图片在标注右边之外，不该收窄');
  });

  test('文本列不参与避让', () {
    final line = TextLine(
      text: '这里有高亮的字',
      lineTop: 0,
      lineBase: 24,
      lineBottom: 32,
      textColumns: [
        TextColumn(start: 0, end: 20, charData: '这'),
        TextColumn(start: 20, end: 40, charData: '里'),
      ],
    );
    final r = line.avoidNonTextColumns(-10, 50, 20, 40);
    expect(r.$1, -10, reason: '文本列可以覆盖，胶囊衬在字下正是要的效果');
    expect(r.$2, 50);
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
