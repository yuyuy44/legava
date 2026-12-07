// iOS 分享：UTI 注册 + inbox 临时副本清理
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('系统 UTI 已注册到文档类型', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    const required = [
      'public.plain-text',
      'public.json',
      'com.adobe.pdf',
      'org.idpf.epub-container',
      'public.truetype-ttf-font', // TTF 字体
      'public.opentype-font', // OTF 字体
      'public.html',
      'public.xml',
      'com.pkware.zip-archive',
    ];
    for (final uti in required) {
      expect(plist.contains('<string>$uti</string>'), isTrue, reason: uti);
    }
  });

  test('无系统 UTI 的类型仍用扩展名兜底', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    for (final ext in ['mobi', 'azw3', 'umd', 'fb2', 'ttf', 'otf', 'zip']) {
      expect(plist.contains('<string>$ext</string>'), isTrue, reason: ext);
    }
  });

  test('声明支持原地打开，避免 Files App 拖入走协调复制崩溃', () {
    final plist = File('ios/Runner/Info.plist').readAsStringSync();
    final start = plist.indexOf('<key>LSSupportsOpeningDocumentsInPlace</key>');
    expect(start, greaterThanOrEqualTo(0));
    expect(
      plist.substring(start, start + 120).contains('<true/>'),
      isTrue,
    );
  });

  test('接收窗口按 temp 标记清理临时副本', () {
    final src = File('lib/ui/association/shared_files_activity.dart')
        .readAsStringSync();
    expect(src.contains('cleanupOnExit'), isTrue);
    expect(src.contains('if (widget.cleanupOnExit)'), isTrue);
    expect(src.contains('_deleteTempFile(uri)'), isTrue);
  });
}
