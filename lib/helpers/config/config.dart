/// 配置管理模块统一导出
///
/// 对应原项目: io.legado.app.help.config
///
/// **注意**: read_book_config.dart 和 theme_config.dart 都包含 Config 类
/// 为避免命名冲突，已隐藏 Config 类的导出：
/// - 如需使用 Config 类，请直接导入具体文件
///   ```dart
///   import 'read_book_config.dart'; // 访问 ReadBookConfig.Config
///   import 'theme_config.dart'; // 访问 ThemeConfig.Config
///   ```
library;

export 'app_config.dart';
export 'local_config.dart';
export 'read_book_config.dart' hide Config; // 隐藏 Config 类避免冲突
export 'read_tip_config.dart';
export 'source_config.dart';
export 'theme_config.dart' hide Config; // 隐藏 Config 类避免冲突
