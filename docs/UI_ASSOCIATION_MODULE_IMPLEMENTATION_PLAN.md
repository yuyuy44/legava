# UI Association 模块实施计划

## 📋 模块概述

**模块名称**：ui/association  
**原项目位置**：`legado/app/src/main/java/io/legado/app/ui/association/`  
**文件数量**：26 个文件  
**功能描述**：处理外部关联操作（导入书源、导入规则、文件关联、URL确认等）

---

## 📂 原项目文件清单

### **1. Dialog（对话框）- 10个文件**

| 文件名 | 大小 | 功能描述 |
|--------|------|---------|
| AddToBookshelfDialog.kt | 6.5KB | 添加到书架对话框 |
| ImportBookSourceDialog.kt | 10.6KB | 导入书源对话框 |
| ImportDictRuleDialog.kt | 6.7KB | 导入字典规则对话框 |
| ImportHttpTtsDialog.kt | 6.8KB | 导入 HTTP TTS 对话框 |
| ImportReplaceRuleDialog.kt | 9.3KB | 导入替换规则对话框 |
| ImportRssSourceDialog.kt | 9.9KB | 导入 RSS 源对话框 |
| ImportThemeDialog.kt | 6.4KB | 导入主题对话框 |
| ImportTxtTocRuleDialog.kt | 6.4KB | 导入 TXT 目录规则对话框 |
| OpenUrlConfirmDialog.kt | 4.2KB | URL 确认对话框 |
| VerificationCodeDialog.kt | 5.5KB | 验证码对话框 |

---

### **2. ViewModel - 13个文件**

| 文件名 | 大小 | 功能描述 |
|--------|------|---------|
| BaseAssociationViewModel.kt | 1.7KB | 基础 ViewModel（抽象类） |
| FileAssociationViewModel.kt | 2.4KB | 文件关联 ViewModel |
| ImportBookSourceViewModel.kt | 8.1KB | 导入书源 ViewModel |
| ImportDictRuleViewModel.kt | 3.9KB | 导入字典规则 ViewModel |
| ImportHttpTtsViewModel.kt | 3.8KB | 导入 HTTP TTS ViewModel |
| ImportReplaceRuleViewModel.kt | 4.5KB | 导入替换规则 ViewModel |
| ImportRssSourceViewModel.kt | 6.8KB | 导入 RSS 源 ViewModel |
| ImportThemeViewModel.kt | 3.9KB | 导入主题 ViewModel |
| ImportTxtTocRuleViewModel.kt | 3.9KB | 导入 TXT 目录规则 ViewModel |
| OnLineImportViewModel.kt | 4.0KB | 在线导入 ViewModel |
| OpenUrlConfirmViewModel.kt | 1.2KB | URL 确认 ViewModel |
| VerificationCodeViewModel.kt | 1.0KB | 验证码 ViewModel |

---

### **3. Activity - 4个文件**

| 文件名 | 大小 | 功能描述 |
|--------|------|---------|
| FileAssociationActivity.kt | 8.8KB | 文件关联页面 |
| OnLineImportActivity.kt | 4.1KB | 在线导入页面 |
| OpenUrlConfirmActivity.kt | 1.0KB | URL 确认页面 |
| VerificationCodeActivity.kt | 1.0KB | 验证码页面 |

---

## 🔍 核心功能分析

### **1. 导入功能（8个 Import*Dialog）**

**共同特点**：
- 从剪贴板/文件/网络读取 JSON/TXT 数据
- 解析为对应的实体对象（BookSource, ReplaceRule, RssSource 等）
- 显示预览列表（RecyclerView）
- 支持批量选择/取消选择
- 导入到数据库

**依赖模块**：
- ✅ BookSourceDao（已实现）
- ✅ ReplaceRuleDao（已实现）
- ✅ RssSourceDao（已实现）
- ✅ DictRuleDao（已实现）
- ✅ HttpTTSDao（已实现）
- ✅ TxtTocRuleDao（已实现）
- ⚠️ ThemeConfig（需要检查）

---

### **2. 文件关联（FileAssociationActivity）**

**功能**：
- 接收外部传入的文件（Intent.ACTION_VIEW / ACTION_SEND）
- 根据文件类型自动识别（书籍、书源、规则等）
- 调用对应的导入逻辑

**平台限制**：
- ❌ Android 特定功能（Intent）
- ⚠️ iOS/Windows 需要使用不同的机制

---

### **3. URL 确认（OpenUrlConfirmActivity/Dialog）**

**功能**：
- 显示即将打开的 URL
- 用户确认后使用浏览器打开

