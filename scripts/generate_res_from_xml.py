#!/usr/bin/env python3
"""
XML 到 Dart 代码生成脚本

功能：从原项目 Android XML 资源文件自动生成 Flutter Dart 代码
对应原项目：legado/app/src/main/res/
目标目录：legado_flutter/lib/res/

用法：
    python scripts/generate_res_from_xml.py

依赖：
    - Python 3.6+
    - xml.etree.ElementTree (标准库)
"""

import os
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Tuple

# ==================== 配置 ====================

# 获取脚本所在目录的父目录（即 legado_flutter 根目录）
SCRIPT_DIR = Path(__file__).parent
FLUTTER_PROJECT_ROOT = SCRIPT_DIR.parent

# 原项目路径（legado_flutter 的兄弟目录 legado）
ORIGINAL_PROJECT_ROOT = FLUTTER_PROJECT_ROOT.parent / "legado"
RES_SOURCE_DIR = ORIGINAL_PROJECT_ROOT / "app" / "src" / "main" / "res"

# Flutter 项目资源目标目录
RES_TARGET_DIR = FLUTTER_PROJECT_ROOT / "lib" / "res" / "values"

# 需要处理的资源类型
RESOURCE_TYPES = {
    "strings": ["values/strings.xml", "values/non_translat.xml"],  # 合并两个字符串文件
    # 合并两个颜色文件
    "colors": ["values/colors.xml", "values/colors_material_design.xml"],
    "dimens": "values/dimens.xml",
    "arrays": ["values/arrays.xml", "values/array_values.xml"],  # 合并两个数组文件
    "ids": "values/ids.xml",
    # "styles": "values/styles.xml",  # 样式暂不处理（Flutter 使用 Theme）
    # "attrs": "values/attrs.xml",  # 属性暂不处理（Flutter 不使用）
}

# ==================== 工具函数 ====================


def snake_to_camel(name: str) -> str:
    """
    将 snake_case 转换为 camelCase

    示例：
        all_source -> allSource
        dialog_cancel -> dialogCancel
        app_name -> appName
    """
    parts = name.split("_")
    if len(parts) == 1:
        return parts[0]
    return parts[0] + "".join(word.capitalize() for word in parts[1:])


def escape_dart_string(value: str) -> str:
    """
    转义 Dart 字符串中的特殊字符

    注意：
    - Dart 中 $ 是字符串插值符号，需要转义为 \$
    - 只有 ' " \ n t $ 需要转义
    """
    # 转义反斜杠（必须先做）
    value = value.replace("\\", "\\\\")
    # 转义美元符号（避免被解析为字符串插值）
    value = value.replace("$", "\\$")
    # 转义单引号
    value = value.replace("'", "\\'")
    # 转义双引号
    value = value.replace('"', '\\"')
    # 转义换行符
    value = value.replace("\n", "\\n")
    # 转义制表符
    value = value.replace("\t", "\\t")
    return value


def generate_header_comment(resource_type: str, source_file: Path) -> str:
    """生成文件头部注释"""
    return f'''/// {resource_type.capitalize()} 资源管理（自动生成）
///
/// 对应原项目: {source_file.relative_to(ORIGINAL_PROJECT_ROOT)}
/// 生成时间: 自动更新
///
/// 注意：此文件由 scripts/generate_res_from_xml.py 自动生成，请勿手动修改
/// 如需修改，请编辑原项目 XML 文件后重新运行脚本
library;

'''


