import 'package:json_annotation/json_annotation.dart';
import '../../utils/json_utils.dart';

part 'search_keyword.g.dart';

/// 搜索关键词实体类 - 对应原 Android 项目的 SearchKeyword.kt
@JsonSerializable()
class SearchKeyword {
  // 搜索关键词（主键）
  @JsonKey(name: 'word', defaultValue: '')
  String word;

  // 使用次数
  @JsonKey(name: 'usage', defaultValue: 1)
  int usage;

  // 最后一次使用时间
  @JsonKey(name: 'last_use_time', defaultValue: 0)
  int lastUseTime;

  SearchKeyword({
    this.word = '',
    this.usage = 1,
    int? lastUseTime,
  }) : lastUseTime = lastUseTime ?? DateTime.now().millisecondsSinceEpoch;

  factory SearchKeyword.fromJson(Map<String, dynamic> json) =>
      _$SearchKeywordFromJson(JsonUtils.camelToSnakeKeys(json));
  
  Map<String, dynamic> toJson() => _$SearchKeywordToJson(this);

  /// 增加使用次数
  void incrementUsage() {
    usage++;
    lastUseTime = DateTime.now().millisecondsSinceEpoch;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchKeyword && other.word == word;
  }

  @override
  int get hashCode => word.hashCode;

  SearchKeyword copyWith({
    String? word,
    int? usage,
    int? lastUseTime,
  }) {
    return SearchKeyword(
      word: word ?? this.word,
      usage: usage ?? this.usage,
      lastUseTime: lastUseTime ?? this.lastUseTime,
    );
  }
}
