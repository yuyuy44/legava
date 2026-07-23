import '../utils/app_i18n.dart';

/// 返回数据封装类（对应原项目 api/ReturnData.kt）
///
/// 用于统一 API 接口的返回格式，包含成功状态、错误信息和数据。
///
/// 原项目位置：io.legado.app.api.ReturnData (Line 1-30)
class ReturnData {
  /// 是否成功
  bool isSuccess = false;

  /// 错误消息（默认："未知错误,请联系开发者!"）
  String errorMsg = AppI18n.t('error_unknown_contact_developer');

  /// 返回的数据（可以是任意类型）
  dynamic data;

  /// 默认构造函数
  ReturnData();

  /// 设置错误信息
  ///
  /// 对应原项目 Line 17-21:
  /// ```kotlin
  /// fun setErrorMsg(errorMsg: String): ReturnData {
  ///     this.isSuccess = false
  ///     this.errorMsg = errorMsg
  ///     return this
  /// }
  /// ```
  ReturnData setErrorMsg(String errorMsg) {
    isSuccess = false;
    this.errorMsg = errorMsg;
    return this;
  }

  /// 设置成功数据
  ///
  /// 对应原项目 Line 23-28:
  /// ```kotlin
  /// fun setData(data: Any): ReturnData {
  ///     this.isSuccess = true
  ///     this.errorMsg = ""
  ///     this.data = data
  ///     return this
  /// }
  /// ```
  ReturnData setData(dynamic data) {
    isSuccess = true;
    errorMsg = '';
    this.data = data;
    return this;
  }

  /// 转换为 Map（便于 JSON 序列化）
  Map<String, dynamic> toJson() {
    return {'isSuccess': isSuccess, 'errorMsg': errorMsg, 'data': data};
  }

  /// 从 Map 创建 ReturnData 实例
  factory ReturnData.fromJson(Map<String, dynamic> json) {
    return ReturnData()
      ..isSuccess = json['isSuccess'] as bool? ?? false
      ..errorMsg = json['errorMsg'] as String? ??
          AppI18n.t('error_unknown_contact_developer')
      ..data = json['data'];
  }

  @override
  String toString() {
    return 'ReturnData{isSuccess: $isSuccess, errorMsg: $errorMsg, data: $data}';
  }
}