def generate_strings_dart(elements: list, output_file: Path, source_file_path: str):
    """
    从 strings.xml 生成 app_strings.dart

    对应原项目: R.string.xxx
    生成代码: AppStrings.xxx
    """
    lines = []
    lines.append(generate_header_comment(
        "字符串", RES_SOURCE_DIR / source_file_path))
    lines.append("/// 应用字符串资源\n")
    lines.append("class AppStrings {")

    # 按类别分组（通过注释识别）
    current_category = "通用"
    category_items: Dict[str, List[Tuple[str, str, str]]] = {}

    for element in elements:
        if element.tag == "string":
            name = element.get("name", "")
            value = element.text or ""

            # 检测类别（通过前一个注释或命名模式）
            if name.startswith("app_"):
                current_category = "App"
            elif name.startswith("dialog_"):
                current_category = "对话框"
            elif name.startswith("book") or name in ["bookshelf", "book_library", "book_local"]:
                current_category = "书架"
            elif name.startswith("search") or name in ["all_source", "precision_search"]:
                current_category = "搜索"
            elif name.startswith("source") or name in ["book_source", "book_source_manage"]:
                current_category = "书源"
            elif name.startswith("setting") or name.startswith("theme") or name.startswith("other"):
                current_category = "设置"
            elif name.startswith("rss"):
                current_category = "RSS"
            elif name in ["edit", "delete", "retry", "cancel", "confirm"]:
                current_category = "通用操作"
            elif name.startswith("read") or name.startswith("chapter"):
                current_category = "阅读"
            elif name.startswith("backup") or name.startswith("restore"):
                current_category = "备份"
            elif name.startswith("webdav"):
                current_category = "WebDAV"

            if current_category not in category_items:
                category_items[current_category] = []

            dart_name = snake_to_camel(name)
            escaped_value = escape_dart_string(value)
            category_items[current_category].append(
                (dart_name, name, escaped_value))

    # 按类别输出
    for category, items in category_items.items():
        lines.append(
            f"\n  // ==================== {category} ====================\n")

        for dart_name, original_name, value in items:
            lines.append(f"  /// 对应原项目 R.string.{original_name}")
            lines.append(f"  static const String {dart_name} = '{value}';\n")

    lines.append("}\n")

    # 写入文件
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(
        f"✅ 生成字符串资源: {output_file.relative_to(FLUTTER_PROJECT_ROOT)} ({len(items)} 个字符串)")


def convert_color_to_dart(value: str) -> str:
    """
    将 Android 颜色值转换为 Dart Color 构造函数参数

    示例：
        #RRGGBB -> 0xFFRRGGBB
        #AARRGGBB -> 0xAARRGGBB
        @color/xxx -> 保持不变（需要手动处理）
    """
    value = value.strip()

    # 如果是资源引用，返回注释
    if value.startswith("@"):
        return f"// TODO: 手动处理资源引用 {value}"

    # 移除 # 前缀
    if value.startswith("#"):
        hex_value = value[1:].upper()

        # 如果是 6 位（RGB），添加 FF alpha
        if len(hex_value) == 6:
            return f"0xFF{hex_value}"
        # 如果是 8 位（ARGB），直接使用
        elif len(hex_value) == 8:
            return f"0x{hex_value}"
        # 如果是 3 位（简写 RGB），扩展为 6 位
        elif len(hex_value) == 3:
            expanded = ''.join(c * 2 for c in hex_value)
            return f"0xFF{expanded}"
        else:
            return f"// TODO: 未知颜色格式 {value}"

    return f"// TODO: 未知颜色格式 {value}"


def generate_colors_dart(elements: list, output_file: Path, source_file_path: str):
    """
    从 colors.xml 生成 app_colors.dart

    对应原项目: R.color.xxx
    生成代码: AppColors.xxx
    """
    lines = []
    lines.append(generate_header_comment(
        "颜色", RES_SOURCE_DIR / source_file_path))
    lines.append("import 'package:flutter/material.dart';\n")
    lines.append("/// 应用颜色资源\n")
    lines.append("class AppColors {")

    count = 0
    for element in elements:
        if element.tag == "color":
            name = element.get("name", "")
            value = element.text or "#000000"

            dart_name = snake_to_camel(name)
            dart_color_value = convert_color_to_dart(value)

            # 如果是 TODO 注释，直接输出
            if dart_color_value.startswith("//"):
                lines.append(f"  /// 对应原项目 R.color.{name}")
                lines.append(f"  {dart_color_value}")
                lines.append(
                    f"  // static const Color {dart_name} = Colors.black; // 默认值\n")
            else:
                lines.append(f"  /// 对应原项目 R.color.{name}")
                lines.append(
                    f"  static const Color {dart_name} = Color({dart_color_value});\n")

            count += 1

    lines.append("}\n")

    # 写入文件
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(
        f"✅ 生成颜色资源: {output_file.relative_to(FLUTTER_PROJECT_ROOT)} ({count} 个颜色)")


