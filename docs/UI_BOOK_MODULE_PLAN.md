# UI Book 模块实施计划

## 概述

本文档详细规划 ui/book 模块的实施步骤，目标是将原 Android 项目的 book 模块（160个 Kotlin 文件）完整迁移到 Flutter 项目。

## 原项目结构分析

### 子模块统计

| 子模块 | 文件数 | 复杂度 | 优先级 | 说明 |
|--------|--------|--------|--------|------|
| read | 56 | ⭐⭐⭐⭐⭐ | P0 | 阅读器核心，最复杂 |
| manga | 21 | ⭐⭐⭐⭐ | P2 | 漫画阅读功能 |
| source | 11 | ⭐⭐⭐ | P1 | 书源管理 |
| import | 13 | ⭐⭐⭐ | P1 | 书籍导入 |
| toc | 12 | ⭐⭐⭐ | P0 | 目录管理 |
| search | 7 | ⭐⭐⭐ | P0 | 搜索功能 |
| changesource | 7 | ⭐⭐⭐ | P1 | 换源功能 |
| bookmark | 5 | ⭐⭐ | P1 | 书签管理 |
| info | 4 | ⭐⭐ | P0 | 书籍详情 |
| manage | 4 | ⭐⭐ | P1 | 书籍管理 |
| explore | 3 | ⭐⭐ | P1 | 发现页 |
| cache | 3 | ⭐⭐ | P2 | 缓存管理 |
| changecover | 3 | ⭐⭐ | P2 | 封面更换 |
| group | 4 | ⭐⭐ | P2 | 分组管理 |
| audio | 3 | ⭐⭐⭐ | P2 | 音频播放 |
| searchContent | 4 | ⭐⭐ | P1 | 内容搜索 |
| **总计** | **160** | - | - | - |

## 现有资源分析

### 已实现的 Screen（位于 lib/screens/）

1. ✅ `bookshelf_screen.dart` (492行) - 书架主界面
2. ✅ `book_detail_screen.dart` (16.1KB) - 书籍详情页
3. ✅ `text_reader_screen.dart` (15.6KB) - 文本阅读器
4. ✅ `toc_screen.dart` (6.4KB) - 目录页
5. ✅ `search_screen.dart` (15.3KB) - 搜索页
6. ✅ `import_book_screen.dart` (12.9KB) - 书籍导入页
7. ✅ `webview_verification_page.dart` (5.5KB) - WebView 验证页

### 需要迁移的内容

这些 screens 需要从 `lib/screens/` 迁移到 `lib/ui/book/` 对应的子模块中，并进行模块化重构。

## 实施策略

### Phase 1: 创建目录结构（当前阶段）

创建以下目录结构：

