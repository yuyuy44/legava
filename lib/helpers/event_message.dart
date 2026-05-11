/// 事件消息类 - 对应原 Android 项目的 help/EventMessage.kt
///
/// 用于在应用内传递事件消息，支持：
/// - 通过 what（整数类型）标识消息类型
/// - 通过 tag（字符串标签）标识消息来源
/// - 携带任意对象（obj）
/// - 判断消息来源（isFrom / maybeFrom）
///
/// **使用场景**：
/// - 模块间通信
/// - 事件总线模式
/// - 异步任务结果传递
library;

/// 事件消息类
class EventMessage {
  /// 消息类型标识（整数）
  int? what;

  /// 消息标签（字符串）
  String? tag;

  /// 消息携带的对象
  dynamic obj;

  /// 默认构造函数
  EventMessage();

  /// 工厂构造函数：通过 tag 创建
  ///
  /// 对应原项目: EventMessage.obtain(tag: String) L22-26
  factory EventMessage.fromTag(String tag) {
    final message = EventMessage();
    message.tag = tag;
    return message;
  }

  /// 工厂构造函数：通过 what 创建
  ///
  /// 对应原项目: EventMessage.obtain(what: Int) L28-32
  factory EventMessage.fromWhat(int what) {
    final message = EventMessage();
    message.what = what;
    return message;
  }

  /// 工厂构造函数：通过 what 和 obj 创建
  ///
  /// 对应原项目: EventMessage.obtain(what: Int, obj: Any) L34-39
  factory EventMessage.fromWhatAndObj(int what, dynamic obj) {
    final message = EventMessage();
    message.what = what;
    message.obj = obj;
    return message;
  }

  /// 工厂构造函数：通过 tag 和 obj 创建
  ///
  /// 对应原项目: EventMessage.obtain(tag: String, obj: Any) L41-46
  factory EventMessage.fromTagAndObj(String tag, dynamic obj) {
    final message = EventMessage();
    message.tag = tag;
    message.obj = obj;
    return message;
  }

  /// 判断消息是否来自指定 tag
  ///
  /// 对应原项目: EventMessage.isFrom() L12-14
  ///
  /// [tag] 要比较的标签
  /// 返回: 如果消息的 tag 与指定 tag 相等则返回 true
  bool isFrom(String tag) {
    return this.tag == tag;
  }

  /// 判断消息是否来自多个 tag 之一
  ///
  /// 对应原项目: EventMessage.maybeFrom() L16-18
  ///
  /// [tags] 要比较的标签列表
  /// 返回: 如果消息的 tag 在列表中则返回 true
  bool maybeFrom(List<String> tags) {
    return tags.contains(tag);
  }

  @override
  String toString() {
    return 'EventMessage{what: $what, tag: $tag, obj: $obj}';
  }
}
