#!/usr/bin/env python3
"""
Res 模块对比脚本

功能：对比原项目 Android res/ 与 Flutter lib/res/ 的差异
生成详细的对比报告

用法：
    python scripts/compare_res.py
"""

import os
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Dict, List, Set, Tuple

# ==================== 配置 ====================

SCRIPT_DIR = Path(__file__).parent
FLUTTER_PROJECT_ROOT = SCRIPT_DIR.parent
ORIGINAL_PROJECT_ROOT = FLUTTER_PROJECT_ROOT.parent / "legado"

RES_SOURCE_DIR = ORIGINAL_PROJECT_ROOT / "app" / "src" / "main" / "res"
RES_TARGET_DIR = FLUTTER_PROJECT_ROOT / "lib" / "res"

# ==================== 工具函数 ====================


def count_xml_resources(xml_file: Path) -> Dict[str, int]:
    """统计 XML 文件中的资源数量"""
    if not xml_file.exists():
        return {}

    try:
        tree = ET.parse(xml_file)
        root = tree.getroot()

        counts = {}
        for element in root:
            tag = element.tag
            counts[tag] = counts.get(tag, 0) + 1

        return counts
    except Exception as e:
        print(f"⚠️  解析 {xml_file.name} 失败: {e}")
        return {}


def get_flutter_resource_count(dart_file: Path) -> int:
    """统计 Dart 文件中的资源数量"""
    if not dart_file.exists():
        return 0

    try:
        with open(dart_file, 'r', encoding='utf-8') as f:
            content = f.read()

        # 统计 static const 声明的数量
        return content.count('static const')
    except Exception as e:
        print(f"⚠️  读取 {dart_file.name} 失败: {e}")
        return 0


def compare_values_directory():
    """对比 values/ 目录"""
    print("\n" + "=" * 80)
    print("📊 Values 目录对比")
    print("=" * 80)

    values_source = RES_SOURCE_DIR / "values"

    if not values_source.exists():
        print(f"❌ 原项目 values 目录不存在: {values_source}")
        return

    # 列出所有 XML 文件
    xml_files = sorted(
        [f for f in values_source.iterdir() if f.suffix == '.xml'])

    print(f"\n📂 原项目 values/ 目录 ({len(xml_files)} 个文件):")
    print("-" * 80)

    total_original = 0
    total_flutter = 0
    missing_files = []
    completed_files = []
    partial_files = []

    for xml_file in xml_files:
        resource_type = xml_file.stem  # 文件名（不含扩展名）
        counts = count_xml_resources(xml_file)

        # 计算总资源数
        file_total = sum(counts.values())
        total_original += file_total

        # 确定对应的 Flutter 文件
        if resource_type == "strings":
            flutter_file = RES_TARGET_DIR / "strings" / "app_strings.dart"
        elif resource_type == "colors":
            flutter_file = RES_TARGET_DIR / "colors" / "app_colors.dart"
        elif resource_type == "dimens":
            flutter_file = RES_TARGET_DIR / "dimens" / "app_dimens.dart"
        elif resource_type == "arrays":
            flutter_file = RES_TARGET_DIR / "arrays" / "app_arrays.dart"
        elif resource_type == "styles":
            flutter_file = RES_TARGET_DIR / "styles" / "app_styles.dart"
        else:
            flutter_file = None

        # 统计 Flutter 资源数
        flutter_count = get_flutter_resource_count(
            flutter_file) if flutter_file and flutter_file.exists() else 0
        total_flutter += flutter_count

        # 判断状态
        if flutter_file is None or not flutter_file.exists():
            status = "❌ 未迁移"
            missing_files.append(resource_type)
        elif flutter_count == 0:
            status = "❌ 空文件"
            missing_files.append(resource_type)
        elif flutter_count >= file_total * 0.95:  # 95% 以上视为完成
            status = "✅ 已完成"
            completed_files.append(resource_type)
        else:
            status = f"⚠️  部分完成 ({flutter_count}/{file_total})"
            partial_files.append(resource_type)

        # 输出详细信息
        print(f"\n📄 {xml_file.name}:")
        print(f"   原项目: {file_total} 个资源")

        if counts:
            detail = ", ".join([f"{k}: {v}" for k, v in counts.items()])
            print(f"   详情: {detail}")

        if flutter_file and flutter_file.exists():
            print(f"   Flutter: {flutter_count} 个资源")
            print(f"   状态: {status}")
        else:
            print(f"   Flutter: 无对应文件")
            print(f"   状态: {status}")

    # 总结
    print("\n" + "=" * 80)
    print("📈 总体统计")
    print("=" * 80)
    print(f"原项目资源总数: {total_original}")
    print(f"Flutter 资源总数: {total_flutter}")
    print(
        f"完成度: {total_flutter / total_original * 100:.1f}%" if total_original > 0 else "N/A")
    print(
        f"\n✅ 已完成: {len(completed_files)} 个文件 ({', '.join(completed_files)})")
    print(f"⚠️  部分完成: {len(partial_files)} 个文件 ({', '.join(partial_files)})")
    print(f"❌ 未迁移: {len(missing_files)} 个文件 ({', '.join(missing_files)})")


