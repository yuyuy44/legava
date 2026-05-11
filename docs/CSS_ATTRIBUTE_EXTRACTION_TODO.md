# CSS 属性提取功能缺失说明

**日期**: 2026-04-25  
**状态**: ⏳ 待实现  
**优先级**: P1（高优先级）

---

## 📋 问题描述

### 当前行为

```dart
// 当前实现
analyzer.getString('@css:a[href]');
// 返回：<a href="/page/1">链接</a> 的文本内容 "链接"
```

### 期望行为（阅读 APP 书源规则）

```dart
// 正确的书源规则语法
analyzer.getString('@css:a@href');
// 应该返回："/page/1"（href 属性的值）

analyzer.getString('@css:img@src');
// 应该返回："https://example.com/image.jpg"（src 属性的值）

analyzer.getString('@css:.title@text');
// 应该返回："标题文本"（明确指定提取文本）

analyzer.getString('@css:#content@html');
// 应该返回："<p>HTML 内容</p>"（HTML 源码）
```

---

## 🔍 原项目实现分析

### 阅读 APP 书源规则语法

根据搜索结果，阅读 APP 的书源规则使用 `@` 分隔符来指定要提取的属性：

| 语法 | 说明 | 示例 |
|------|------|------|
| `选择器@text` | 提取文本内容 | `.title@text` |
| `选择器@href` | 提取 href 属性 | `a@href` |
| `选择器@src` | 提取 src 属性 | `img@src` |
| `选择器@html` | 提取 HTML 源码 | `#content@html` |
| `选择器@alt` | 提取 alt 属性 | `img@alt` |
| `选择器` | 默认提取文本 | `.title` |

### 完整规则示例

```
class.odd.0@tag.a.0@text|tag.dd.0@tag.h1@text#全文阅读
```

解析：
1. `class.odd.0` - 选择 class="odd" 的第 0 个元素
2. `@tag.a.0` - 在其中选择第 0 个 `<a>` 标签
3. `@text` - 提取文本内容
4. `|` - 或者
5. `tag.dd.0@tag.h1@text` - 另一种选择方式
6. `#全文阅读` - 正则替换

---

## 💡 实施方案

### 方案 A：在 SourceRule 中解析属性后缀

**修改文件**: `lib/models/analyze_rule/source_rule.dart`

**实现思路**:
```dart
class SourceRule {
  String rule;           // CSS 选择器部分
  String? attribute;     // 属性名（text、href、src、html 等）
  
  void _parseRule(String ruleStr) {
    // 检查是否有 @属性名 后缀
    final attrPattern = RegExp(r'@(\w+)$');
    final match = attrPattern.firstMatch(ruleStr);
    
    if (match != null) {
      attribute = match.group(1);
      rule = ruleStr.substring(0, match.start);
    } else {
      attribute = 'text'; // 默认提取文本
      rule = ruleStr;
    }
  }
}
```

**优点**:
- ✅ 符合原项目设计
- ✅ 易于理解和使用
- ✅ 可以扩展到更多属性

**缺点**:
- ⚠️ 需要修改 SourceRule 解析逻辑
- ⚠️ 需要修改 AnalyzeByJSoup 以支持属性提取

### 方案 B：在 AnalyzeByJSoup 中处理

**修改文件**: `lib/models/analyze_rule/analyze_by_jsoup.dart`

**实现思路**:
```dart
String? getString(String rule) {
  // 解析规则中的 @属性名
  final parts = rule.split('@');
  final selector = parts[0];
  final attr = parts.length > 1 ? parts[1] : 'text';
  
  final elements = _getResult(selector);
  if (elements == null || elements.isEmpty) return null;
  
  switch (attr.toLowerCase()) {
    case 'text':
      return elements.map((e) => e.text.trim()).join('\n');
    case 'href':
      return elements.map((e) => e.attributes['href']).where((h) => h != null).join('\n');
    case 'src':
      return elements.map((e) => e.attributes['src']).where((s) => s != null).join('\n');
    case 'html':
      return elements.map((e) => e.outerHtml).join('\n');
    case 'innerhtml':
      return elements.map((e) => e.innerHtml).join('\n');
    default:
      // 自定义属性
      return elements.map((e) => e.attributes[attr]).where((v) => v != null).join('\n');
  }
}
```

**优点**:
- ✅ 实现简单
- ✅ 不影响其他模块
- ✅ 易于扩展新属性

**缺点**:
- ⚠️ 只适用于 CSS 选择器
- ⚠️ XPath 和 JSONPath 需要单独处理

---

## 🎯 推荐方案

**采用方案 B**，在 `AnalyzeByJSoup.getString()` 中处理属性提取。

