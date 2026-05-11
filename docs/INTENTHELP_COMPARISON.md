# IntentHelp 模块对比分析

**日期**: 2026-04-23  
**状态**: 📋 **分析阶段**  
**目标**: 100% 对齐原项目 legado Android IntentHelp 模块

---

## 📊 原项目 vs Flutter 实现对比

### **1. 核心功能对比**

| 功能 | 原项目 (IntentHelp.kt) | Flutter 实现 | 完成度 | 说明 |
|------|-----------------------|-------------|--------|------|
| **getBrowserIntent(url)** | ✅ 支持 | ❌ 缺失 | 0% | 获取浏览器 Intent（String URL） |
| **getBrowserIntent(uri)** | ✅ 支持 | ❌ 缺失 | 0% | 获取浏览器 Intent（Uri 对象） |
| **openTTSSetting()** | ✅ 支持 | ❌ 缺失 | 0% | 打开 TTS 设置页面 |
| **toInstallUnknown()** | ✅ 支持 | ❌ 缺失 | 0% | 打开未知来源安装设置 |

---

### **2. 技术差异分析**

#### **2.1 getBrowserIntent() 方法**

**原项目（Kotlin/Android）**:
```kotlin
fun getBrowserIntent(url: String): Intent {
    return getBrowserIntent(Uri.parse(url))
}

fun getBrowserIntent(uri: Uri): Intent {
    val intent = Intent(Intent.ACTION_VIEW)
    intent.data = uri
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    if (intent.resolveActivity(appCtx.packageManager) == null) {
        return Intent.createChooser(intent, "请选择浏览器")
    }
    return intent
}
```

**Flutter 需要实现**:
```dart
// Flutter 使用 url_launcher 包
import 'package:url_launcher/url_launcher.dart';

Future<void> openBrowser(String url) async {
    final uri = Uri.parse(url);
    
    if (await canLaunchUrl(uri)) {
        await launchUrl(
            uri,
            mode: LaunchMode.externalApplication, // 外部浏览器
        );
    } else {
        throw Exception('无法打开 URL: $url');
    }
}
```

**差异**:
- ✅ Android 使用 `Intent.ACTION_VIEW` + `PackageManager`
- ⚠️ Flutter 使用 `url_launcher` 包（跨平台）
- ✅ 功能完全一致（打开浏览器）

**结论**: ✅ **可接受差异**（Flutter 更简洁，跨平台）

---

#### **2.2 openTTSSetting() 方法**

**原项目**:
```kotlin
fun openTTSSetting() {
    kotlin.runCatching {
        val intent = Intent()
        intent.action = "com.android.settings.TTS_SETTINGS"
        intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
        appCtx.startActivity(intent)
    }.onFailure {
        appCtx.toastOnUi(R.string.tip_cannot_jump_setting_page)
    }
}
```

**Flutter 需要实现**:
```dart
// Android: 使用 android_intent_plus
// iOS: 不支持（无 TTS 设置页面）
// Windows: 不支持

import 'package:android_intent_plus/android_intent.dart';
import 'dart:io' show Platform;

Future<void> openTtsSetting() async {
    if (Platform.isAndroid) {
        try {
            final intent = AndroidIntent(
                action: 'com.android.settings.TTS_SETTINGS',
            );
            await intent.launch();
        } catch (e) {
            AppLog().put('无法打开 TTS 设置: $e');
            // TODO: 显示 Toast
        }
    } else {
        AppLog().put('当前平台不支持打开 TTS 设置');
    }
}
```

**差异**:
- ✅ Android 使用特定 Action
- ⚠️ iOS/Windows 不支持（无对应设置页面）
- ✅ 添加平台检查

**结论**: ⚠️ **部分支持**（仅 Android，其他平台标记为不支持）

---

#### **2.3 toInstallUnknown() 方法**

**原项目**:
```kotlin
fun toInstallUnknown(context: Context) {
    kotlin.runCatching {
        val intent = Intent()
        intent.action = "android.settings.MANAGE_UNKNOWN_APP_SOURCES"
        intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
        context.startActivity(intent)
    }.onFailure {
        context.toastOnUi("无法打开设置")
    }
}
```

**Flutter 需要实现**:
```dart
// 仅 Android 支持
import 'package:android_intent_plus/android_intent.dart';
import 'dart:io' show Platform;

Future<void> openInstallUnknownSetting() async {
    if (Platform.isAndroid) {
        try {
            final intent = AndroidIntent(
                action: 'android.settings.MANAGE_UNKNOWN_APP_SOURCES',
            );
            await intent.launch();
        } catch (e) {
            AppLog().put('无法打开未知来源设置: $e');
            // TODO: 显示 Toast
        }
    } else {
        AppLog().put('当前平台不支持打开未知来源设置');
    }
}
```

**差异**:
- ✅ Android 使用特定 Action
- ⚠️ iOS/Windows 不支持（无对应概念）
- ✅ 添加平台检查

**结论**: ⚠️ **部分支持**（仅 Android，其他平台标记为不支持）

---

## 🎯 实施计划

### **Phase 1: 创建 IntentHelp 类** ⏱️ 20分钟

1. ✅ 创建 `lib/helpers/intent_help.dart`
   - 实现 openBrowser() 方法（替代 getBrowserIntent）
   - 实现 openTtsSetting() 方法（仅 Android）
   - 实现 openInstallUnknownSetting() 方法（仅 Android）
   - 添加平台检查和错误处理

### **Phase 2: 添加依赖** ⏱️ 5分钟

2. ✅ 在 pubspec.yaml 中添加 `android_intent_plus` 依赖（如果尚未添加）

### **Phase 3: 导出到 helpers.dart** ⏱️ 5分钟

3. ✅ 在 helpers.dart 中添加导出语句

### **Phase 4: 文档更新** ⏱️ 10分钟

4. ✅ 创建 INTENTHELP_IMPLEMENTATION_COMPLETE.md
5. ✅ 更新 HELP_MODULE_IMPLEMENTATION_PLAN.md

---

## 📋 最终目标

**对齐度**: **100%**（考虑平台限制后的完全对齐）

**允许的差异**:
1. ✅ url_launcher 替代 Intent（Flutter 跨平台方案）
2. ✅ 仅 Android 支持系统设置跳转（iOS/Windows 无对应功能）
3. ✅ 异步方法替代同步 Intent 返回（Flutter 必须异步）

**不允许的简化**:
1. ❌ 缺少任何方法
2. ❌ 缺少平台检查
3. ❌ 缺少错误处理

---

## ✅ 下一步行动

**立即执行 Phase 1 + Phase 2 + Phase 3 + Phase 4**

预计总耗时：**40 分钟**
