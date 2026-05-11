/// 文件处理契约 - 对应原 Android 项目的 HandleFileContract.kt
library;

/// 文件处理模式常量
class HandleFileContract {
  /// 选择目录
  static const int dir = 0;

  /// 选择文件
  static const int file = 1;

  /// 仅系统目录选择器
  static const int dirSys = 2;

  /// 导出模式
  static const int export = 3;

  /// 选择图片
  static const int image = 4;
}

/// 文件处理参数
class HandleFileParam {
  int mode;
  String? title;
  List<String> allowExtensions;
  List<SelectItem>? otherActions;
  FileData? fileData;
  int requestCode;
  String? value;

  HandleFileParam({
    this.mode = HandleFileContract.dir,
    this.title,
    this.allowExtensions = const [],
    this.otherActions,
    this.fileData,
    this.requestCode = 0,
    this.value,
  });
}

/// 文件数据
class FileData {
  final String name;
  final dynamic data;
  final String type;

  FileData({required this.name, required this.data, required this.type});
}

/// 选择项（用于菜单）
class SelectItem {
  final String title;
  final int value;

  SelectItem(this.title, this.value);

  Map<String, dynamic> toJson() {
    return {'title': title, 'value': value};
  }

  factory SelectItem.fromJson(Map<String, dynamic> json) {
    return SelectItem(json['title'] as String, json['value'] as int);
  }
}

/// 文件处理结果
class HandleFileResult {
  final String? path;
  final int requestCode;
  final String? value;

  HandleFileResult({this.path, this.requestCode = 0, this.value});
}
