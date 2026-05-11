# Help/Update 模块 Flutter 实现方案

**分析日期**: 2026-04-23  
**状态**: 📋 分析完成，待实施

---

## 📋 原项目模块分析

### 1. **模块结构**

```
help/update/
├── AppUpdate.kt              # 主入口，定义接口和数据类
├── AppUpdateGitHub.kt        # GitHub 更新检查实现
└── AppReleaseInfo.kt         # 版本信息数据模型
```

### 2. **核心功能**

#### **AppUpdate.kt** (26行)
- 定义 `AppUpdateInterface` 接口
- 定义 `UpdateInfo` 数据类
- 提供 `gitHubUpdate` 延迟初始化属性

```kotlin
object AppUpdate {
    val gitHubUpdate: AppUpdateInterface? by lazy {
        AppUpdateGitHub
    }

    data class UpdateInfo(
        val tagName: String,
        val updateLog: String,
        val downloadUrl: String,
        val fileName: String
    )

    interface AppUpdateInterface {
        fun check(scope: CoroutineScope): Coroutine<UpdateInfo>
    }
}
```

#### **AppUpdateGitHub.kt** (70行)
- 实现 `AppUpdateInterface` 接口
- 从 GitHub API 获取最新版本信息
- 根据配置选择官方版本或 Beta 版本
- 比较版本号判断是否需要更新
- 超时控制：10秒

**关键逻辑**:
1. 根据 `AppConfig.updateToVariant` 确定检查的版本类型
2. 调用 GitHub API：
   - Beta: `https://api.github.com/repos/gedoor/legado/releases/tags/beta`
   - Official: `https://api.github.com/repos/gedoor/legado/releases/latest`
3. 解析 JSON 响应
4. 过滤匹配当前应用变体的版本
5. 比较版本号（需要大于当前版本）
6. 返回更新信息或抛出"已是最新版本"异常

#### **AppReleaseInfo.kt** (77行)
- `AppReleaseInfo`: 应用发布信息
- `AppVariant`: 应用变体枚举（OFFICIAL, BETA_RELEASE, BETA_RELEASEA, UNKNOWN）
- `GithubRelease`: GitHub Release JSON 映射
- `Asset`: GitHub Asset JSON 映射

**版本解析逻辑**:
```kotlin
// 从文件名解析版本号
val versionName: String = name.split("_").getOrNull(2)?.dropLast(2) ?: ""

// 示例文件名: legado_official_3.99.99.apk
// 版本号: 3.99.99
```

---

## 🔍 Flutter 项目现状分析

### 1. **已有模块**

✅ **helpers 目录存在**: `lib/helpers/`  
✅ **HTTP 模块已实现**: `lib/helpers/http/`  
✅ **Config 模块已实现**: `lib/helpers/config/app_config.dart`  
✅ **package_info_plus 依赖存在**: pubspec.lock 中已记录  

❌ **update 目录不存在**: 需要创建  
❌ **AppConst.appInfo 未实现**: 只有基础常量  
❌ **AppConfig.updateToVariant 未实现**: 需要添加配置项  

### 2. **缺失的依赖**

需要确认 `package_info_plus` 是否在 pubspec.yaml 中声明：

```bash
# 检查命令
grep "package_info_plus" pubspec.yaml
```

### 3. **需要新增的文件**

```
lib/
├── helpers/
│   └── update/                    # 新建目录
│       ├── app_update.dart        # 对应 AppUpdate.kt
│       ├── app_update_github.dart # 对应 AppUpdateGitHub.kt
│       ├── app_release_info.dart  # 对应 AppReleaseInfo.kt
│       └── update.dart            # 统一导出
├── constants/
│   └── app_const.dart             # 需要扩展（添加 appInfo）
└── helpers/config/
    └── app_config.dart            # 需要扩展（添加 updateToVariant）
```

---

## 🎯 Flutter 实现方案

### **方案 A: 完整实现（推荐）**

严格对齐原项目，实现所有功能。

#### **优点**:
- ✅ 功能完整，用户体验一致
- ✅ 支持官方版本和 Beta 版本切换
- ✅ 自动检测更新
- ✅ 严格的版本比较逻辑

#### **缺点**:
- ⚠️ 需要添加 `package_info_plus` 依赖
- ⚠️ 需要实现版本比较逻辑
- ⚠️ iOS/Android 需要处理 APK 下载和安装
- ⚠️ Windows 需要处理 EXE/MSI 下载

#### **实施步骤**:

1. **添加依赖**
   ```yaml
   # pubspec.yaml
   dependencies:
     package_info_plus: ^8.0.0
     url_launcher: ^6.2.0  # 用于打开下载链接
   ```

