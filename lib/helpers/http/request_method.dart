/// 请求方法枚举
/// 
/// 对应原项目的RequestMethod.kt
library;

/// HTTP请求方法
enum RequestMethod {
  /// GET请求
  get('GET'),
  
  /// POST请求
  post('POST'),
  
  /// PUT请求
  put('PUT'),
  
  /// DELETE请求
  delete('DELETE'),
  
  /// HEAD请求
  head('HEAD'),
  
  /// OPTIONS请求
  options('OPTIONS'),
  
  /// PATCH请求
  patch('PATCH');
  
  final String value;
  const RequestMethod(this.value);
  
  @override
  String toString() => value;
}