def compare_directory_structure():
    """对比目录结构"""
    print("\n" + "=" * 80)
    print("📂 目录结构对比")
    print("=" * 80)

    # 原项目目录
    original_dirs = set()
    for dirpath, dirnames, filenames in os.walk(RES_SOURCE_DIR):
        rel_path = Path(dirpath).relative_to(RES_SOURCE_DIR)
        if str(rel_path) != ".":
            original_dirs.add(str(rel_path))

    # Flutter 项目目录
    flutter_dirs = set()
    for dirpath, dirnames, filenames in os.walk(RES_TARGET_DIR):
        rel_path = Path(dirpath).relative_to(RES_TARGET_DIR)
        if str(rel_path) != ".":
            flutter_dirs.add(str(rel_path))

    print(f"\n📂 原项目 res/ 子目录 ({len(original_dirs)} 个):")
    for d in sorted(original_dirs):
        print(f"   - {d}/")

    print(f"\n📂 Flutter lib/res/ 子目录 ({len(flutter_dirs)} 个):")
    for d in sorted(flutter_dirs):
        print(f"   - {d}/")

    # 对比
    print(f"\n📊 目录对比:")
    missing_in_flutter = original_dirs - flutter_dirs
    extra_in_flutter = flutter_dirs - original_dirs
    common = original_dirs & flutter_dirs

    if common:
        print(f"✅ 共同目录: {len(common)} 个")
    if missing_in_flutter:
        print(f"❌ Flutter 缺失: {len(missing_in_flutter)} 个")
        for d in sorted(missing_in_flutter):
            print(f"   - {d}/")
    if extra_in_flutter:
        print(f"⚠️  Flutter 额外: {len(extra_in_flutter)} 个")
        for d in sorted(extra_in_flutter):
            print(f"   - {d}/")


def check_naming_consistency():
    """检查命名一致性"""
    print("\n" + "=" * 80)
    print("🏷️  命名规范检查")
    print("=" * 80)

    # 检查 strings
    strings_xml = RES_SOURCE_DIR / "values" / "strings.xml"
    strings_dart = RES_TARGET_DIR / "strings" / "app_strings.dart"

    if strings_xml.exists() and strings_dart.exists():
        print("\n📄 strings.xml → app_strings.dart:")

        # 提取 XML 中的 name 属性
        tree = ET.parse(strings_xml)
        root = tree.getroot()
        xml_names = [elem.get('name', '') for elem in root.findall('string')]

        # 提取 Dart 中的变量名
        with open(strings_dart, 'r', encoding='utf-8') as f:
            dart_content = f.read()

        import re
        dart_names = re.findall(r'static const String (\w+) = ', dart_content)

        print(f"   XML 资源数: {len(xml_names)}")
        print(f"   Dart 常量数: {len(dart_names)}")

        # 检查命名转换是否正确
        def snake_to_camel(name):
            parts = name.split("_")
            if len(parts) == 1:
                return parts[0]
            return parts[0] + "".join(word.capitalize() for word in parts[1:])

        expected_dart_names = [snake_to_camel(name) for name in xml_names]

        missing = set(expected_dart_names) - set(dart_names)
        if missing:
            print(f"   ❌ 缺失: {len(missing)} 个")
            for name in list(missing)[:10]:  # 只显示前 10 个
                print(f"      - {name}")
            if len(missing) > 10:
                print(f"      ... 还有 {len(missing) - 10} 个")
        else:
            print(f"   ✅ 所有命名一致")


def generate_comparison_report():
    """生成完整的对比报告"""
    print("=" * 80)
    print("🔍 Res 模块对比报告")
    print("=" * 80)
    print(f"原项目路径: {RES_SOURCE_DIR}")
    print(f"Flutter 路径: {RES_TARGET_DIR}")

    # 执行对比
    compare_directory_structure()
    compare_values_directory()
    check_naming_consistency()

    print("\n" + "=" * 80)
    print("✅ 对比完成")
    print("=" * 80)


if __name__ == "__main__":
    generate_comparison_report()