2. **扩展 AppConst**
   ```dart
   // lib/constants/app_const.dart
   import 'package:package_info_plus/package_info_plus.dart';
   
   class AppConst {
     // ... 现有代码 ...
     
     static PackageInfo? _packageInfo;
     
     /// 应用信息（懒加载）
     static Future<PackageInfo> get packageInfo async {
       _packageInfo ??= await PackageInfo.fromPlatform();
       return _packageInfo!;
     }
     
     /// 当前版本号
     static Future<String> get versionName async {
       final info = await packageInfo;
       return info.version;
     }
     
     /// 应用变体（根据包名判断）
     static Future<AppVariant> get appVariant async {
       final info = await packageInfo;
       if (info.packageName.contains('releaseA')) {
         return AppVariant.betaReleaseA;
       } else if (info.packageName.contains('beta')) {
         return AppVariant.betaRelease;
       } else {
         return AppVariant.official;
       }
     }
   }
   ```

3. **创建 AppVariant 枚举**
   ```dart
   // lib/helpers/update/app_release_info.dart
   
   enum AppVariant {
     official,
     betaRelease,
     betaReleaseA,
     unknown;
   
     bool isBeta() {
       return this == AppVariant.betaRelease || 
              this == AppVariant.betaReleaseA;
     }
   }
   ```

4. **创建数据模型**
   ```dart
   // lib/helpers/update/app_release_info.dart
   
   class AppReleaseInfo {
     final AppVariant appVariant;
     final int createdAt; // 毫秒时间戳
     final String note;
     final String name;
     final String downloadUrl;
     final String assetUrl;
   
     AppReleaseInfo({
       required this.appVariant,
       required this.createdAt,
       required this.note,
       required this.name,
       required this.downloadUrl,
       required this.assetUrl,
     });
   
     /// 从文件名解析版本号
     /// 例如: legado_official_3.99.99.apk → 3.99.99
     String get versionName {
       final parts = name.split('_');
       if (parts.length >= 3) {
         return parts[2].replaceAll('.apk', '');
       }
       return '';
     }
   }
   
   class GithubRelease {
     final List<Asset>? assets;
     final String body;
     final bool isPreRelease;
   
     GithubRelease({
       this.assets,
       required this.body,
       required this.isPreRelease,
     });
   
     factory GithubRelease.fromJson(Map<String, dynamic> json) {
       return GithubRelease(
         assets: (json['assets'] as List?)
             ?.map((e) => Asset.fromJson(e))
             .toList(),
         body: json['body'] as String? ?? '',
         isPreRelease: json['prerelease'] as bool? ?? false,
       );
     }
   
     List<AppReleaseInfo> toAppReleaseInfo() {
       if (assets == null) {
         throw Exception('获取新版本出错');
       }
       return assets!
           .where((asset) => asset.isValid)
           .map((asset) => asset.toAppReleaseInfo(isPreRelease, body))
           .toList();
     }
   }
   
   class Asset {
     final String apkUrl;
     final String contentType;
     final String createdAt;
     final int downloadCount;
     final int id;
     final String name;
     final String state;
     final String url;
   
     Asset({
       required this.apkUrl,
       required this.contentType,
       required this.createdAt,
       required this.downloadCount,
       required this.id,
       required this.name,
       required this.state,
       required this.url,
     });
   
     factory Asset.fromJson(Map<String, dynamic> json) {
       return Asset(
         apkUrl: json['browser_download_url'] as String,
         contentType: json['content_type'] as String,
         createdAt: json['created_at'] as String,
         downloadCount: json['download_count'] as int,
         id: json['id'] as int,
         name: json['name'] as String,
         state: json['state'] as String,
         url: json['url'] as String,
       );
     }
   
     bool get isValid {
       return contentType == 'application/vnd.android.package-archive' &&
              state == 'uploaded';
     }
   
     AppReleaseInfo toAppReleaseInfo(bool preRelease, String note) {
       // 解析 ISO 8601 日期
       final dateTime = DateTime.parse(createdAt);
       final timestamp = dateTime.millisecondsSinceEpoch;
   
       final appVariant = () {
         if (preRelease && name.contains('releaseA')) {
           return AppVariant.betaReleaseA;
         } else if (preRelease && name.contains('release')) {
           return AppVariant.betaRelease;
         } else {
           return AppVariant.official;
         }
       }();
   
       return AppReleaseInfo(
         appVariant: appVariant,
         createdAt: timestamp,
         note: note,
         name: name,
         downloadUrl: apkUrl,
         assetUrl: url,
       );
     }
   }
   ```

