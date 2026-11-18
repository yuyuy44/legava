import 'package:json_annotation/json_annotation.dart';
import '../app_database.dart';
import '../../utils/json_utils.dart';
import '../../constants/app_pattern.dart'; // AppPattern.splitGroupRegex
import '../../utils/java_hash_set.dart'; // javaHashSetOrder（对齐 toHashSet 顺序）
import '../../utils/string_extensions.dart'; // splitNotBlankByRegex
import 'book_source.dart';

part 'book_source_part.g.dart';

/// 书源部分信息实体类 - 对应原 Android 项目的 BookSourcePart.kt
///
/// 这是一个数据库视图，只包含书源的部分字段，用于列表展示和快速查询
@JsonSerializable()
class BookSourcePart {
  // 地址，包括 http/https
  @JsonKey(name: 'book_source_url', defaultValue: '')
  String bookSourceUrl;

  // 名称
  @JsonKey(name: 'book_source_name', defaultValue: '')
  String bookSourceName;

  // 分组
  @JsonKey(name: 'book_source_group')
  String? bookSourceGroup;

  // 手动排序编号
  @JsonKey(name: 'custom_order', defaultValue: 0)
  int customOrder;

  // 是否启用
  @JsonKey(name: 'enabled', defaultValue: true)
  bool enabled;

  // 启用发现
  @JsonKey(name: 'enabled_explore', defaultValue: true)
  bool enabledExplore;

  // 是否有登录地址
  @JsonKey(name: 'has_login_url', defaultValue: false)
  bool hasLoginUrl;

  // 最后更新时间，用于排序
  @JsonKey(name: 'last_update_time', defaultValue: 0)
  int lastUpdateTime;

  // 响应时间，用于排序
  @JsonKey(name: 'respond_time', defaultValue: 180000)
  int respondTime;

  // 智能排序的权重
  @JsonKey(name: 'weight', defaultValue: 0)
  int weight;

  // 是否有发现url
  @JsonKey(name: 'has_explore_url', defaultValue: false)
  bool hasExploreUrl;

  // 是否为纯 JS 单文件源（mainJs 非空，对应原项目 `hasJs`）
  // 仅为展示用派生字段：由 DAO 的 SQL 以 `mainJs 非空` 计算得出
  @JsonKey(name: 'has_js', defaultValue: false)
  bool hasJs;

  // ===== 校验状态（对应上游 DatabaseView book_sources_part 的 JOIN 列）=====

  @JsonKey(name: 'event_listener', defaultValue: false)
  bool eventListener;
  @JsonKey(name: 'book_source_type', defaultValue: 0)
  int bookSourceType;
  @JsonKey(name: 'check_status', defaultValue: 'NEEDS_CHECK')
  String checkStatus;
  @JsonKey(name: 'check_revision', defaultValue: '')
  String checkRevision;
  @JsonKey(name: 'source_revision', defaultValue: '')
  String sourceRevision;
  @JsonKey(name: 'checked_at', defaultValue: 0)
  int checkedAt;
  @JsonKey(name: 'check_detail', defaultValue: '')
  String checkDetail;

  BookSourcePart({
    this.bookSourceUrl = '',
    this.bookSourceName = '',
    this.bookSourceGroup,
    this.customOrder = 0,
    this.enabled = true,
    this.enabledExplore = true,
    this.hasLoginUrl = false,
    this.lastUpdateTime = 0,
    this.respondTime = 180000,
    this.weight = 0,
    this.hasExploreUrl = false,
    this.hasJs = false,
    this.eventListener = false,
    this.bookSourceType = 0,
    this.checkStatus = 'NEEDS_CHECK',
    this.checkRevision = '',
    this.sourceRevision = '',
    this.checkedAt = 0,
    this.checkDetail = '',
  });

  factory BookSourcePart.fromJson(Map<String, dynamic> json) =>
      _$BookSourcePartFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$BookSourcePartToJson(this);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is BookSourcePart && other.bookSourceUrl == bookSourceUrl;
  }

  @override
  int get hashCode => bookSourceUrl.hashCode;

  /// 获取显示的名称和分组
  String getDisPlayNameGroup() {
    if (bookSourceGroup == null || bookSourceGroup!.isEmpty) {
      return bookSourceName;
    }
    return '$bookSourceName ($bookSourceGroup)';
  }

  /// 添加分组（对应原项目 `BookSourcePart.kt:62-68`）
  ///
  /// 原项目是 `splitNotBlank(splitGroupRegex).toHashSet()` 后 `addAll` 再
  /// `TextUtils.join(",", it)`。改前有三处偏差：分隔符写成了 `,`
  /// （原项目是 `[,;，；]`）、没 trim、`toSet()` 得到插入序而非 HashSet 桶序。
  void addGroup(String groups) {
    final current = bookSourceGroup;
    if (current != null) {
      final parts = current.splitNotBlankByRegex(AppPattern.splitGroupRegex);
      // 与 BookSource.addGroup 同：先对「原分组」toHashSet()（容量按它的长度），
      // 再 addAll 新分组。
      final set = JavaHashSet(javaMapCapacity(parts.length));
      set.addAll(parts);
      set.addAll(groups.splitNotBlankByRegex(AppPattern.splitGroupRegex));
      bookSourceGroup = set.toList().join(',');
    }
    if (bookSourceGroup == null || bookSourceGroup!.isEmpty) {
      bookSourceGroup = groups;
    }
  }

  /// 移除分组（对应原项目 `BookSourcePart.kt:70-75`）
  void removeGroup(String groups) {
    final current = bookSourceGroup;
    if (current != null) {
      final remaining = javaHashSetOrder(
        current.splitNotBlankByRegex(AppPattern.splitGroupRegex),
      );
      final removeGroups =
          groups.splitNotBlankByRegex(AppPattern.splitGroupRegex).toSet();
      bookSourceGroup =
          remaining.where((g) => !removeGroups.contains(g)).join(',');
    }
  }

  /// 复制并修改
  BookSourcePart copyWith({
    String? bookSourceUrl,
    String? bookSourceName,
    String? bookSourceGroup,
    int? customOrder,
    bool? enabled,
    bool? enabledExplore,
    bool? hasLoginUrl,
    int? lastUpdateTime,
    int? respondTime,
    int? weight,
    bool? hasExploreUrl,
  }) {
    return BookSourcePart(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceGroup: bookSourceGroup ?? this.bookSourceGroup,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      hasLoginUrl: hasLoginUrl ?? this.hasLoginUrl,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      respondTime: respondTime ?? this.respondTime,
      weight: weight ?? this.weight,
      hasExploreUrl: hasExploreUrl ?? this.hasExploreUrl,
    );
  }

  /// 获取完整的 BookSource 对象
  ///
  /// 对应原项目: BookSourcePart.getBookSource() L58-60
  Future<BookSource?> getBookSource() async {
    return await appDb.bookSourceDao.getBookSource(bookSourceUrl);
  }
}
