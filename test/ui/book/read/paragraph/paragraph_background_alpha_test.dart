import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 段落阅读背景透明度（上游 #1445 修复：背景 drawable 应用 bgAlpha）
void main() {
  String read(String path) => File(path).readAsStringSync();

  test('背景装饰读取 bgAlpha 并只作用到图片层', () {
    final source = read(
      'lib/ui/book/read/paragraph/paragraph_read_view.dart',
    );
    final start = source.indexOf('BoxDecoration _backgroundDecoration(');
    expect(start, greaterThan(0));
    final body = source.substring(start, start + 1700);
    expect(body.contains('config.bgAlpha'), isTrue);
    // 底色 bgMeanColor 保持不透明，alpha 只加在图片层
    expect(body.contains('Color.fromRGBO(0, 0, 0, alpha)'), isTrue);
    expect(body.contains('BlendMode.dstIn'), isTrue);
    final imageCount = 'colorFilter: alphaFilter'.allMatches(body).length;
    expect(imageCount, 3, reason: 'asset/file/network 三种背景都要应用 alpha');
    // 合成顺序：不透明底色在下，带 alpha 的 image 在上
    expect(body.contains('BoxDecoration(color: baseColor, image: image)'), isTrue);
  });

  test('构建时每次用当前配置重建背景（尺寸/配置变化可同步）', () {
    final source = read(
      'lib/ui/book/read/paragraph/paragraph_read_view.dart',
    );
    final build = source.indexOf('Widget build(BuildContext context)');
    final body = source.substring(build, build + 700);
    expect(body.contains('_backgroundDecoration(screenWidth)'), isTrue);
    expect(body.contains('MediaQuery.sizeOf(context).width'), isTrue);
  });
}
