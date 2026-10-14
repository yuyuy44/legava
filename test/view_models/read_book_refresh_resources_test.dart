import 'package:flutter_test/flutter_test.dart';

import 'package:legava/view_models/read_book.dart';

/// 对应上游 ReadBookViewModel.refreshResources 的范围计算：
/// before = max(1, min(5, preDownloadNum))，after = max(1, preDownloadNum)，
/// 索引区间裁剪到 [0, chapterCount-1]，处理顺序由近及远。
void main() {
  group('computeResourceRefreshIndexes', () {
    test('默认取当前章前后各若干章（preDownloadNum=10）', () {
      final indexes = computeResourceRefreshIndexes(
        current: 20,
        chapterCount: 100,
        preDownloadNum: 10,
      );
      // before=5（5 封顶），after=10
      expect(indexes.length, 16);
      // 由近及远：当前章最先，最远的 30（after 更大）在末尾
      expect(indexes.first, 20);
      expect(indexes.last, 30);
      expect(indexes.contains(15), isTrue);
    });

    test('处理顺序由近及远：当前章最先', () {
      final indexes = computeResourceRefreshIndexes(
        current: 10,
        chapterCount: 100,
        preDownloadNum: 2,
      );
      // before = min(5, 2) = 2，after = 2
      expect(indexes.first, 10);
      expect(indexes, [10, 9, 11, 8, 12]);
    });

    test('includePreloaded=false 只取当前章', () {
      final indexes = computeResourceRefreshIndexes(
        current: 30,
        chapterCount: 100,
        preDownloadNum: 10,
        includePreloaded: false,
      );
      expect(indexes, [30]);
    });

    test('越界裁剪到首尾章', () {
      final head = computeResourceRefreshIndexes(
        current: 0,
        chapterCount: 100,
        preDownloadNum: 10,
      );
      expect(head.first, 0);
      expect(head.last, 10); // before 被裁剪到 0，只有 after=10

      final tail = computeResourceRefreshIndexes(
        current: 99,
        chapterCount: 100,
        preDownloadNum: 10,
      );
      expect(tail.first, 99);
      expect(tail.last, 94); // after 被裁剪到 99，只有 before=5
    });

    test('章节数为 0 时返回空', () {
      expect(
        computeResourceRefreshIndexes(
          current: 0,
          chapterCount: 0,
          preDownloadNum: 10,
        ),
        isEmpty,
      );
    });

    test('区间始终包含当前章', () {
      for (final current in [0, 1, 7, 50, 99]) {
        final indexes = computeResourceRefreshIndexes(
          current: current,
          chapterCount: 100,
          preDownloadNum: 5,
        );
        expect(indexes, contains(current));
      }
    });
  });
}