```
lib/ui/book/
├── audio/              # 音频播放
│   ├── audio_play_screen.dart
│   ├── audio_play_notifier.dart
│   └── audio_playlist_screen.dart
├── bookmark/           # 书签管理
│   ├── bookmark_screen.dart
│   ├── bookmark_notifier.dart
│   ├── bookmark_list_widget.dart
│   ├── bookmark_edit_dialog.dart
│   └── bookmark_export_dialog.dart
├── cache/              # 缓存管理
│   ├── cache_manage_screen.dart
│   ├── cache_clean_dialog.dart
│   └── cache_notifier.dart
├── changecover/        # 封面更换
│   ├── change_cover_screen.dart
│   ├── change_cover_notifier.dart
│   └── cover_search_dialog.dart
├── changesource/       # 换源功能
│   ├── change_source_screen.dart
│   ├── change_source_notifier.dart
│   ├── source_comparison_widget.dart
│   ├── source_list_widget.dart
│   ├── source_preview_dialog.dart
│   ├── batch_change_source_screen.dart
│   └── batch_change_source_notifier.dart
├── explore/            # 发现页
│   ├── explore_screen.dart
│   ├── explore_notifier.dart
│   └── explore_category_widget.dart
├── group/              # 分组管理
│   ├── group_manage_screen.dart
│   ├── group_edit_dialog.dart
│   ├── group_notifier.dart
│   └── group_selector_widget.dart
├── import/             # 书籍导入
│   ├── import_local_screen.dart
│   ├── import_webdav_screen.dart
│   ├── import_notifier.dart
│   ├── import_format_detector.dart
│   ├── epub_importer.dart
│   ├── txt_importer.dart
│   ├── umd_importer.dart
│   ├── mobi_importer.dart
│   ├── pdf_importer.dart
│   ├── fb2_importer.dart
│   ├── cbr_cbz_importer.dart
│   ├── zip_importer.dart
│   ├── rar_importer.dart
│   └── import_progress_dialog.dart
├── info/               # 书籍详情
│   ├── book_info_screen.dart
│   ├── book_info_notifier.dart
│   ├── book_intro_widget.dart
│   └── book_actions_widget.dart
├── manage/             # 书籍管理
│   ├── book_manage_screen.dart
│   ├── book_batch_manage_screen.dart
│   ├── book_manage_notifier.dart
│   └── book_sort_dialog.dart
├── manga/              # 漫画阅读
│   ├── manga_reader_screen.dart
│   ├── manga_reader_notifier.dart
│   ├── manga_viewer_widget.dart
│   ├── manga_page_indicator.dart
│   ├── manga_settings_dialog.dart
│   ├── manga_cache_manager.dart
│   ├── manga_download_screen.dart
│   ├── manga_download_notifier.dart
│   ├── manga_gallery_screen.dart
│   └── ... (共21个文件)
├── read/               # 阅读器核心（最复杂）
│   ├── read_screen.dart
│   ├── read_controller.dart
│   ├── read_notifier.dart
│   ├── read_menu_overlay.dart
│   ├── read_settings_dialog.dart
│   ├── page_renderer.dart
│   ├── scroll_renderer.dart
│   ├── simulation_renderer.dart
│   ├── coverage_renderer.dart
│   ├── slide_renderer.dart
│   ├── read_text_widget.dart
│   ├── read_image_widget.dart
│   ├── read_footer_widget.dart
│   ├── read_header_widget.dart
│   ├── read_brightness_control.dart
│   ├── read_progress_indicator.dart
│   ├── read_toc_popup.dart
│   ├── read_search_popup.dart
│   ├── read_quote_popup.dart
│   ├── read_review_popup.dart
│   ├── read_dict_popup.dart
│   ├── read_tts_control.dart
│   ├── read_audio_control.dart
│   ├── read_auto_scroll_control.dart
│   ├── read_page_turn_animation.dart
│   ├── read_gesture_detector.dart
│   ├── read_key_handler.dart
│   ├── read_state_manager.dart
│   ├── read_cache_manager.dart
│   ├── read_chapter_loader.dart
│   ├── read_content_processor.dart
│   ├── read_ruby_display.dart
│   ├── read_typography_config.dart
│   ├── read_theme_switcher.dart
│   ├── read_night_mode_toggle.dart
│   ├── read_font_selector.dart
│   ├── read_line_spacing_control.dart
│   ├── read_paragraph_spacing_control.dart
│   ├── read_padding_control.dart
│   ├── read_tip_config_dialog.dart
│   ├── read_background_selector.dart
│   ├── read_status_bar_control.dart
│   ├── read_bottom_progress.dart
│   ├── read_jump_chapter_dialog.dart
│   ├── read_quick_jump_dialog.dart
│   ├── read_record_position.dart
│   ├── read_refresh_chapter.dart
│   ├── read_error_handler.dart
│   ├── read_loading_widget.dart
│   ├── read_empty_widget.dart
│   ├── read_end_widget.dart
│   └── ... (共56个文件)
├── search/             # 搜索功能
│   ├── book_search_screen.dart
│   ├── book_search_notifier.dart
│   ├── search_result_list.dart
│   ├── search_filter_widget.dart
│   ├── search_history_widget.dart
│   ├── search_keyword_adapter.dart
│   └── search_progress_widget.dart
├── searchContent/      # 内容搜索
│   ├── content_search_screen.dart
│   ├── content_search_notifier.dart
│   ├── content_search_result_item.dart
│   └── content_search_progress.dart
├── source/             # 书源管理
│   ├── book_source_screen.dart
│   ├── book_source_notifier.dart
│   ├── book_source_list_widget.dart
│   ├── book_source_edit_screen.dart
│   ├── book_source_edit_notifier.dart
│   ├── book_source_debug_screen.dart
│   ├── book_source_debug_notifier.dart
│   ├── book_source_filter_dialog.dart
│   ├── book_source_group_dialog.dart
│   ├── book_source_login_dialog.dart
│   └── book_source_qr_login_dialog.dart
└── toc/                # 目录管理
    ├── toc_screen.dart
    ├── toc_notifier.dart
    ├── toc_list_widget.dart
    ├── toc_chapter_item.dart
    ├── toc_volume_item.dart
    ├── toc_search_widget.dart
    ├── toc_reverse_toggle.dart
    ├── toc_group_toggle.dart
    ├── toc_refresh_action.dart
    ├── toc_export_dialog.dart
    ├── toc_import_dialog.dart
    └── toc_edit_dialog.dart
```

