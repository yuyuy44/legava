import 'palm_doc_header.dart';
import 'mobi_header.dart';
import 'kf8_header.dart';

/// MOBI条目头部集合
///
/// 对应原项目: lib/mobi/entities/MobiEntryHeaders.kt
///
/// 聚合所有MOBI文件的头部信息
class MobiEntryHeaders {
  /// PalmDoc头部
  final PalmDocHeader palmdoc;

  /// MOBI头部
  final MobiHeader mobi;

  /// EXTH扩展头（键值对映射）
  final Map<String, dynamic> exth;

  /// KF8头部（可选，仅KF8格式有）
  final KF8Header? kf8;

  const MobiEntryHeaders({
    required this.palmdoc,
    required this.mobi,
    required this.exth,
    this.kf8,
  });

  @override
  String toString() {
    return 'MobiEntryHeaders(mobi: $mobi, kf8: ${kf8 != null ? "present" : "null"})';
  }
}
