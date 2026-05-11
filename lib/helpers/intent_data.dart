/// Intent 数据管理器 - 对应原项目 help/IntentData.kt
///
/// 功能：
/// 1. 提供全局临时数据存储（用于页面间传递大数据）
/// 2. 支持自定义 key 或自动生成 key
/// 3. 读取后自动删除（一次性使用，避免内存泄漏）
/// 4. 线程安全（Dart 单线程天然安全）
///
/// **平台差异说明**：
/// - **Android/iOS/Windows**: 完整功能（Dart 单线程事件循环）
///
/// **与原项目的区别**：
/// - 原项目: Android Intent 大数据传递
/// - Flutter: 页面路由大数据传递
library;

import '../constants/app_log.dart';

/// 全局数据存储器（单例）
///
/// 对应原项目: object IntentData
class GlobalDataStore {
  /// 单例实例
  static final GlobalDataStore _instance = GlobalDataStore._internal();

  factory GlobalDataStore() => _instance;

  GlobalDataStore._internal();

  /// 标签（对齐原项目命名风格）
  // ignore: constant_identifier_names
  static const String TAG = 'GlobalDataStore';

  /// 数据存储 Map
  ///
  /// 对应原项目: `private val bigData: MutableMap<String, Any>`
  final Map<String, dynamic> _dataStore = {};

  /// 存储数据（自定义 key）
  ///
  /// 对应原项目: fun put(key: String, data: Any?): String
  ///
  /// **示例**:
  /// ```dart
  /// final key = GlobalDataStore().put('myKey', largeObject);
  /// // 在另一个地方获取
  /// final data = GlobalDataStore().get<MyType>(key);
  /// ```
  String put(String key, dynamic data) {
    if (data != null) {
      _dataStore[key] = data;
      AppLog().put('$TAG: 存储数据 [key=$key, type=${data.runtimeType}]');
    } else {
      AppLog().put('$TAG: 尝试存储 null 数据 [key=$key]，已忽略');
    }
    return key;
  }

  /// 存储数据（自动生成 key）
  ///
  /// 对应原项目: fun put(data: Any?): String
  ///
  /// **示例**:
  /// ```dart
  /// final key = GlobalDataStore().put(largeObject);
  /// // 在另一个地方获取
  /// final data = GlobalDataStore().get<MyType>(key);
  /// ```
  String putAuto(dynamic data) {
    // 使用时间戳作为 key（对齐原项目 System.currentTimeMillis()）
    final key = DateTime.now().millisecondsSinceEpoch.toString();

    if (data != null) {
      _dataStore[key] = data;
      AppLog().put('$TAG: 存储数据 [key=$key, type=${data.runtimeType}]');
    } else {
      AppLog().put('$TAG: 尝试存储 null 数据 [key=$key]，已忽略');
    }

    return key;
  }

  /// 获取并删除数据（一次性使用）
  ///
  /// 对应原项目: `fun <T> get(key: String?): T?`
  ///
  /// **注意**: 读取后会自动删除数据，避免内存泄漏
  ///
  /// **示例**:
  /// ```dart
  /// final data = GlobalDataStore().get<MyType>('myKey');
  /// if (data != null) {
  ///   // 使用数据
  /// }
  /// ```
  T? get<T>(String? key) {
    if (key == null) {
      AppLog().put('$TAG: 尝试使用 null key 获取数据，返回 null');
      return null;
    }

    final data = _dataStore[key];

    if (data != null) {
      // 读取后自动删除（对齐原项目 bigData.remove(key)）
      _dataStore.remove(key);
      AppLog().put('$TAG: 获取并删除数据 [key=$key, type=${data.runtimeType}]');

      // 类型检查
      if (data is T) {
        return data;
      } else {
        AppLog().put(
          '$TAG: 类型不匹配 [key=$key, expected=$T, actual=${data.runtimeType}]',
        );
        return null;
      }
    } else {
      AppLog().put('$TAG: 未找到数据 [key=$key]');
      return null;
    }
  }

  /// 获取数据但不删除（ Peek 操作）
  ///
  /// **扩展功能**: 原项目没有此方法，但 Flutter 中可能需要多次读取
  ///
  /// **示例**:
  /// ```dart
  /// final data = GlobalDataStore().peek<MyType>('myKey');
  /// // 数据仍然保留在存储中
  /// ```
  T? peek<T>(String? key) {
    if (key == null) {
      return null;
    }

    final data = _dataStore[key];

    if (data != null) {
      AppLog().put('$TAG: 查看数据（不删除）[key=$key, type=${data.runtimeType}]');

      if (data is T) {
        return data;
      } else {
        AppLog().put(
          '$TAG: 类型不匹配 [key=$key, expected=$T, actual=${data.runtimeType}]',
        );
        return null;
      }
    } else {
      return null;
    }
  }

  /// 手动删除数据
  ///
  /// **扩展功能**: 原项目没有此方法，但 Flutter 中可能需要提前清理
  ///
  /// **示例**:
  /// ```dart
  /// GlobalDataStore().remove('myKey');
  /// ```
  void remove(String key) {
    final removed = _dataStore.remove(key);
    if (removed != null) {
      AppLog().put('$TAG: 手动删除数据 [key=$key]');
    }
  }

  /// 清空所有数据
  ///
  /// **扩展功能**: 原项目没有此方法，但 Flutter 中可能需要在应用退出时清理
  ///
  /// **示例**:
  /// ```dart
  /// GlobalDataStore().clear();
  /// ```
  void clear() {
    final count = _dataStore.length;
    _dataStore.clear();
    AppLog().put('$TAG: 清空所有数据 [count=$count]');
  }

  /// 获取存储的数据数量
  ///
  /// **扩展功能**: 用于调试和监控
  int get length => _dataStore.length;

  /// 检查是否包含某个 key
  ///
  /// **扩展功能**: 用于调试和监控
  bool containsKey(String key) => _dataStore.containsKey(key);

  /// 获取所有 keys
  ///
  /// **扩展功能**: 用于调试和监控
  List<String> get keys => _dataStore.keys.toList();
}

/// 便捷访问函数（可选）
///
/// 对应原项目: IntentData.put/get
///
/// **示例**:
/// ```dart
/// // 存储
/// final key = intentDataPut('myKey', largeObject);
///
/// // 获取
/// final data = intentDataGet<MyType>(key);
/// ```

/// 存储数据（自定义 key）
String intentDataPut(String key, dynamic data) {
  return GlobalDataStore().put(key, data);
}

/// 存储数据（自动生成 key）
String intentDataPutAuto(dynamic data) {
  return GlobalDataStore().putAuto(data);
}

/// 获取并删除数据
T? intentDataGet<T>(String? key) {
  return GlobalDataStore().get<T>(key);
}
