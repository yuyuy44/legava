/// association 模块入口 - 导出所有关联功能相关组件
///
/// 对应原项目：io.legado.app.ui.association.*
library;

// Base
export 'base_association_view_model.dart';
export 'import_book_source_view_model.dart';
export 'import_replace_rule_view_model.dart';
export 'import_rss_source_view_model.dart';
export 'import_dict_rule_view_model.dart';
export 'import_http_tts_view_model.dart';
export 'import_txt_toc_rule_view_model.dart';
export 'import_theme_view_model.dart';
export 'open_url_confirm_view_model.dart';
export 'verification_code_view_model.dart';
export 'file_association_view_model.dart';
export 'on_line_import_view_model.dart';
export 'association_import_helper.dart';

// Dialogs
export 'import_book_source_dialog.dart';
export 'import_replace_rule_dialog.dart';
export 'import_rss_source_dialog.dart';
export 'import_dict_rule_dialog.dart';
export 'import_http_tts_dialog.dart';
export 'import_txt_toc_rule_dialog.dart';
export 'import_theme_dialog.dart';
export 'add_to_bookshelf_dialog.dart';
export 'open_url_confirm_dialog.dart';
export 'verification_code_dialog.dart';

// Screens
export 'on_line_import_activity.dart';
export 'file_association_activity.dart';
export 'open_url_confirm_activity.dart';
export 'verification_code_activity.dart';

// Flutter 特有工具
// - association.dart: 模块导出文件（Flutter 标准）
// - association_import_helper.dart: 跨平台导入助手（优化原项目分散的导入逻辑）
