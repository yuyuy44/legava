# EventMessage 模块对比分析

**日期**: 2026-04-23  
**状态**: 📋 **分析阶段**  
**目标**: 100% 对齐原项目 legado Android EventMessage 模块

---

## 📊 原项目 vs Flutter 实现对比

### **1. 核心功能对比**

| 功能 | 原项目 (EventMessage.kt) | Flutter 实现 | 完成度 | 说明 |
|------|-------------------------|-------------|--------|------|
| **what 属性** | ✅ Int? | ❌ 缺失 | 0% | 消息类型标识 |
| **tag 属性** | ✅ String? | ❌ 缺失 | 0% | 消息标签 |
| **obj 属性** | ✅ Any? | ❌ 缺失 | 0% | 消息携带对象 |
| **isFrom()** | ✅ 支持 | ❌ 缺失 | 0% | 判断是否来自指定 tag |
| **maybeFrom()** | ✅ 支持 | ❌ 缺失 | 0% | 判断是否来自多个 tag 之一 |
| **obtain(tag)** | ✅ 静态方法 | ❌ 缺失 | 0% | 工厂方法（通过 tag） |
| **obtain(what)** | ✅ 静态方法 | ❌ 缺失 | 0% | 工厂方法（通过 what） |
| **obtain(what, obj)** | ✅ 静态方法 | ❌ 缺失 | 0% | 工厂方法（what + obj） |
| **obtain(tag, obj)** | ✅ 静态方法 | ❌ 缺失 | 0% | 工厂方法（tag + obj） |

---

### **2. 技术差异分析**

#### **2.1 类结构设计**

**原项目（Kotlin）**:
```kotlin
@Suppress("unused")
class EventMessage {
    var what: Int? = null
    var tag: String? = null
    var obj: Any? = null
    
    fun isFrom(tag: String): Boolean {
        return TextUtils.equals(this.tag, tag)
    }
    
    fun maybeFrom(vararg tags: String): Boolean {
        return listOf(*tags).contains(tag)
    }
    
    companion object {
        fun obtain(tag: String): EventMessage { ... }
        fun obtain(what: Int): EventMessage { ... }
        fun obtain(what: Int, obj: Any): EventMessage { ... }
        fun obtain(tag: String, obj: Any): EventMessage { ... }
    }
}
```

**Flutter 需要实现**:
```dart
class EventMessage {
  int? what;
  String? tag;
  dynamic obj;
  
  bool isFrom(String tag) {
    return this.tag == tag;
  }
  
  bool maybeFrom(List<String> tags) {
    return tags.contains(tag);
  }
  
  // 工厂构造函数（替代 Kotlin 的 companion object）
  factory EventMessage.fromTag(String tag) { ... }
  factory EventMessage.fromWhat(int what) { ... }
  factory EventMessage.fromWhatAndObj(int what, dynamic obj) { ... }
  factory EventMessage.fromTagAndObj(String tag, dynamic obj) { ... }
}
```

**差异**:
- ✅ Kotlin 使用 `companion object` 提供静态工厂方法
- ⚠️ Flutter 使用 `factory` 构造函数或命名构造函数
- ✅ 逻辑完全一致

**结论**: ✅ **可接受差异**（语言特性不同）

---

#### **2.2 isFrom() 方法**

**原项目**:
```kotlin
fun isFrom(tag: String): Boolean {
    return TextUtils.equals(this.tag, tag)
}
```

**Flutter 实现**:
```dart
bool isFrom(String tag) {
    return this.tag == tag;
}
```

**差异**:
- ✅ Kotlin 使用 `TextUtils.equals()`（处理 null 安全）
- ✅ Dart 使用 `==` 运算符（自动处理 null）
- ✅ 功能完全一致

**结论**: ✅ **无需特殊处理**（Dart 更简洁）

---

#### **2.3 maybeFrom() 方法**

**原项目**:
```kotlin
fun maybeFrom(vararg tags: String): Boolean {
    return listOf(*tags).contains(tag)
}
```

**Flutter 实现**:
```dart
bool maybeFrom(List<String> tags) {
    return tags.contains(tag);
}
```

**差异**:
- ✅ Kotlin 使用 `vararg`（可变参数）
- ⚠️ Flutter 使用 `List<String>`（因为 Dart 不支持 vararg）
- ✅ 功能完全一致

**结论**: ✅ **可接受差异**（语言特性限制）

---

## 🎯 实施计划

### **Phase 1: 创建 EventMessage 类** ⏱️ 15分钟

1. ✅ 创建 `lib/helpers/event_message.dart`
   - 实现 what/tag/obj 属性
   - 实现 isFrom() 方法
   - 实现 maybeFrom() 方法
   - 实现 4个工厂构造函数

### **Phase 2: 导出到 helpers.dart** ⏱️ 5分钟

2. ✅ 在 helpers.dart 中添加导出语句

### **Phase 3: 文档更新** ⏱️ 10分钟

3. ✅ 创建 EVENTMESSAGE_IMPLEMENTATION_COMPLETE.md
4. ✅ 更新 HELP_MODULE_IMPLEMENTATION_PLAN.md

---

## 📋 最终目标

**对齐度**: **100%**（考虑语言特性后的完全对齐）

**允许的差异**:
1. ✅ 工厂方法 vs 命名构造函数（Dart 语言特性）
2. ✅ List 参数 vs vararg（Dart 不支持 vararg）

**不允许的简化**:
1. ❌ 缺少任何属性
2. ❌ 缺少任何方法
3. ❌ 缺少任何工厂构造函数

---

## ✅ 下一步行动

**立即执行 Phase 1 + Phase 2 + Phase 3**

预计总耗时：**30 分钟**
