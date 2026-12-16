import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/highlight/highlight_geometry.dart';
import 'package:legava/helpers/highlight/highlight_style.dart';

void main() {
  group('fillBand', () {
    test('矩形铺满整行', () {
      final band = HighlightGeometry.fillBand(
        20,
        16,
        30,
        HighlightFillShape.rectangle,
        1,
      );
      expect(band.top, 0);
      expect(band.bottom, 30);
    });

    test('马克笔只铺字身', () {
      final band = HighlightGeometry.fillBand(
        20,
        16,
        30,
        HighlightFillShape.marker,
        1,
      );
      expect(band.top, closeTo(20 - 14.4 - 2, 0.001));
      expect(band.bottom, closeTo(20 + 2.56 + 2, 0.001));
    });

    test('底衬只在基线下方', () {
      final band = HighlightGeometry.fillBand(
        20,
        16,
        30,
        HighlightFillShape.baseline,
        1,
      );
      expect(band.top, 21);
      expect(band.bottom, 25);
    });

    test('结果被收敛到行高内', () {
      // baseline 远大于 height，上下边界都要被截断
      final band = HighlightGeometry.fillBand(
        100,
        16,
        30,
        HighlightFillShape.marker,
        1,
      );
      expect(band.top, lessThanOrEqualTo(30));
      expect(band.bottom, lessThanOrEqualTo(30));
      expect(band.top, greaterThanOrEqualTo(0));
      expect(band.bottom, greaterThanOrEqualTo(band.top));
    });
  });

  group('pillClearance', () {
    test('字形居中时保留半径并留 0.01 像素余量', () {
      final c = HighlightGeometry.pillClearance(8, 8, 12, 0, 20, 1);
      expect(c, greaterThan(0));
      expect(c, lessThanOrEqualTo(9.01));
    });

    test('字形贴边时需要更小半径仍能包住墨迹', () {
      final centered = HighlightGeometry.pillClearance(8, 8, 12, 0, 20, 1);
      final edge = HighlightGeometry.pillClearance(8, 1, 19, 0, 20, 1);
      expect(edge, lessThanOrEqualTo(centered));
      expect(edge, greaterThanOrEqualTo(0));
    });
  });

  group('pillRadiusX', () {
    test('墨迹贴边时无圆角空间', () {
      expect(
        HighlightGeometry.pillRadiusX(10, 1, 5, 15, 0, 20, 2),
        0,
        reason: 'clearance <= border',
      );
    });

    test('填充带太薄时无圆角空间', () {
      // radiusY = (bottom - top) / 2 - border = 1 - 1 = 0，不足以放圆角
      expect(HighlightGeometry.pillRadiusX(10, 5, 0, 2, 0, 2, 1), 0);
    });

    test('字形居中时取期望半径', () {
      // inkTop/inkBottom 关于中心对称 → vertical 相对小
      final r = HighlightGeometry.pillRadiusX(8, 6, 8, 12, 0, 20, 1);
      expect(r, greaterThan(0));
      expect(r, lessThanOrEqualTo(8));
    });

    test('结果非负', () {
      final r = HighlightGeometry.pillRadiusX(5, 3, 0, 20, 0, 20, 1);
      expect(r, greaterThanOrEqualTo(0));
    });
  });

  group('strikeY', () {
    test('取 ascent 与 descent 中点', () {
      expect(HighlightGeometry.strikeY(20, -12, 4), closeTo(20 - 4, 0.001));
    });
  });

  group('underlineRenderBottom', () {
    test('实线按半宽', () {
      expect(
        HighlightGeometry.underlineRenderBottom(
          20,
          2,
          4,
          HighlightUnderlineKind.solid,
        ),
        24,
      );
    });

    test('波浪按 1.5 倍振幅', () {
      expect(
        HighlightGeometry.underlineRenderBottom(
          20,
          2,
          4,
          HighlightUnderlineKind.wavy,
        ),
        28,
      );
    });

    test('双线留出两条间距', () {
      expect(
        HighlightGeometry.underlineRenderBottom(
          20,
          2,
          4,
          HighlightUnderlineKind.double,
        ),
        27,
      );
    });

    test('负的粗细与距离按 0 处理', () {
      expect(
        HighlightGeometry.underlineRenderBottom(
          20,
          -5,
          -1,
          HighlightUnderlineKind.solid,
        ),
        20,
      );
    });
  });

  group('glyphTop / glyphBottom', () {
    test('超出行高会被截断', () {
      expect(HighlightGeometry.glyphTop(-100, -12, 30), 0);
      expect(HighlightGeometry.glyphBottom(100, 4, 30), 30);
    });

    test('正常情况返回基线加减度量', () {
      expect(HighlightGeometry.glyphTop(20, -12, 30), 8);
      expect(HighlightGeometry.glyphBottom(20, 4, 30), 24);
    });
  });

  group('wavePoints', () {
    test('返回成对的 x,y', () {
      final pts = HighlightGeometry.wavePoints(0, 10, 5, 2, 10, 2);
      expect(pts.length.isEven, isTrue);
      expect(pts.length, greaterThan(0));
    });

    test('起点与终点落在给定范围内', () {
      final pts = HighlightGeometry.wavePoints(0, 10, 5, 2, 10, 1);
      expect(pts.first, 0);
      expect(pts[pts.length - 2], 10);
    });

    test('y 围绕 baseY 上下摆动', () {
      final pts = HighlightGeometry.wavePoints(0, 40, 10, 3, 10, 1);
      double minY = double.infinity;
      double maxY = -double.infinity;
      for (var i = 1; i < pts.length; i += 2) {
        minY = math.min(minY, pts[i]);
        maxY = math.max(maxY, pts[i]);
      }
      expect(minY, lessThan(10));
      expect(maxY, greaterThan(10));
    });

    test('非法参数返回空', () {
      expect(HighlightGeometry.wavePoints(10, 0, 5, 2, 10, 1), isEmpty);
      expect(HighlightGeometry.wavePoints(0, 10, 5, 2, 0, 1), isEmpty);
      expect(HighlightGeometry.wavePoints(0, 10, 5, 2, 10, 0), isEmpty);
    });
  });
}
