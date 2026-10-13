import 'package:flutter_test/flutter_test.dart';
import 'package:legava/view_models/read/page/entities/column/text_column.dart';
import 'package:legava/view_models/read/page/entities/text_line.dart';
import 'package:legava/view_models/read/page/entities/text_page.dart';

void main() {
  TextPage pageOf(String text) {
    final page = TextPage();
    final line = TextLine(
      text: text,
      chapterPosition: 0,
      textColumns: [
        for (var i = 0; i < text.length; i++)
          TextColumn(
            start: i * 10.0,
            end: (i + 1) * 10.0,
            charData: text[i],
          ),
      ],
    );
    page.addLine(line);
    return page;
  }

  test('选中单个字：含式终点 +1 后长度为 1', () {
    // selectEnd.columnIndex 是被选中字符**自身**的下标（含式），
    // 直接拿它当终点会得到 start == end，被判成空选区 → 单字划不了。
    final page = pageOf('abc');
    const column = 1; // 选中 'b'
    final start = page.getPosByLineColumn(0, column);
    final end = page.getPosByLineColumn(0, column + 1);
    expect(end - start, 1);
    expect(end > start, isTrue, reason: '单字选区必须能产生非空区间');
  });

  test('选中多字：含式终点 +1 后长度等于字数', () {
    final page = pageOf('abcdef');
    final start = page.getPosByLineColumn(0, 1);
    final end = page.getPosByLineColumn(0, 4 + 1); // 含式终点是 4
    expect(end - start, 4, reason: 'b..e 共 4 个字，不能少算一个');
  });

  test('终点位于行尾时 +1 不越界', () {
    final page = pageOf('abc');
    final end = page.getPosByLineColumn(0, 2 + 1); // 最后一个字之后
    expect(end, 3, reason: '越界的 columnIndex 应取到行尾');
  });
}
