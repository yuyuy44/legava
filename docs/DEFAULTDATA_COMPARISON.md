# DefaultData 模块对比分析

**日期**: 2026-04-23  
**状态**: 📋 **分析阶段**  
**目标**: 100% 对齐原项目 legado Android DefaultData 模块

---

## 📊 原项目 vs Flutter 实现对比

### **1. 核心功能对比**

| 功能 | 原项目 (DefaultData.kt) | Flutter 实现 | 完成度 | 说明 |
|------|------------------------|-------------|--------|------|
| **upVersion()** | ✅ 支持 | ⏸️ 未实现 | 0% | 版本升级数据处理 |
| **httpTTS** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认 HTTP TTS 数据 |
| **readConfigs** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认阅读配置 |
| **txtTocRules** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认 TXT 目录规则 |
| **themeConfigs** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认主题配置 |
| **rssSources** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认 RSS 源 |
| **coverRule** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认封面规则 |
| **dictRules** | ✅ lazy加载 | ❌ 缺失 | 0% | 默认词典规则 |
| **keyboardAssists** | ✅ lazy加载 | ⚠️ 部分实现 | 50% | 默认键盘辅助（已在数据库初始化中使用） |
| **importDefaultHttpTTS()** | ✅ 支持 | ❌ 缺失 | 0% | 导入默认 HTTP TTS |
| **importDefaultTocRules()** | ✅ 支持 | ❌ 缺失 | 0% | 导入默认 TXT 目录规则 |
| **importDefaultRssSources()** | ✅ 支持 | ❌ 缺失 | 0% | 导入默认 RSS 源 |
| **importDefaultDictRules()** | ✅ 支持 | ❌ 缺失 | 0% | 导入默认词典规则 |

---

### **2. 资源文件对比**

#### **原项目 assets/defaultData/ 文件列表**

| 文件名 | 大小 | 用途 | Flutter 是否有 |
|--------|------|------|---------------|
| bookSources.json | 5.2KB | 默认书源 | ❌ 缺失 |
| coverRule.json | 0.1KB | 封面规则 | ❌ 缺失 |
| dictRules.json | 0.8KB | 词典规则 | ❌ 缺失 |
| directLinkUpload.json | 1.0KB | 直链上传配置 | ❌ 缺失 |
| httpTTS.json | 3.2KB | HTTP TTS 配置 | ❌ 缺失 |
| keyboardAssists.json | 2.2KB | 键盘辅助配置 | ✅ 已存在 |
| readConfig.json | 2.5KB | 阅读配置 | ❌ 缺失 |
| rssSources.json | 1.3KB | RSS 源配置 | ❌ 缺失 |
| themeConfig.json | 0.8KB | 主题配置 | ❌ 缺失 |
| txtTocRule.json | 9.0KB | TXT 目录规则 | ❌ 缺失 |

**总计**: 10个文件，Flutter 仅有 1个（keyboardAssists.json）

---

### **3. 技术差异分析**

#### **3.1 数据加载方式**

**原项目（Kotlin）**:
```kotlin
val httpTTS: List<HttpTTS> by lazy {
    val json = String(
        appCtx.assets.open("defaultData${File.separator}httpTTS.json")
            .readBytes()
    )
    HttpTTS.fromJsonArray(json).getOrElse {
        emptyList()
    }
}
```

**Flutter 需要实现**:
```dart
static List<HttpTts>? _httpTts;

static Future<List<HttpTts>> get httpTts async {
    if (_httpTts != null) return _httpTts!;
    
    final jsonString = await rootBundle.loadString(
        'assets/defaultData/httpTTS.json'
    );
    
    final List<dynamic> jsonList = jsonDecode(jsonString);
    _httpTts = jsonList.map((e) => HttpTts.fromJson(e)).toList();
    
    return _httpTts!;
}
```

**差异**:
- ✅ Kotlin 使用 `lazy` 委托（同步）
- ⚠️ Flutter 必须使用 `async/await`（异步，因为资源加载是异步的）
- ✅ 逻辑完全一致

**结论**: ✅ **可接受差异**（平台限制）

---

#### **3.2 upVersion() 方法**

