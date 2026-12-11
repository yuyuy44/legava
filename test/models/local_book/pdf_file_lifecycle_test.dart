import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PDF 文档切书与阅读页退出时释放，JPEG 编码在 isolate', () {
    final pdf = File('lib/models/local_book/pdf_file.dart').readAsStringSync();
    expect(pdf.contains("import 'dart:isolate';"), isTrue);
    expect(pdf.contains('Isolate.run('), isTrue);
    expect(pdf.contains('img.encodeJpg'), isTrue);
    expect(pdf.contains('_pFile?._closePdf();'), isTrue);
    expect(pdf.contains('Future<Uint8List> _encodeJpeg('), isTrue);
    expect(
      pdf.contains('Uint8List.fromList(img.encodeJpg(image, quality: 90))'),
      isTrue,
    );

    final readBook = File('lib/view_models/read_book.dart').readAsStringSync();
    expect(readBook.contains('PdfFile.clearCache();'), isTrue);
  });
}
