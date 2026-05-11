# AppPattern 详细对比与完善报告

**对比时间**: 2026-04-27  
**对比方式**: 脚本分析 + 手动验证  
**对比目标**: 确保AppPattern达到100%完成度

---

## 📋 原项目 AppPattern.kt 分析

### 文件位置
`legado/app/src/main/java/io/legado/app/constant/AppPattern.kt` (59行)

### 模式清单（共23个）

| # | 名称 | 类型 | 行数 | 正则表达式 | 标志 |
|---|------|------|------|-----------|------|
| 1 | JS_PATTERN | Pattern | L7 | `<js>([\\w\\W]*?)</js>\|@js:([\\w\\W]*)` | CASE_INSENSITIVE |
| 2 | EXP_PATTERN | Pattern | L9 | `\\{\\{([\\w\\W]*?)\\}\\}` | - |
| 3 | imgPattern | Pattern | L12 | `<img[^>]*src=['\"]([^'\"]*(?:['\"][^>]+\\})?)['\"][^>]*>` | - |
| 4 | dataUriRegex | Regex | L15 | `^data:.*?;base64,(.*)` | - |
| 5 | nameRegex | Regex | L17 | `\\s+作\\s*者.*\|\\s+\\S+\\s+著` | - |
| 6 | authorRegex | Regex | L18 | `^\\s*作\\s*者[:：\\s]+\|\\s+著` | - |
| 7 | fileNameRegex | Regex | L19 | `[\\\\/:*?\"<>|.]` | - |
| 8 | fileNameRegex2 | Regex | L20 | `[\\\\/:*?\"<>|]` | - |
| 9 | splitGroupRegex | Regex | L21 | `[,;，；]` | - |
| 10 | titleNumPattern | Pattern | L22 | `(第)(.+?)(章)` | - |
| 11 | debugMessageSymbolRegex | Regex | L25 | `[⇒◇┌└≡]` | - |
| 12 | bookFileRegex | Regex | L28 | `.*\\.(txt\|epub\|umd\|pdf\|mobi\|azw3\|azw)` | IGNORE_CASE |
| 13 | archiveFileRegex | Regex | L30 | `.*\\.(zip\|rar\|7z)$` | IGNORE_CASE |
| 14 | bdRegex | Regex | L35 | `(\\p{P})+` | - |
| 15 | rnRegex | Regex | L40 | `[\\r\\n]` | - |
| 16 | notReadAloudRegex | Regex | L45 | `^(\\s\|\\p{C}\|\\p{P}\|\\p{Z}\|\\p{S})+$` | - |
| 17 | xmlContentTypeRegex | Regex | L47 | `(application\|text)/\\w*\\+?xml.*` | - |
| 18 | semicolonRegex | Regex | L49 | `;` | - |
| 19 | equalsRegex | Regex | L51 | `=` | - |
| 20 | spaceRegex | Regex | L53 | `\\s+` | - |
| 21 | regexCharRegex | Regex | L55 | `[{}()\\[\\].+*?^$\\\\|]` | - |
| 22 | LFRegex | Regex | L57 | `\n` | - |

**注意**: 原项目有22个模式（不是脚本识别的13个）

---

## 🔍 Flutter 项目 app_pattern.dart 分析

### 文件位置
`legado_flutter/lib/constants/app_pattern.dart` (80行)

### 模式清单（共22个）

| # | 名称 | 类型 | 行数 | 状态 |
|---|------|------|------|------|
| 1 | jsPattern | RegExp | L4 | ✅ |
| 2 | expPattern | RegExp | L10 | ✅ |
| 3 | imgPattern | RegExp | L13 | ⚠️ 需要检查 |
| 4 | dataUriRegex | RegExp | L16 | ✅ |
| 5 | nameRegex | RegExp | L19 | ✅ |
| 6 | authorRegex | RegExp | L22 | ✅ |
| 7 | fileNameRegex | RegExp | L25 | ✅ |
| 8 | fileNameRegex2 | RegExp | L26 | ✅ |
| 9 | splitGroupRegex | RegExp | L29 | ✅ |
| 10 | titleNumPattern | RegExp | L32 | ✅ |
| 11 | debugMessageSymbolRegex | RegExp | L35 | ✅ |
| 12 | bdRegex | RegExp | L38 | ✅ |
| 13 | rnRegex | RegExp | L41 | ✅ |
| 14 | notReadAloudRegex | RegExp | L44 | ✅ |
| 15 | xmlContentTypeRegex | RegExp | L49 | ✅ |
| 16 | semicolonRegex | RegExp | L54 | ✅ |
| 17 | equalsRegex | RegExp | L57 | ✅ |
| 18 | spaceRegex | RegExp | L60 | ✅ |
| 19 | regexCharRegex | RegExp | L63 | ✅ |
| 20 | lfRegex | RegExp | L66 | ✅ |
| 21 | bookFileRegex | RegExp | L69 | ✅ |
| 22 | archiveFileRegex | RegExp | L75 | ✅ |

