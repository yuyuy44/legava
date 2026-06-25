/// Res 模块 - 对应原项目 res/ 目录
///
/// 提供统一的资源访问接口
///
/// 对应原项目结构:
/// - app/src/main/res/values/strings.xml → values/app_strings.dart
/// - app/src/main/res/values/non_translat.xml → values/app_strings.dart (合并)
/// - app/src/main/res/values/colors.xml → values/app_colors.dart
/// - app/src/main/res/values/colors_material_design.xml → values/app_colors.dart (合并)
/// - app/src/main/res/values/dimens.xml → values/app_dimens.dart
/// - app/src/main/res/values/arrays.xml → values/app_arrays.dart
/// - app/src/main/res/values/array_values.xml → values/app_arrays.dart (合并)
/// - app/src/main/res/values/ids.xml → values/app_ids.dart
///
/// 注意：此文件由 scripts/generate_res_from_xml.py 自动生成，请勿手动修改
library;

// 导出字符串资源
export 'values/app_strings.dart';

// 导出颜色资源
export 'values/app_colors.dart';

// 导出尺寸资源
export 'values/app_dimens.dart';

// 导出数组资源
export 'values/app_arrays.dart';
export 'values/app_arrays_localized.dart';

// 导出 ID 资源（参考用）
export 'values/app_ids.dart';
