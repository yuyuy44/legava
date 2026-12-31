/// 文本相似度计算与 64-bit FNV-1a SimHash（对应上游 TextSimilarity.kt）
///
/// 纯 Dart 实现，无平台依赖：字数比初筛 + 3-gram Jaccard / Containment
/// 加权评分（0.6 * Jaccard + 0.4 * Containment）+ 64 位 SimHash 指纹。
library;

enum SimilarityFilterStatus {
  passed,
  bookNotFound,
  chapterNotFound,
  lengthMismatch,
  lowSimilarity,
  networkOrError,
  unsupportedNoSearch;

  bool get isContentMismatch =>
      this == SimilarityFilterStatus.bookNotFound ||
      this == SimilarityFilterStatus.chapterNotFound ||
      this == SimilarityFilterStatus.lengthMismatch ||
      this == SimilarityFilterStatus.lowSimilarity;
}

class SimilarityEvaluation {
  final SimilarityFilterStatus status;
  final double similarity;
  final double jaccard;
  final double containment;
  final double lengthRatio;
  final int candidateCleanLength;
  final int benchmarkCleanLength;
  final int? contentFingerprint;

  const SimilarityEvaluation({
    required this.status,
    required this.similarity,
    required this.jaccard,
    required this.containment,
    required this.lengthRatio,
    required this.candidateCleanLength,
    required this.benchmarkCleanLength,
    required this.contentFingerprint,
  });
}

class TextSimilarity {
  TextSimilarity._();

  static const int fnv1a64OffsetBasis = 0xcbf29ce484222325;
  static const int fnv1a64Prime = 0x100000001b3;
  static const double defaultMinLengthRatio = 0.50;
  static const double defaultMaxLengthRatio = 2.00;
  static const double defaultMinSimilarity = 0.65;
  static const int defaultSimHashMaxHammingDistance = 3;

  /// FNV-1a 64-bit（Dart int 为 64 位有符号，位运算语义一致）
  static int fnv1a64(String s) {
    var hash = fnv1a64OffsetBasis;
    for (final unit in s.codeUnits) {
      hash ^= unit;
      hash = (hash * fnv1a64Prime) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash;
  }

  /// 3-gram hash 集合（短文本退化为整串）
  static Set<int> buildShingleHashes(String cleanText) {
    if (cleanText.isEmpty) return const {};
    final result = <int>{};
    if (cleanText.length < 3) {
      result.add(fnv1a64(cleanText));
      return result;
    }
    for (var i = 0; i <= cleanText.length - 3; i++) {
      result.add(fnv1a64(cleanText.substring(i, i + 3)));
    }
    return result;
  }

  static int computeSimHash64FromHashes(Set<int> hashes) {
    if (hashes.isEmpty) return 0;
    final weights = List<int>.filled(64, 0);
    for (final hash in hashes) {
      for (var bit = 0; bit < 64; bit++) {
        if (((hash >> bit) & 1) != 0) {
          weights[bit]++;
        } else {
          weights[bit]--;
        }
      }
    }
    var fingerprint = 0;
    for (var bit = 0; bit < 64; bit++) {
      if (weights[bit] > 0) fingerprint |= (1 << bit);
    }
    return fingerprint;
  }

  static int computeSimHash64(String cleanText) =>
      computeSimHash64FromHashes(buildShingleHashes(cleanText));

  static int hammingDistance(int a, int b) =>
      _bitCount((a ^ b) & 0xFFFFFFFFFFFFFFFF);

  static int _bitCount(int value) {
    var v = value & 0xFFFFFFFFFFFFFFFF;
    var count = 0;
    while (v != 0) {
      v &= v - 1;
      count++;
    }
    return count;
  }

  static SimilarityEvaluation evaluate(
    String benchmarkCleanText,
    String candidateCleanText, {
    double minLengthRatio = defaultMinLengthRatio,
    double maxLengthRatio = defaultMaxLengthRatio,
    double minSimilarity = defaultMinSimilarity,
  }) {
    final benchLen = benchmarkCleanText.length;
    final candLen = candidateCleanText.length;
    SimilarityEvaluation fail(SimilarityFilterStatus status, double ratio) =>
        SimilarityEvaluation(
          status: status,
          similarity: 0,
          jaccard: 0,
          containment: 0,
          lengthRatio: ratio,
          candidateCleanLength: candLen,
          benchmarkCleanLength: benchLen,
          contentFingerprint: null,
        );
    if (benchLen == 0 || candLen == 0) {
      return fail(SimilarityFilterStatus.lengthMismatch, 0);
    }
    final ratio = candLen / benchLen;
    if (ratio < minLengthRatio || ratio > maxLengthRatio) {
      return fail(SimilarityFilterStatus.lengthMismatch, ratio);
    }
    final benchShingles = buildShingleHashes(benchmarkCleanText);
    final candShingles = buildShingleHashes(candidateCleanText);
    final smaller = benchShingles.length <= candShingles.length
        ? benchShingles
        : candShingles;
    final larger = identical(smaller, benchShingles)
        ? candShingles
        : benchShingles;
    var intersection = 0;
    for (final hash in smaller) {
      if (larger.contains(hash)) intersection++;
    }
    final union = benchShingles.length + candShingles.length - intersection;
    final jaccard = union > 0 ? intersection / union : 0.0;
    final minSize = benchShingles.length < candShingles.length
        ? benchShingles.length
        : candShingles.length;
    final containment = minSize > 0 ? intersection / minSize : 0.0;
    final score = 0.6 * jaccard + 0.4 * containment;
    return SimilarityEvaluation(
      status: score >= minSimilarity
          ? SimilarityFilterStatus.passed
          : SimilarityFilterStatus.lowSimilarity,
      similarity: score,
      jaccard: jaccard,
      containment: containment,
      lengthRatio: ratio,
      candidateCleanLength: candLen,
      benchmarkCleanLength: benchLen,
      contentFingerprint: computeSimHash64FromHashes(candShingles),
    );
  }
}