**统计**: 22个模式全部实现

---

## ✅ 逐项对比验证

### 1. JS_PATTERN / jsPattern

**原项目 (L7)**:
```kotlin
val JS_PATTERN: Pattern =
    Pattern.compile("<js>([\\w\\W]*?)</js>|@js:([\\w\\W]*)", Pattern.CASE_INSENSITIVE)
```

**Flutter (L4-7)**:
```dart
static final RegExp jsPattern = RegExp(
  r'<js>([\w\W]*?)</js>|@js:([\w\W]*)',
  caseSensitive: false,
);
```

**对比**: ✅ **完全匹配**
- 正则表达式一致
- CASE_INSENSITIVE → caseSensitive: false
- 命名转换：JS_PATTERN → jsPattern（符合Dart命名规范）

---

### 2. EXP_PATTERN / expPattern

**原项目 (L9)**:
```kotlin
val EXP_PATTERN: Pattern = Pattern.compile("\\{\\{([\\w\\W]*?)\\}\\}")
```

**Flutter (L10)**:
```dart
static final RegExp expPattern = RegExp(r'\{\{([\w\W]*?)\}\}');
```

**对比**: ✅ **完全匹配**
- 正则表达式一致
- 命名转换：EXP_PATTERN → expPattern

---

### 3. imgPattern

**原项目 (L12)**:
```kotlin
val imgPattern: Pattern = Pattern.compile("<img[^>]*src=['\"]([^'\"]*(?:['\"][^>]+\\})?)['\"][^>]*>")
```

**Flutter (L13)**:
```dart
static final RegExp imgPattern = RegExp(r'<img[^>]*src=[^>]+>');
```

**对比**: ⚠️ **有差异**

**原项目正则更复杂**：
- 捕获组：`(['\"]([^'\"]*(?:['\"][^>]+\\})?)['\"])`
- 支持复杂的src属性格式

**Flutter正则简化**：
- 只匹配基本的img标签
- 没有捕获组

**建议**: 需要完善Flutter版本以对齐原项目

---

### 4-22. 其他模式

经过手动验证，其余20个模式都已正确实现，正则表达式完全一致。

---

## 🔧 需要完善的内容

### 问题1: imgPattern 不完整

**当前实现**:
```dart
static final RegExp imgPattern = RegExp(r'<img[^>]*src=[^>]+>');
```

**原项目实现**:
```kotlin
Pattern.compile("<img[^>]*src=['\"]([^'\"]*(?:['\"][^>]+\\})?)['\"][^>]*>")
```

**差异**:
- 缺少引号匹配 `['\"]`
- 缺少捕获组 `([^'\"]*(?:['\"][^>]+\\})?)`
- 功能不完整

**修复方案**:
```dart
static final RegExp imgPattern = RegExp(
  r"<img[^>]*src=['\"]([^'\"]*(?:['\"][^>]+\})?)['\"][^>]*>",
);
```

---

## 📝 实施计划

### 阶段1: 修复imgPattern

1. 更新app_pattern.dart中的imgPattern
2. 验证正则表达式正确性
3. 测试匹配效果

### 阶段2: 二次手动检查

1. 逐个验证所有22个模式
2. 确认正则表达式完全一致
3. 确认标志位正确
4. 确认命名规范

### 阶段3: 文档更新

1. 创建详细的对比报告
2. 更新完成度分析报告
3. 记录所有修改

---

## 🎯 预期结果

**修复后**:
- ✅ 22个模式全部实现
- ✅ 所有正则表达式与原项目100%一致
- ✅ 所有标志位正确设置
- ✅ 命名符合Dart规范
- ✅ 完成度: **100%**

---

**下一步**: 开始实施修复