**理由**:
1. **最小改动**: 只需修改一个方法
2. **向后兼容**: 不指定属性时默认提取文本
3. **易于测试**: 可以独立测试各种属性提取
4. **可扩展**: 轻松添加新的属性类型

---

## 📝 实施步骤

### Step 1: 修改 AnalyzeByJSoup.getString()

```dart
String? getString(String rule) {
  // 解析 @属性名 后缀
  String selector = rule;
  String attribute = 'text'; // 默认
  
  final atIndex = rule.lastIndexOf('@');
  if (atIndex > 0) {
    final possibleAttr = rule.substring(atIndex + 1).toLowerCase();
    // 检查是否是合法的属性名
    if (['text', 'href', 'src', 'html', 'innerhtml', 'alt', 'title'].contains(possibleAttr)) {
      attribute = possibleAttr;
      selector = rule.substring(0, atIndex);
    }
  }
  
  final elements = _getResult(selector);
  if (elements == null || elements.isEmpty) return null;
  
  // 根据属性名提取对应的值
  return _extractAttribute(elements, attribute);
}

String? _extractAttribute(List<html.Element> elements, String attribute) {
  switch (attribute) {
    case 'text':
      final texts = elements
          .map((e) => e.text.trim())
          .where((t) => t.isNotEmpty)
          .toList();
      return texts.isEmpty ? null : texts.join('\n');
      
    case 'href':
      final hrefs = elements
          .map((e) => e.attributes['href'])
          .where((h) => h != null && h.isNotEmpty)
          .toList();
      return hrefs.isEmpty ? null : hrefs.join('\n');
      
    case 'src':
      final srcs = elements
          .map((e) => e.attributes['src'])
          .where((s) => s != null && s.isNotEmpty)
          .toList();
      return srcs.isEmpty ? null : srcs.join('\n');
      
    case 'html':
      final htmls = elements
          .map((e) => e.outerHtml)
          .where((h) => h.isNotEmpty)
          .toList();
      return htmls.isEmpty ? null : htmls.join('\n');
      
    case 'innerhtml':
      final innerHtmls = elements
          .map((e) => e.innerHtml)
          .where((h) => h.isNotEmpty)
          .toList();
      return innerHtmls.isEmpty ? null : innerHtmls.join('\n');
      
    default:
      // 自定义属性
      final values = elements
          .map((e) => e.attributes[attribute])
          .where((v) => v != null && v.isNotEmpty)
          .toList();
      return values.isEmpty ? null : values.join('\n');
  }
}
```

### Step 2: 添加单元测试

```dart
test('Extract href attribute', () {
  final html = '<a href="/page/1">链接</a>';
  analyzer.setContent(html);
  
  final result = analyzer.getString('@css:a@href');
  expect(result, equals('/page/1'));
});

test('Extract src attribute', () {
  final html = '<img src="https://example.com/img.jpg" />';
  analyzer.setContent(html);
  
  final result = analyzer.getString('@css:img@src');
  expect(result, equals('https://example.com/img.jpg'));
});

test('Extract html content', () {
  final html = '<div><p>段落</p></div>';
  analyzer.setContent(html);
  
  final result = analyzer.getString('@css:div@html');
  expect(result, contains('<p>段落</p>'));
});

test('Default to text extraction', () {
  final html = '<div class="title">标题</div>';
  analyzer.setContent(html);
  
  // 不指定属性，默认提取文本
  final result = analyzer.getString('@css:.title');
  expect(result, equals('标题'));
});
```

### Step 3: 更新文档

- 更新 [COMPLETION_ANALYSIS_REPORT.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/COMPLETION_ANALYSIS_REPORT.md)
- 添加属性提取功能说明
- 提供使用示例

---

## 🔗 相关文件

- [analyze_by_jsoup.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/analyze_rule/analyze_by_jsoup.dart) - 需要修改
- [source_rule.dart](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/lib/models/analyze_rule/source_rule.dart) - 可能需要修改
- [TEST_PROGRESS_REPORT.md](file://c:/Users/yuyuy/Desktop/legado/legado_flutter/docs/TEST_PROGRESS_REPORT.md) - 已记录此问题

---

## 📊 影响范围

**受影响的模块**:
- ✅ AnalyzeByJSoup - 需要修改 `getString()` 方法
- ⚠️ AnalyzeByXPath - 可能需要类似处理
- ⚠️ AnalyzeByJSONPath - 可能需要类似处理
- ✅ 所有使用 CSS 选择器的书源规则

**向后兼容性**:
- ✅ 完全兼容现有代码
- ✅ 不指定属性时行为不变（默认提取文本）

---

**总结**: CSS 属性提取功能是阅读 APP 书源规则的核心特性之一，当前实现的缺失会导致大量书源无法正常工作。建议优先实现此功能。