5. **创建 AppUpdate 主类**
   ```dart
   // lib/helpers/update/app_update.dart
   
   import 'app_update_github.dart';
   
   class AppUpdate {
     /// GitHub 更新检查器
     static AppUpdateGitHub? get gitHubUpdate => AppUpdateGitHub.instance;
   }
   
   class UpdateInfo {
     final String tagName;
     final String updateLog;
     final String downloadUrl;
     final String fileName;
   
     UpdateInfo({
       required this.tagName,
       required this.updateLog,
       required this.downloadUrl,
       required this.fileName,
     });
   }
   
   abstract class AppUpdateInterface {
     Future<UpdateInfo> check();
   }
   ```

6. **实现 GitHub 更新检查**
   ```dart
   // lib/helpers/update/app_update_github.dart
   
   import 'dart:convert';
   import 'package:http/http.dart' as http;
   
   import '../../constants/app_const.dart';
   import '../config/app_config.dart';
   import 'app_update.dart';
   import 'app_release_info.dart';
   
   class AppUpdateGitHub implements AppUpdateInterface {
     static AppUpdateGitHub? _instance;
     static AppUpdateGitHub get instance => _instance ??= AppUpdateGitHub._();
     factory AppUpdateGitHub() => instance;
   
     AppUpdateGitHub._();
   
     /// 检查的版本变体
     AppVariant get _checkVariant {
       final config = AppConfig.instance.updateToVariant;
       switch (config) {
         case 'official_version':
           return AppVariant.official;
         case 'beta_release_version':
           return AppVariant.betaRelease;
         case 'beta_releaseA_version':
           return AppVariant.betaReleaseA;
         default:
           // TODO: 需要从 AppConst 获取当前变体
           return AppVariant.official;
       }
     }
   
     /// 获取最新 Release
     Future<List<AppReleaseInfo>> _getLatestRelease() async {
       final lastReleaseUrl = _checkVariant.isBeta()
           ? 'https://api.github.com/repos/gedoor/legado/releases/tags/beta'
           : 'https://api.github.com/repos/gedoor/legado/releases/latest';
   
       final response = await http.get(Uri.parse(lastReleaseUrl)).timeout(
             const Duration(seconds: 10),
           );
   
       if (!response.isSuccessful) {
         throw Exception('获取新版本出错(${response.statusCode})');
       }
   
       final body = response.body;
       if (body.isEmpty) {
         throw Exception('获取新版本出错');
       }
   
       try {
         final json = jsonDecode(body) as Map<String, dynamic>;
         final githubRelease = GithubRelease.fromJson(json);
         final releases = githubRelease.toAppReleaseInfo();
         
         // 按创建时间降序排序
         releases.sort((a, b) => b.createdAt.compareTo(a.createdAt));
         
         return releases;
       } catch (e) {
         throw Exception('获取新版本出错: $e');
       }
     }
   
     @override
     Future<UpdateInfo> check() async {
       final currentVersion = await AppConst.versionName;
       final releases = await _getLatestRelease();
   
       // 过滤匹配当前变体的版本
       final matchingReleases = releases
           .where((release) => release.appVariant == _checkVariant)
           .toList();
   
       // 查找第一个版本号大于当前版本的
       for (final release in matchingReleases) {
         if (_compareVersions(release.versionName, currentVersion) > 0) {
           return UpdateInfo(
             tagName: release.versionName,
             updateLog: release.note,
             downloadUrl: release.downloadUrl,
             fileName: release.name,
           );
         }
       }
   
       throw Exception('已是最新版本');
     }
   
     /// 版本号比较
     /// 返回: 1 > 0 = -1 <
     int _compareVersions(String v1, String v2) {
       final parts1 = v1.split('.').map(int.parse).toList();
       final parts2 = v2.split('.').map(int.parse).toList();
   
       final maxLength = parts1.length > parts2.length 
           ? parts1.length 
           : parts2.length;
   
       for (int i = 0; i < maxLength; i++) {
         final p1 = i < parts1.length ? parts1[i] : 0;
         final p2 = i < parts2.length ? parts2[i] : 0;
   
         if (p1 > p2) return 1;
         if (p1 < p2) return -1;
       }
   
       return 0;
     }
   }
   
   extension on http.Response {
     bool get isSuccessful => statusCode >= 200 && statusCode < 300;
   }
   ```

7. **扩展 AppConfig**
   ```dart
   // lib/helpers/config/app_config.dart
   
   class AppConfig {
     // ... 现有代码 ...
   
     // ==================== 更新相关 ====================
   
     /// 更新目标版本类型
     /// "default_version"=默认, "official_version"=官方, 
     /// "beta_release_version"=Beta, "beta_releaseA_version"=BetaA
     String get updateToVariant => 
         prefs.getString('updateToVariant') ?? 'default_version';
     set updateToVariant(String value) => 
         prefs.setString('updateToVariant', value);
   }
   ```