**依赖**：
- ✅ url_launcher（已添加）

---

### **4. 验证码（VerificationCodeActivity/Dialog）**

**功能**：
- 显示验证码图片
- 用户输入验证码
- 提交到服务器

**依赖**：
- ⚠️ 需要网络请求模块
- ⚠️ 需要图片加载模块

---

### **5. 添加到书架（AddToBookshelfDialog）**

**功能**：
- 显示书籍信息
- 选择分组
- 添加到数据库

**依赖**：
- ✅ BookDao（已实现）
- ✅ BookGroupDao（已实现）

---

## 🎯 实施策略

### **方案 A：完整实现（推荐用于生产环境）**

**优点**：
- ✅ 100% 对齐原项目
- ✅ 功能完整

**缺点**：
- ❌ 工作量巨大（26个文件）
- ❌ 需要大量时间（预计 3-5 天）
- ❌ 部分功能是 Android 特定（文件关联、Intent）

**实施步骤**：
1. Phase 1: 实现 BaseAssociationViewModel（Riverpod StateNotifier）
2. Phase 2: 实现 12 个具体 ViewModel
3. Phase 3: 实现 8 个 Import*Dialog
4. Phase 4: 实现 3 个其他 Dialog
5. Phase 5: 实现 4 个 Activity（Flutter 中为 Screen）
6. Phase 6: 验证并更新文档

---

### **方案 B：分阶段实施（推荐）**

**Phase 1：核心导入功能（优先级高）**
- ImportBookSourceDialog + ViewModel
- ImportReplaceRuleDialog + ViewModel
- ImportRssSourceDialog + ViewModel

**Phase 2：其他导入功能（优先级中）**
- ImportDictRuleDialog + ViewModel
- ImportHttpTtsDialog + ViewModel
- ImportTxtTocRuleDialog + ViewModel
- ImportThemeDialog + ViewModel

**Phase 3：辅助功能（优先级低）**
- AddToBookshelfDialog
- OpenUrlConfirmDialog
- VerificationCodeDialog
- FileAssociationScreen（Android 特定，标记 TODO）
- OnLineImportScreen
- OpenUrlConfirmScreen
- VerificationCodeScreen

---

### **方案 C：最小可行实现（MVP）**

**仅实现最核心的功能**：
1. ImportBookSourceDialog（书源导入是最常用的功能）
2. 其他功能标记 TODO，提供框架代码

**优点**：
- ✅ 快速完成（1-2 天）
- ✅ 满足基本需求

**缺点**：
- ❌ 功能不完整
- ❌ 需要后续补充

---

## 📊 工作量估算

| 阶段 | 文件数 | 预计工时 | 复杂度 |
|------|--------|---------|--------|
| ViewModel 基础框架 | 13 | 1-2 天 | 中 |
| Import Dialogs | 8 | 2-3 天 | 高 |
| 其他 Dialogs | 3 | 0.5-1 天 | 低 |
| Activities/Screens | 4 | 1-2 天 | 中 |
| 测试和文档 | - | 0.5-1 天 | 低 |
| **总计** | **26** | **5-9 天** | **高** |

---

## ⚠️ 平台限制

### **Android 特定功能**

1. **FileAssociationActivity**
   - 依赖：Intent.ACTION_VIEW / ACTION_SEND
   - Flutter 替代：使用 `receive_sharing_intent` 包（仅 Android/iOS）
   - Windows：不支持

2. **OnLineImportActivity**
   - 依赖：Android 通知栏
   - Flutter 替代：使用 `flutter_local_notifications` 包

3. **VerificationCodeActivity**
   - 依赖：Android WebView
   - Flutter 替代：使用 `webview_flutter` 包

---

## 💡 建议

### **推荐方案：方案 B（分阶段实施）**

**理由**：
1. ✅ 优先实现核心功能（书源、规则、RSS 导入）
2. ✅ 逐步完善其他功能
3. ✅ 避免一次性投入过多时间
4. ✅ 可以及时验证和调整方向

**实施顺序**：
1. **Week 1**：Phase 1（核心导入功能）
2. **Week 2**：Phase 2（其他导入功能）
3. **Week 3**：Phase 3（辅助功能 + 平台适配）

---

## 📝 下一步行动

请确认您希望采用哪种方案：

**选项 1**：方案 A - 完整实现（5-9 天）  
**选项 2**：方案 B - 分阶段实施（推荐）  
**选项 3**：方案 C - 最小可行实现（1-2 天）

或者您可以提出其他要求，我将根据您的反馈调整实施计划。

---

**创建时间**：2026-04-23  
**文档版本**：v1.0