**原项目**:
```kotlin
fun upVersion() {
    if (LocalConfig.versionCode < AppConst.appInfo.versionCode) {
        Coroutine.async {
            if (LocalConfig.needUpHttpTTS) {
                importDefaultHttpTTS()
            }
            if (LocalConfig.needUpTxtTocRule) {
                importDefaultTocRules()
            }
            if (LocalConfig.needUpRssSources) {
                importDefaultRssSources()
            }
            if (LocalConfig.needUpDictRule) {
                importDefaultDictRules()
            }
        }.onError {
            it.printOnDebug()
        }
    }
}
```

**Flutter 需要实现**:
```dart
static Future<void> upVersion() async {
    final currentVersion = await LocalConfig.getVersionCode();
    final appVersion = AppConst.appInfo.versionCode;
    
    if (currentVersion < appVersion) {
        try {
            if (await LocalConfig.needUpHttpTts) {
                await importDefaultHttpTts();
            }
            if (await LocalConfig.needUpTxtTocRule) {
                await importDefaultTocRules();
            }
            if (await LocalConfig.needUpRssSources) {
                await importDefaultRssSources();
            }
            if (await LocalConfig.needUpDictRule) {
                await importDefaultDictRules();
            }
            
            // 更新版本号
            await LocalConfig.setVersionCode(appVersion);
        } catch (e) {
            AppLog().put('DefaultData.upVersion 错误: $e');
        }
    }
}
```

**差异**:
- ✅ Kotlin 使用 `Coroutine.async`（协程）
- ⚠️ Flutter 使用 `async/await`（Future）
- ✅ 逻辑完全一致

**结论**: ✅ **可接受差异**（平台限制）

---

#### **3.3 导入默认数据方法**

**原项目**:
```kotlin
fun importDefaultHttpTTS() {
    appDb.httpTTSDao.deleteDefault()
    appDb.httpTTSDao.insert(*httpTTS.toTypedArray())
}
```

**Flutter 需要实现**:
```dart
static Future<void> importDefaultHttpTts() async {
    final db = AppDatabase.instance;
    
    // 删除默认数据
    await db.httpTtsDao.deleteDefault();
    
    // 插入新数据
    final data = await httpTts;
    for (final item in data) {
        await db.httpTtsDao.insert(item);
    }
}
```

**差异**:
- ✅ Kotlin 使用变长参数 `*httpTTS.toTypedArray()`
- ⚠️ Flutter 需要循环插入（Drift 不支持变长参数）
- ✅ 逻辑完全一致

**结论**: ✅ **可接受差异**（ORM 库限制）

---

## 🎯 实施计划

### **Phase 1: 复制资源文件** ⏱️ 10分钟

1. ✅ 从原项目复制所有 JSON 文件到 Flutter assets/defaultData/
   - bookSources.json
   - coverRule.json
   - dictRules.json
   - directLinkUpload.json
   - httpTTS.json
   - readConfig.json
   - rssSources.json
   - themeConfig.json
   - txtTocRule.json

### **Phase 2: 创建 DefaultData 类** ⏱️ 40分钟

2. ✅ 创建 `lib/helpers/default_data.dart`
   - 实现所有 lazy getter（改为 async）
   - 实现 upVersion() 方法
   - 实现 4个 importDefault 方法
   - 添加错误处理

### **Phase 3: 集成到 main.dart** ⏱️ 10分钟

3. ✅ 在 main.dart 的 _initAsyncTasks 中调用 DefaultData.upVersion()

### **Phase 4: 单元测试** ⏱️ 20分钟

4. ✅ 创建测试文件验证数据加载
5. ✅ 验证 upVersion() 逻辑

### **Phase 5: 文档更新** ⏱️ 10分钟

6. ✅ 创建 DEFAULTDATA_IMPLEMENTATION_COMPLETE.md
7. ✅ 更新 HELP_MODULE_SECONDARY_CHECK.md

---

## 📋 最终目标

**对齐度**: **100%**（考虑平台限制后的完全对齐）

**允许的差异**:
1. ✅ 异步 vs 同步（Flutter 资源加载必须异步）
2. ✅ 循环插入 vs 变长参数（Drift ORM 限制）

**不允许的简化**:
1. ❌ 缺少任何默认数据文件
2. ❌ 缺少任何 getter 或方法
3. ❌ 缺少错误处理

---

## ✅ 下一步行动

**立即执行 Phase 1 + Phase 2 + Phase 3 + Phase 4 + Phase 5**

预计总耗时：**1.5 小时**
