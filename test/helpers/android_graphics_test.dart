import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:legava/data/entities/book_source.dart';
import 'package:legava/models/analyze_rule/analyze_rule_tool.dart';

import 'test_setup.dart'; // setupDllPath

AnalyzeRule _rule() {
  final source = BookSource();
  source.bookSourceUrl = 'https://example.com';
  final rule = AnalyzeRule(source: source);
  rule
      .setContent('<html><body>doc</body></html>')
      .setBaseUrl('https://example.com');
  return rule;
}

Future<String> _js(String code) => _rule().getStringAsync('<js>$code</js>');

void main() {
  setUpAll(setupDllPath);

  test('BitmapFactory / Bitmap / Canvas / compress 全链路', () async {
    // 用 image 包生成一张 8x8 的纯色 PNG 作为输入
    final source = img.Image(width: 8, height: 8);
    final pngBytes = img.encodePng(source);
    final literal = pngBytes.join(',');

    final out = await _js('''
      var Magua = new JavaImporter();
      Magua.importPackage(Packages.android.graphics, Packages.java.io);
      var outObj, err = '';
      try {
      with (Magua) {
        var raw = [$literal];
        var bmp = BitmapFactory.decodeByteArray(raw, 0, raw.length);
        var w = bmp.getWidth(), h = bmp.getHeight();
        var rebuilt = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888);
        var canvas = new Canvas(rebuilt);
        canvas.drawBitmap(
          Bitmap.createBitmap(bmp, 0, 0, w, h), 0, 0, null);
        var stream = new ByteArrayOutputStream();
        rebuilt.compress(Bitmap.CompressFormat.PNG, 100, stream);
        var bytes = stream.toByteArray();
        outObj = {
          width: w,
          height: h,
          size: bytes.length,
          signature: bytes.slice(0, 4).join(',')
        };
      }
      } catch (e) { err = String(e) + ' | ' + String(e && e.stack || ''); }
      JSON.stringify(outObj || {err: err});
    ''');
    expect(out, contains('"width":8'));
    expect(out, contains('"height":8'));
    // PNG 签名 137,80,78,71
    expect(out, contains('137,80,78,71'));
  });
}