### Phase 2: 迁移现有 Screens

将 `lib/screens/` 中的相关文件迁移到对应子模块：

1. `bookshelf_screen.dart` → `lib/ui/book/manage/bookshelf_screen.dart`
2. `book_detail_screen.dart` → `lib/ui/book/info/book_info_screen.dart`
3. `text_reader_screen.dart` → `lib/ui/book/read/read_screen.dart`
4. `toc_screen.dart` → `lib/ui/book/toc/toc_screen.dart`
5. `search_screen.dart` → `lib/ui/book/search/book_search_screen.dart`
6. `import_book_screen.dart` → `lib/ui/book/import/import_local_screen.dart`

### Phase 3-16: 逐个实现子模块

按优先级顺序实现各个子模块：

**P0 优先级（核心功能）**：
- read（阅读器核心）- 56个文件
- toc（目录管理）- 12个文件
- search（搜索功能）- 7个文件
- info（书籍详情）- 4个文件

**P1 优先级（重要功能）**：
- changesource（换源）- 7个文件
- bookmark（书签）- 5个文件
- manage（书籍管理）- 4个文件
- explore（发现页）- 3个文件
- source（书源管理）- 11个文件
- import（书籍导入）- 13个文件
- searchContent（内容搜索）- 4个文件

**P2 优先级（增强功能）**：
- manga（漫画阅读）- 21个文件
- audio（音频播放）- 3个文件
- cache（缓存管理）- 3个文件
- changecover（封面更换）- 3个文件
- group（分组管理）- 4个文件

### Phase 17: 整合与验证

1. 更新路由配置（app_router.dart）
2. 验证所有导入路径
3. 编译测试
4. 更新文档

## 技术要点

### 架构模式

每个子模块遵循统一的架构模式：

```
module/
├── *_screen.dart          # UI 层（ConsumerStatefulWidget）
├── *_notifier.dart        # 状态管理层（StateNotifier）
├── *_widget.dart          # 可复用组件
└── *_dialog.dart          # 对话框组件
```

### 状态管理

- 使用 Riverpod StateNotifier 管理模块状态
- 使用 ConsumerWidget/ConsumerStatefulWidget 监听状态变化
- 遵循 BuildContext 异步安全规范

### 导航系统

- 使用 go_router 进行页面导航
- 支持 deep links
- 保持与原项目一致的导航逻辑

### 跨平台适配

- 使用 path_provider 处理文件路径
- 避免平台特定 API，或使用条件导入
- 确保 Android/iOS/Windows 兼容

## 预期挑战

1. **read 模块复杂度极高**（56个文件）
   - 需要实现多种翻页动画
   - 复杂的排版和渲染逻辑
   - TTS、音频、字典等集成功能

2. **manga 模块**（21个文件）
   - 图片加载和缓存优化
   - 漫画特有的阅读模式

3. **import 模块**（13个文件）
   - 多种格式解析（EPUB, TXT, UMD, MOBI, PDF, FB2, CBR/CBZ, ZIP, RAR）
   - 需要依赖第三方解析库

4. **source 模块**（11个文件）
   - 书源编辑和调试
   - QR 码登录支持

## 完成标准

- ✅ 所有 160 个 Kotlin 文件都有对应的 Dart 实现
- ✅ 0 个编译错误
- ✅ 0 个 TODO（除非依赖外部未实现模块）
- ✅ 路由配置完整
- ✅ 文档更新完整
- ✅ 跨平台兼容（Android/iOS/Windows）

## 进度跟踪

- Phase 1: ⏳ 进行中
- Phase 2: ⏸️ 待开始
- Phase 3-16: ⏸️ 待开始
- Phase 17: ⏸️ 待开始

**总进度**: 0/17 阶段完成

---

**文档版本**: v1.0  
**创建时间**: 2026-04-23  
**最后更新**: 2026-04-23
