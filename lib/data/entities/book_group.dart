import 'package:json_annotation/json_annotation.dart';
import 'package:legava/utils/app_i18n.dart';

import '../../utils/json_utils.dart';

part 'book_group.g.dart';

/// 书籍分组实体类 - 对应原 Android 项目的 BookGroup.kt
@JsonSerializable()
class BookGroup {
  // 分组ID（主键）
  @JsonKey(name: 'group_id', defaultValue: 1)
  int groupId;

  // 分组名称
  @JsonKey(name: 'group_name', defaultValue: '')
  String groupName;

  // 封面
  @JsonKey(name: 'cover')
  String? cover;

  // 排序
  @JsonKey(name: 'order', defaultValue: 0)
  int order;

  // 是否启用刷新
  @JsonKey(name: 'enable_refresh', defaultValue: true)
  bool enableRefresh;

  // 是否显示
  @JsonKey(name: 'show', defaultValue: true)
  bool show;

  // 书籍排序方式（-1表示使用全局设置）
  @JsonKey(name: 'book_sort', defaultValue: -1)
  int bookSort;

  /// 只更新已读（对应上游 onlyUpdateRead）
  ///
  /// 上游仅持久化该字段，更新逻辑实际用的是全局开关
  /// （AppConfig.onlyUpdateRead）；这里保持同样的存储语义。
  @JsonKey(name: 'only_update_read', defaultValue: false)
  bool onlyUpdateRead;

  // 特殊分组ID常量
  static const int idRoot = -100;
  static const int idAll = -1;
  static const int idLocal = -2;
  static const int idAudio = -3;
  static const int idNetNone = -4;
  static const int idLocalNone = -5;

  /// 视频分组（上游 BookGroup.IdVideo = -6）
  static const int idVideo = -6;
  static const int idError = -11;
  static const int idImporting = -12;
  static const int idImportFailed = -13;

  BookGroup({
    this.groupId = 1,
    this.groupName = '',
    this.cover,
    this.order = 0,
    this.enableRefresh = true,
    this.show = true,
    this.bookSort = -1,
    this.onlyUpdateRead = false,
  });

  factory BookGroup.fromJson(Map<String, dynamic> json) =>
      _$BookGroupFromJson(JsonUtils.camelToSnakeKeys(json));

  Map<String, dynamic> toJson() => _$BookGroupToJson(this);

  /// 获取真实的书籍排序方式
  int getRealBookSort(int defaultSort) {
    if (bookSort < 0) {
      return defaultSort;
    }
    return bookSort;
  }

  /// 判断是否为特殊分组
  bool isSpecialGroup() {
    return groupId < 0;
  }

  /// 获取分组显示名称（对应原项目 getPageTitle 使用 groupName）
  /// Tab 标签栏直接显示 groupName
  String getDisplayName() {
    return groupName;
  }

  /// 获取管理界面显示名称（对应原项目 getManageName）
  /// 管理对话框中显示带后缀的名称，如 "全部(全部)"
  String getManageName() {
    switch (groupId) {
      case idAll:
        return '$groupName(${AppI18n.t('all')})';
      case idAudio:
        return '$groupName(${AppI18n.t('audio')})';
      case idLocal:
        return '$groupName(${AppI18n.t('local')})';
      case idNetNone:
        return '$groupName(${AppI18n.t('net_no_group')})';
      case idLocalNone:
        return '$groupName(${AppI18n.t('local_no_group')})';
      case idVideo:
        return '$groupName(${AppI18n.t('video_type')})';
      case idError:
        return '$groupName(${AppI18n.t('update_book_fail')})';
      default:
        return groupName;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! BookGroup) return false;

    return other.groupId == groupId &&
        other.groupName == groupName &&
        other.cover == cover &&
        other.order == order &&
        other.enableRefresh == enableRefresh &&
        other.show == show &&
        other.bookSort == bookSort &&
        other.onlyUpdateRead == onlyUpdateRead;
  }

  @override
  int get hashCode {
    return groupId.hashCode;
  }

  BookGroup copyWith({
    int? groupId,
    String? groupName,
    String? cover,
    int? order,
    bool? enableRefresh,
    bool? show,
    int? bookSort,
    bool? onlyUpdateRead,
  }) {
    return BookGroup(
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      cover: cover ?? this.cover,
      order: order ?? this.order,
      enableRefresh: enableRefresh ?? this.enableRefresh,
      show: show ?? this.show,
      bookSort: bookSort ?? this.bookSort,
      onlyUpdateRead: onlyUpdateRead ?? this.onlyUpdateRead,
    );
  }
}