def generate_dimens_dart(elements: list, output_file: Path, source_file_path: str):
    """
    从 dimens.xml 生成 app_dimens.dart

    对应原项目: R.dimen.xxx
    生成代码: AppDimens.xxx
    """
    lines = []
    lines.append(generate_header_comment(
        "尺寸", RES_SOURCE_DIR / source_file_path))
    lines.append("/// 应用尺寸资源\n")
    lines.append("class AppDimens {")

    count = 0
    for element in elements:
        if element.tag == "dimen":
            name = element.get("name", "")
            value = element.text or "0dp"

            # 转换 dp/sp 为 Dart 数值
            numeric_value = re.sub(r'[^\d.]', '', value)
            unit = re.sub(r'[\d.]', '', value)

            dart_name = snake_to_camel(name)

            # 根据单位添加注释
            unit_comment = "dp" if unit in [
                "dp", "dip"] else "sp" if unit == "sp" else "px"

            lines.append(f"  /// 对应原项目 R.dimen.{name} ({value})")
            lines.append(
                f"  static const double {dart_name} = {numeric_value};\n")
            count += 1

    lines.append("}\n")

    # 写入文件
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(
        f"✅ 生成尺寸资源: {output_file.relative_to(FLUTTER_PROJECT_ROOT)} ({count} 个尺寸)")


def generate_arrays_dart(elements: list, output_file: Path, source_file_path: str):
    """
    从 arrays.xml 生成 app_arrays.dart

    对应原项目: R.array.xxx
    生成代码: AppArrays.xxx
    """
    lines = []
    lines.append(generate_header_comment(
        "数组", RES_SOURCE_DIR / source_file_path))
    lines.append("/// 应用数组资源\n")
    lines.append("class AppArrays {")

    count = 0
    for element in elements:
        if element.tag == "string-array":
            name = element.get("name", "")
            dart_name = snake_to_camel(name)

            items = [item.text or "" for item in element.findall("item")]

            lines.append(f"  /// 对应原项目 R.array.{name} ({len(items)} 项)")
            lines.append(f"  static const List<String> {dart_name} = [")

            for item in items:
                escaped_item = escape_dart_string(item)
                lines.append(f"    '{escaped_item}',")

            lines.append("  ];\n")
            count += 1

        elif element.tag == "integer-array":
            name = element.get("name", "")
            dart_name = snake_to_camel(name)

            items = [item.text or "0" for item in element.findall("item")]

            lines.append(f"  /// 对应原项目 R.array.{name} ({len(items)} 项)")
            lines.append(f"  static const List<int> {dart_name} = [")

            for item in items:
                lines.append(f"    {item},")

            lines.append("  ];\n")
            count += 1

    lines.append("}\n")

    # 写入文件
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(
        f"✅ 生成数组资源: {output_file.relative_to(FLUTTER_PROJECT_ROOT)} ({count} 个数组)")


def generate_ids_dart(elements: list, output_file: Path, source_file_path: str):
    """
    从 ids.xml 生成 app_ids.dart

    对应原项目: R.id.xxx
    生成代码: AppIds.xxx

    注意：Flutter 不使用 Android 的 ID 系统，此文件仅作为参考
    """
    lines = []
    lines.append(generate_header_comment(
        "ID", RES_SOURCE_DIR / source_file_path))
    lines.append("/// 应用 ID 资源（参考用，Flutter 不使用）\n")
    lines.append("/// 注意：Flutter 使用 Key 系统，不需要预定义 ID\n")
    lines.append("class AppIds {")

    count = 0
    for element in elements:
        if element.tag == "item" and element.get("type") == "id":
            name = element.get("name", "")
            dart_name = snake_to_camel(name)

            lines.append(f"  /// 对应原项目 R.id.{name}")
            lines.append(f"  static const String {dart_name} = '{name}';\n")
            count += 1

    lines.append("}\n")

    # 写入文件
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(
        f"✅ 生成 ID 资源: {output_file.relative_to(FLUTTER_PROJECT_ROOT)} ({count} 个 ID)")


