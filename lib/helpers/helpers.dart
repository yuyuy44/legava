/// Help层 - 帮助模块导出
library;

/// 包含配置管理、书籍帮助等辅助功能

// ==================== 源管理 ====================
export 'source/source.dart'; // 源管理模块（书源/RSS源扩展）

// ==================== 配置管理 ====================
export 'config/config.dart'; // 配置管理模块（聚合导出）

// ==================== 书籍帮助 ====================
export 'book/book.dart'; // 书籍帮助模块（聚合导出）

// ==================== 内容处理 ====================
// 注意: 内容处理已合并到 book/book.dart 中

// ==================== 加密工具 ====================
export 'crypto/crypto.dart';

// ==================== HTTP增强 ====================
export 'http/http.dart';

// ==================== JS扩展 ====================
export 'js_extensions.dart';
export 'js_bridge.dart';
// 注意: js_engine_manager.dart 已移动到 utils/js_engine/

// ==================== 缓存与限流 ====================
export 'cache_manager.dart';
export 'concurrent_rate_limiter.dart';

// ==================== 规则工具 ====================
export 'rule_complete.dart';
export 'replace_analyzer.dart';

// ==================== 其他工具 ====================
export 'html_formatter.dart';
export 'direct_link_upload.dart'; // 直链上传
export 'tts.dart'; // TTS 文本转语音（对齐原项目 TTS.kt）
export 'default_data.dart'; // 默认数据管理（对齐原项目 DefaultData.kt）
export 'event_message.dart'; // 事件消息（对齐原项目 EventMessage.kt）
export 'intent_help.dart'; // Intent 帮助（对齐原项目 IntentHelp.kt）
export 'rule_big_data_help.dart'; // 规则大数据帮助
export 'media_help.dart'; // 媒体帮助
export 'image_loader.dart'; // 图片加载器
export 'app_webdav.dart'; // WebDav帮助
export 'app_freeze_monitor.dart'; // 应用冻结监控器（对齐原项目 AppFreezeMonitor.kt）
export 'event_loop_monitor.dart'; // 事件循环监控器（对齐原项目 DispatchersMonitor.kt）
export 'executor_service.dart'; // 执行器服务（对齐原项目 ExecutorService.kt）
export 'intent_data.dart'; // Intent 数据管理器（对齐原项目 IntentData.kt）
export 'launcher_icon_help.dart'; // 启动器图标帮助（对齐原项目 LauncherIconHelp.kt，Android 特定）
export 'layout_manager_help.dart'; // 布局管理器帮助（对齐原项目 LayoutManager.kt）
export 'lifecycle_help.dart'; // 生命周期帮助（对齐原项目 LifecycleHelp.kt）
export 'crash_handler.dart'; // 崩溃处理器（对齐原项目 CrashHandler.kt）

// ==================== 存储管理 ====================
export 'storage/storage.dart'; // 备份、恢复、数据导入

// ==================== 应用更新 ====================
export 'update/update.dart'; // 版本检查、GitHub Release

// ==================== 视频/音频播放 ====================
export 'videoplayer/video_player_helper.dart'; // VideoPlayerHelper
export 'videoplayer/video_cache_manager.dart'; // VideoCacheManager
