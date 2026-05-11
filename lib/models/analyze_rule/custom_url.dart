/// 自定义URL
/// 
/// 对应原项目: model/analyzeRule/CustomUrl.kt
library;

import 'dart:convert';

/// 自定义URL类
/// 
/// 支持URL和属性的组合，格式为: "url,{"key":"value"}"
class CustomUrl {
  /// URL地址
  final String _url;
  
  /// 属性映射
  final Map<String, dynamic> _attributes = {};
  
  /// 构造函数
  /// 
  /// [url] URL字符串，可能包含JSON属性部分
  factory CustomUrl(String url) {
    // 查找JSON属性部分（从第一个{开始）
    final jsonStart = url.indexOf('{');
    
    if (jsonStart != -1) {
      try {
        // 提取URL和JSON属性
        final pureUrl = url.substring(0, jsonStart).trim();
        final jsonStr = url.substring(jsonStart);
        
        // 解析JSON属性
        final attributes = json.decode(jsonStr) as Map<String, dynamic>;
        
        return CustomUrl._(pureUrl, attributes);
      } catch (e) {
        // 如果解析失败，将整个字符串作为URL
        return CustomUrl._(url, {});
      }
    } else {
      // 没有JSON属性
      return CustomUrl._(url, {});
    }
  }
  
  /// 私有构造函数
  CustomUrl._(this._url, Map<String, dynamic> attributes) {
    _attributes.addAll(attributes);
  }
  
  /// 添加或更新属性
  /// 
  /// [key] 属性键
  /// [value] 属性值（null则删除该属性）
  CustomUrl putAttribute(String key, dynamic value) {
    if (value == null) {
      _attributes.remove(key);
    } else {
      _attributes[key] = value;
    }
    return this;
  }
  
  /// 获取URL
  String getUrl() => _url;
  
  /// 获取所有属性
  Map<String, dynamic> getAttr() => Map.unmodifiable(_attributes);
  
  /// 获取指定属性
  dynamic getAttribute(String key) => _attributes[key];
  
  @override
  String toString() {
    if (_attributes.isEmpty) {
      return _url;
    }
    return '$_url,${json.encode(_attributes)}';
  }
  
  /// 复制并修改
  CustomUrl copyWith({
    String? url,
    Map<String, dynamic>? attributes,
  }) {
    final newUrl = CustomUrl._(url ?? _url, attributes ?? _attributes);
    return newUrl;
  }
}
