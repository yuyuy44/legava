# Res 模块自动化脚本使用说明

## 📋 概述

本脚本从原项目 Android XML 资源文件自动生成 Flutter Dart 代码，严格保持目录结构和名称与原项目一致。

**对应关系**：
- `legado/app/src/main/res/values/strings.xml` → `lib/res/strings/app_strings.dart`
- `legado/app/src/main/res/values/colors.xml` → `lib/res/colors/app_colors.dart`
- `legado/app/src/main/res/values/dimens.xml` → `lib/res/dimens/app_dimens.dart`
- `legado/app/src/main/res/values/arrays.xml` → `lib/res/arrays/app_arrays.dart`

---

## 🚀 快速开始

### 1. 运行脚本

```bash
cd c:\Users\yuyuy\Desktop\legado\legado_flutter
python scripts/generate_res_from_xml.py
```

### 2. 验证编译

```bash
flutter analyze lib/res/
```

预期输出：`No issues found!`

### 3. 使用生成的资源

```dart
import '../../res/res.dart'; // 导入所有资源

// 使用字符串
String title = AppStrings.appName;

// 使用颜色
Color primary = AppColors.primary;

// 使用尺寸
double margin = AppDimens.activityHorizontalMargin;

// 使用数组
List<String> types = AppArrays.bookType;
```

---

## 📊 生成统计

| 资源类型 | 数量 | 文件路径 |
|---------|------|----------|
| 字符串 | 159 个 | `lib/res/strings/app_strings.dart` |
| 颜色 | 68 个 | `lib/res/colors/app_colors.dart` |
| 尺寸 | 26 个 | `lib/res/dimens/app_dimens.dart` |
| 数组 | 26 个 | `lib/res/arrays/app_arrays.dart` |
| **总计** | **279 个** | - |

---

## 🔧 技术细节

### 1. 命名转换规则

**snake_case → camelCase**：
```
all_source → allSource
dialog_cancel → dialogCancel
app_name → appName
```

### 2. 颜色值转换

**Android XML → Dart Color**：
```xml
<!-- 原项目 colors.xml -->
<color name="primary">#FF578FCC</color>
<color name="error">#EB4333</color>
```

```dart
// 生成的 Dart 代码
static const Color primary = Color(0xFFFF578FCC);  // ARGB
static const Color error = Color(0xFFEB4333);      // RGB → ARGB (自动添加 FF)
```

**特殊情况**：
- 资源引用（如 `@color/md_light_blue_600`）会标记为 TODO，需要手动处理

### 3. 字符串转义

**特殊字符处理**：
```
' → \'          # 单引号
" → \"          # 双引号
\ → \\          # 反斜杠
\n → \\n        # 换行符
\t → \\t        # 制表符
$ → \$          # 美元符号（避免字符串插值）
```

**格式化占位符**：
```
%d, %s, %f      # 保持不变（Dart 中 % 不是特殊字符）
%1$d, %1$s      # $ 转义为 \$，避免被解析为变量
```

示例：
```dart
// 原 XML: "Version %s"
static const String versionName = 'Version %s';

// 原 XML: "respondTime: %1$d ms"
static const String respondTime = 'respondTime: %1\$d ms';
```

### 4. 尺寸单位转换

**dp/sp → double**：
```xml
<!-- 原项目 dimens.xml -->
<dimen name="activity_horizontal_margin">16dp</dimen>
<dimen name="font_size_normal">14sp</dimen>
```

```dart
// 生成的 Dart 代码
static const double activityHorizontalMargin = 16;  // dp → 数值
static const double fontSizeNormal = 14;            // sp → 数值
```

**注意**：Flutter 中使用逻辑像素，无需区分 dp/sp，统一为 double 数值。

### 5. 数组类型推断

**string-array → List\<String\>**：
```xml
<string-array name="book_type">
    <item>Text</item>
    <item>Audio</item>
</string-array>
```

```dart
static const List<String> bookType = [
    'Text',
    'Audio',
];
```

**integer-array → List\<int\>**：
```xml
<integer-array name="some_array">
    <item>1</item>
    <item>2</item>
</integer-array>
```

```dart
static const List<int> someArray = [
    1,
    2,
];
```

---

## ⚠️ 注意事项

### 1. 不要手动修改生成的文件

所有生成的文件头部都有注释：
```dart
/// 注意：此文件由 scripts/generate_res_from_xml.py 自动生成，请勿手动修改
/// 如需修改，请编辑原项目 XML 文件后重新运行脚本
```

**正确做法**：
1. 修改原项目 XML 文件（`legado/app/src/main/res/values/*.xml`）
2. 重新运行脚本
3. 提交生成的 Dart 文件

### 2. 资源引用的处理