def generate_res_dart(output_file: Path):
    """
    生成 res.dart 主入口文件

    导出所有资源模块
    """
    lines = []
    lines.append('''/// Res 模块 - 对应原项目 res/ 目录
///
/// 提供统一的资源访问接口
///
/// 对应原项目结构:
/// - app/src/main/res/values/strings.xml → values/app_strings.dart
/// - app/src/main/res/values/non_translat.xml → values/app_strings.dart (合并)
/// - app/src/main/res/values/colors.xml → values/app_colors.dart
/// - app/src/main/res/values/colors_material_design.xml → values/app_colors.dart (合并)
/// - app/src/main/res/values/dimens.xml → values/app_dimens.dart
/// - app/src/main/res/values/arrays.xml → values/app_arrays.dart
/// - app/src/main/res/values/array_values.xml → values/app_arrays.dart (合并)
/// - app/src/main/res/values/ids.xml → values/app_ids.dart
///
/// 注意：此文件由 scripts/generate_res_from_xml.py 自动生成，请勿手动修改
library;

''')

    lines.append("// 导出字符串资源")
    lines.append("export 'values/app_strings.dart';\n")

    lines.append("// 导出颜色资源")
    lines.append("export 'values/app_colors.dart';\n")

    lines.append("// 导出尺寸资源")
    lines.append("export 'values/app_dimens.dart';\n")

    lines.append("// 导出数组资源")
    lines.append("export 'values/app_arrays.dart';\n")

    lines.append("// 导出 ID 资源（参考用）")
    lines.append("export 'values/app_ids.dart';\n")

    # 写入文件
    output_file.parent.mkdir(parents=True, exist_ok=True)
    with open(output_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))

    print(f"✅ 生成主入口文件: {output_file.relative_to(FLUTTER_PROJECT_ROOT)}")


# ==================== 主函数 ====================


def main():
    """主函数：执行所有资源生成任务"""
    print("=" * 80)
    print("🚀 开始从 XML 生成 Dart 资源代码")
    print("=" * 80)
    print(f"📂 原项目路径: {RES_SOURCE_DIR}")
    print(f"📂 Flutter 路径: {RES_TARGET_DIR}")
    print("=" * 80)

    # 检查原项目路径是否存在
    if not RES_SOURCE_DIR.exists():
        print(f"❌ 错误：原项目路径不存在: {RES_SOURCE_DIR}")
        return

    # 生成各个资源类型
    generators = {
        "strings": generate_strings_dart,
        "colors": generate_colors_dart,
        "dimens": generate_dimens_dart,
        "arrays": generate_arrays_dart,
        "ids": generate_ids_dart,
    }

    for resource_type, xml_relative_paths in RESOURCE_TYPES.items():
        # 支持单个文件或文件列表
        if isinstance(xml_relative_paths, str):
            xml_relative_paths = [xml_relative_paths]

        print(f"\n📝 处理 {resource_type}...")

        # 确定输出文件路径（直接在 values/ 目录下）
        if resource_type == "strings":
            output_file = RES_TARGET_DIR / "app_strings.dart"
        elif resource_type == "colors":
            output_file = RES_TARGET_DIR / "app_colors.dart"
        elif resource_type == "dimens":
            output_file = RES_TARGET_DIR / "app_dimens.dart"
        elif resource_type == "arrays":
            output_file = RES_TARGET_DIR / "app_arrays.dart"
        elif resource_type == "ids":
            output_file = RES_TARGET_DIR / "app_ids.dart"
        else:
            print(f"⚠️  跳过未知类型: {resource_type}")
            continue

        # 收集所有 XML 文件的元素
        all_elements = []
        for xml_relative_path in xml_relative_paths:
            xml_file = RES_SOURCE_DIR / xml_relative_path

            if not xml_file.exists():
                print(f"⚠️  跳过：{xml_relative_path} 不存在")
                continue

            try:
                tree = ET.parse(xml_file)
                root = tree.getroot()
                all_elements.extend(root.findall('*'))
                print(f"   📄 读取 {xml_file.name}")
            except Exception as e:
                print(f"❌ 解析 {xml_relative_path} 失败: {e}")

        if not all_elements:
            print(f"⚠️  没有可处理的资源")
            continue

        # 执行生成（传入所有元素）
        try:
            generators[resource_type](
                all_elements, output_file, xml_relative_paths[0])
        except Exception as e:
            print(f"❌ 生成 {resource_type} 失败: {e}")
            import traceback
            traceback.print_exc()

    # 生成主入口文件（在 lib/res/ 目录，而不是 values/）
    print(f"\n📝 生成主入口文件...")
    res_dart_file = FLUTTER_PROJECT_ROOT / "lib" / "res" / "res.dart"
    generate_res_dart(res_dart_file)

    print("\n" + "=" * 80)
    print("✅ 所有资源生成完成！")
    print("=" * 80)
    print("\n📋 下一步操作：")
    print("   1. 运行 flutter analyze 检查编译错误")
    print("   2. 更新引用资源的代码（如 search_scope.dart）")
    print("   3. 提交生成的文件到 Git")
    print("=" * 80)


if __name__ == "__main__":
    main()