8. **创建统一导出**
   ```dart
   // lib/helpers/update/update.dart
   
   export 'app_update.dart';
   export 'app_update_github.dart';
   export 'app_release_info.dart';
   ```

9. **更新 helpers.dart**
   ```dart
   // lib/helpers/helpers.dart
   
   // ... 现有导出 ...
   export 'update/update.dart';
   ```

---

### **方案 B: 简化实现**

只实现核心的版本检查功能，省略复杂的部分。

#### **优点**:
- ✅ 快速实现
- ✅ 代码量少
- ✅ 易于维护

#### **缺点**:
- ❌ 不支持版本变体切换
- ❌ 简化的版本比较逻辑
- ❌ 不处理 APK 下载安装

#### **适用场景**:
- 初期快速上线
- 只需要基本的更新提示

---

### **方案 C: 暂不实现**

标记为 TODO，后续再实现。

#### **理由**:
- ⚠️ Flutter 跨平台安装包处理复杂
- ⚠️ iOS 不允许侧载 APK
- ⚠️ Windows 需要不同的安装包格式
- ⚠️ 可以依赖应用商店的自动更新机制

---

## 📊 平台适配考虑

### **Android**
- ✅ 可以下载 APK 并触发安装
- ✅ 需要 `REQUEST_INSTALL_PACKAGES` 权限
- ✅ 使用 `Intent.ACTION_VIEW` 打开 APK

### **iOS**
- ❌ 不允许侧载 IPA
- ✅ 只能跳转到 App Store
- ✅ 使用 `url_launcher` 打开 App Store 链接

### **Windows**
- ✅ 可以下载 EXE/MSI
- ✅ 需要用户手动运行安装程序
- ✅ 或使用 `Process.run()` 启动安装

---

## 🎯 推荐实施方案

### **阶段 1: 核心功能实现（推荐立即执行）**

1. ✅ 创建 `lib/helpers/update/` 目录
2. ✅ 实现 `AppVariant` 枚举
3. ✅ 实现数据模型（`AppReleaseInfo`, `GithubRelease`, `Asset`）
4. ✅ 实现 `AppUpdate` 和 `AppUpdateInterface`
5. ✅ 实现 `AppUpdateGitHub.check()` 方法
6. ✅ 添加 `package_info_plus` 依赖
7. ✅ 扩展 `AppConst` 添加版本信息
8. ✅ 扩展 `AppConfig` 添加 `updateToVariant`

**完成度**: 80%（版本检查功能完整）

---

### **阶段 2: 平台适配（可选）**

1. 实现 Android APK 下载和安装
2. 实现 iOS App Store 跳转
3. 实现 Windows EXE 下载

**完成度**: 100%（全平台支持）

---

### **阶段 3: UI 集成（可选）**

1. 创建更新对话框
2. 显示更新日志
3. 提供下载按钮

---

## 📝 实施建议

### **立即执行**:
1. ✅ 采用**方案 A** 实现核心版本检查功能
2. ✅ 严格对齐原项目 API 和数据结构
3. ✅ 添加必要的依赖（`package_info_plus`, `url_launcher`）
4. ✅ 实现版本比较逻辑
5. ✅ 创建完整的文档

### **暂缓执行**:
1. ⏸️ APK/IPA/EXE 下载和安装（需要平台特定代码）
2. ⏸️ UI 对话框（可以由调用方自行实现）

### **标记 TODO**:
```dart
// TODO: 实现 Android APK 下载和自动安装
// TODO: 实现 iOS App Store 跳转
// TODO: 实现 Windows EXE 下载和安装引导
```

---

## 🔗 相关文件清单

### **需要创建的文件**:
- `lib/helpers/update/app_update.dart`
- `lib/helpers/update/app_update_github.dart`
- `lib/helpers/update/app_release_info.dart`
- `lib/helpers/update/update.dart`

### **需要修改的文件**:
- `lib/constants/app_const.dart`（添加版本信息）
- `lib/helpers/config/app_config.dart`（添加 updateToVariant）
- `lib/helpers/helpers.dart`（添加 update 导出）
- `pubspec.yaml`（添加依赖）

### **需要创建的文档**:
- `docs/HELP_UPDATE_TODO_IMPLEMENTATION.md`

---

## ✨ 总结

**推荐**: 采用**方案 A** 分阶段实施

- **阶段 1**（核心功能）: 立即执行，完成版本检查
- **阶段 2**（平台适配）: 根据需要逐步实现
- **阶段 3**（UI 集成）: 由调用方决定

**优势**:
- ✅ 严格对齐原项目
- ✅ 核心功能完整可用
- ✅ 跨平台兼容性好
- ✅ 可扩展性强

**下一步**: 等待用户确认后开始实施阶段 1。