某些颜色值引用了其他资源：
```xml
<color name="primary">@color/md_light_blue_600</color>
```

脚本会生成 TODO 注释：
```dart
// TODO: 手动处理资源引用 @color/md_light_blue_600
// static const Color primary = Colors.black; // 默认值
```

**处理方法**：
- 查找原项目中 `md_light_blue_600` 的实际值
- 手动替换为对应的十六进制颜色值

### 3. 跨平台兼容性

生成的代码完全跨平台兼容：
- ✅ iOS
- ✅ Android
- ✅ Windows
- ✅ macOS
- ✅ Linux
- ✅ Web

---

## 🔄 同步流程

当原项目更新资源文件时：

### 步骤 1：拉取最新代码

```bash
cd c:\Users\yuyuy\Desktop\legado\legado
git pull
```

### 步骤 2：运行生成脚本

```bash
cd c:\Users\yuyuy\Desktop\legado\legado_flutter
python scripts/generate_res_from_xml.py
```

### 步骤 3：验证编译

```bash
flutter analyze lib/res/
```

### 步骤 4：检查差异

```bash
git diff lib/res/
```

### 步骤 5：提交更改

```bash
git add lib/res/
git commit -m "chore: sync resources from original project"
```

---

## 🛠️ 故障排除

### 问题 1：Python 版本过低

**错误信息**：
```
SyntaxError: invalid syntax
```

**解决方法**：
确保 Python 版本 ≥ 3.6
```bash
python --version  # 应显示 Python 3.x.x
```

### 问题 2：路径错误

**错误信息**：
```
❌ 错误：原项目路径不存在: xxx
```

**解决方法**：
检查目录结构是否正确：
```
c:\Users\yuyuy\Desktop\legado\
├── legado\              # 原项目
│   └── app\src\main\res\
└── legado_flutter\      # Flutter 项目
    └── scripts\
        └── generate_res_from_xml.py
```

### 问题 3：编译错误

**错误信息**：
```
error - Undefined name 'xxx'
```

**解决方法**：
1. 检查生成的 Dart 文件是否有语法错误
2. 查看具体错误行的内容
3. 如果是 `$` 未转义，修复脚本中的 `escape_dart_string` 函数
4. 重新运行脚本

### 问题 4：颜色值格式错误

**错误信息**：
```
error - A value of type 'Symbol' can't be assigned to a parameter of type 'int'
```

**解决方法**：
检查 `convert_color_to_dart` 函数是否正确转换了颜色值格式。

---

## 📝 维护指南

### 添加新的资源类型

如果需要支持新的资源类型（如 styles.xml）：

1. 在 `RESOURCE_TYPES` 字典中添加：
```python
RESOURCE_TYPES = {
    "strings": "values/strings.xml",
    "colors": "values/colors.xml",
    "dimens": "values/dimens.xml",
    "arrays": "values/arrays.xml",
    "styles": "values/styles.xml",  # 新增
}
```

2. 实现生成函数：
```python
def generate_styles_dart(xml_file: Path, output_file: Path):
    # 实现样式生成逻辑
    pass
```

3. 在 `generators` 字典中注册：
```python
generators = {
    "strings": generate_strings_dart,
    "colors": generate_colors_dart,
    "dimens": generate_dimens_dart,
    "arrays": generate_arrays_dart,
    "styles": generate_styles_dart,  # 新增
}
```

4. 更新 `generate_res_dart` 函数，导出新模块。

---

## 📈 性能优化

### 当前性能

- **生成时间**：< 1 秒
- **文件大小**：
  - strings: ~120 KB (3672 行)
  - colors: ~7 KB (228 行)
  - dimens: ~3 KB (93 行)
  - arrays: ~7 KB (224 行)

### 优化建议

如果资源文件非常大（> 5000 个字符串）：

1. **按需加载**：将大文件拆分为多个小文件
2. **懒加载**：使用 getter 延迟初始化
3. **Tree Shaking**：确保只引用需要的资源

---

## 🎯 最佳实践

### 1. 定期同步

建议每周或每次原项目更新时同步一次资源文件。

### 2. 代码审查

同步后检查 git diff，确认没有意外更改。

### 3. 测试覆盖

确保关键 UI 组件使用了正确的资源：
```dart
test('AppStrings should contain all required strings', () {
  expect(AppStrings.appName, isNotEmpty);
  expect(AppStrings.allSource, isNotEmpty);
});
```

### 4. 文档更新

每次重大更新后，更新本文档。

---

## 📞 技术支持

如有问题，请检查：
1. Python 版本是否 ≥ 3.6
2. 目录结构是否正确
3. 原项目 XML 文件是否有效
4. Flutter SDK 是否正常

---

**最后更新**：2026-04-23  
**脚本版本**：v1.0.0  
**维护者**：Lingma AI
