/// 主题设置页面 - 对应原 Android 项目的 ThemeConfigFragment.kt
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:legado_flutter/helpers/config/app_config.dart';
import 'package:legado_flutter/helpers/config/theme_config.dart'
    as theme_config_helper;
import 'package:legado_flutter/constants/event_bus.dart';
import 'theme_list_dialog.dart';
import 'cover_config_fragment.dart';

/// 主题设置 Fragment
class ThemeConfigFragment extends ConsumerStatefulWidget {
  const ThemeConfigFragment({super.key});

  @override
  ConsumerState<ThemeConfigFragment> createState() =>
      _ThemeConfigFragmentState();
}

class _ThemeConfigFragmentState extends ConsumerState<ThemeConfigFragment> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('主题设置'),
        actions: [
          // 切换日间/夜间模式（对应原项目 Line 129-133）
          IconButton(
            icon: Icon(
              AppConfig.instance.isNightTheme
                  ? Icons.light_mode
                  : Icons.dark_mode,
            ),
            onPressed: () {
              setState(() {
                AppConfig.instance.isNightTheme =
                    !AppConfig.instance.isNightTheme;
              });
              // 应用主题变更（对应原项目 Line 130-132）
              theme_config_helper.ThemeConfig.applyDayNight(context);
            },
          ),
        ],
      ),
      body: ListView(
        children: [
          // ==================== 通用设置（对应原项目 XML Line 5-60）====================

          // 透明状态栏（对应原项目 XML Line 20-25）
          SwitchListTile(
            title: const Text('透明状态栏'),
            subtitle: const Text('状态栏沉浸式效果'),
            value: AppConfig.instance.transparentStatusBar,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.transparentStatusBar = value;
              });
              // 重建 Activity（对应原项目 Line 54）
              postEvent('RECREATE', '');
            },
          ),

          // 沉浸导航栏（对应原项目 XML Line 27-32）
          SwitchListTile(
            title: const Text('沉浸导航栏'),
            subtitle: const Text('导航栏沉浸式效果'),
            value: AppConfig.instance.immNavigationBar,
            onChanged: (value) {
              setState(() {
                AppConfig.instance.immNavigationBar = value;
              });
              // 重建 Activity（对应原项目 Line 67）
              postEvent('RECREATE', '');
            },
          ),

          // 封面设置（对应原项目 XML Line 46-52）
          ListTile(
            title: const Text('封面设置'),
            subtitle: const Text('配置封面显示规则'),
            trailing: const Icon(Icons.image),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const CoverConfigFragment(),
                ),
              );
            },
          ),

          // 主题列表（对应原项目 XML Line 54-60）
          ListTile(
            title: const Text('主题列表'),
            subtitle: const Text('管理和应用自定义主题'),
            trailing: const Icon(Icons.palette),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => const ThemeListDialog(),
              );
            },
          ),

          const Divider(),

          // ==================== 日间模式（对应原项目 XML Line 62-116）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '日间模式',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 主色调（对应原项目 XML Line 70-76）
          ListTile(
            title: const Text('主色调'),
            subtitle: Text('当前: ${AppConfig.instance.colorPrimary}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorPrimary),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(true, true),
          ),

          // 强调色（对应原项目 XML Line 78-84）
          ListTile(
            title: const Text('强调色'),
            subtitle: Text('当前: ${AppConfig.instance.colorAccent}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorAccent),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(true, false),
          ),

          // 背景色（对应原项目 XML Line 86-92）
          ListTile(
            title: const Text('背景色'),
            subtitle: Text('当前: ${AppConfig.instance.colorBackground}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorBackground),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(false, true),
          ),

          // 导航栏颜色（对应原项目 XML Line 94-102）
          ListTile(
            title: const Text('导航栏颜色'),
            subtitle: Text('当前: ${AppConfig.instance.colorBottomBackground}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorBottomBackground),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(false, false),
          ),

          const Divider(),

          // ==================== 夜间模式（对应原项目 XML Line 118-170）====================
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              '夜间模式',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),

          // 主色调（对应原项目 XML Line 126-132）
          ListTile(
            title: const Text('主色调'),
            subtitle: Text('当前: ${AppConfig.instance.colorPrimaryNight}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorPrimaryNight),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(true, true, isNight: true),
          ),

          // 强调色（对应原项目 XML Line 134-140）
          ListTile(
            title: const Text('强调色'),
            subtitle: Text('当前: ${AppConfig.instance.colorAccentNight}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorAccentNight),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(true, false, isNight: true),
          ),

          // 背景色（对应原项目 XML Line 142-148）
          ListTile(
            title: const Text('背景色'),
            subtitle: Text('当前: ${AppConfig.instance.colorBackgroundNight}'),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorBackgroundNight),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(false, true, isNight: true),
          ),

          // 导航栏颜色（对应原项目 XML Line 150-156）
          ListTile(
            title: const Text('导航栏颜色'),
            subtitle: Text(
              '当前: ${AppConfig.instance.colorBottomBackgroundNight}',
            ),
            trailing: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Color(AppConfig.instance.colorBottomBackgroundNight),
                shape: BoxShape.circle,
              ),
            ),
            onTap: () => _showColorPicker(false, false, isNight: true),
          ),
        ],
      ),
    );
  }

  /// 显示颜色选择器对话框（对应原项目 XML 中的颜色配置项）
  void _showColorPicker(
    bool isPrimary,
    bool isBackground, {
    bool isNight = false,
  }) {
    // 获取当前颜色
    int currentColor;
    if (isNight) {
      if (isPrimary) {
        currentColor = AppConfig.instance.colorPrimaryNight;
      } else if (isBackground) {
        currentColor = AppConfig.instance.colorBackgroundNight;
      } else {
        currentColor = AppConfig.instance.colorBottomBackgroundNight;
      }
    } else {
      if (isPrimary) {
        currentColor = AppConfig.instance.colorPrimary;
      } else if (isBackground) {
        currentColor = AppConfig.instance.colorBackground;
      } else {
        currentColor = AppConfig.instance.colorBottomBackground;
      }
    }

    Color pickerColor = Color(currentColor);

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(_getColorPickerTitle(isPrimary, isBackground, isNight)),
          content: SingleChildScrollView(
            child: ColorPicker(
              pickerColor: pickerColor,
              onColorChanged: (Color color) {
                pickerColor = color;
              },
              labelTypes: const [],
              pickerAreaHeightPercent: 0.8,
            ),
          ),
          actions: [
            TextButton(
              child: const Text('取消'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            TextButton(
              child: const Text('确定'),
              onPressed: () {
                _saveColor(
                  isPrimary,
                  isBackground,
                  isNight,
                  pickerColor.toARGB32(),
                );
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  /// 获取颜色选择器标题
  String _getColorPickerTitle(bool isPrimary, bool isBackground, bool isNight) {
    final mode = isNight ? '夜间模式' : '日间模式';
    if (isPrimary) {
      return '$mode - 主色调';
    } else if (isBackground) {
      return '$mode - 背景色';
    } else {
      return '$mode - ${isPrimary ? "主色调" : "导航栏颜色"}';
    }
  }

  /// 保存颜色配置
  void _saveColor(
    bool isPrimary,
    bool isBackground,
    bool isNight,
    int colorValue,
  ) {
    setState(() {
      if (isNight) {
        if (isPrimary) {
          AppConfig.instance.colorPrimaryNight = colorValue;
        } else if (isBackground) {
          AppConfig.instance.colorBackgroundNight = colorValue;
        } else {
          AppConfig.instance.colorBottomBackgroundNight = colorValue;
        }
      } else {
        if (isPrimary) {
          AppConfig.instance.colorPrimary = colorValue;
        } else if (isBackground) {
          AppConfig.instance.colorBackground = colorValue;
        } else {
          AppConfig.instance.colorBottomBackground = colorValue;
        }
      }
    });

    // 显示成功提示
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('颜色设置成功')));
  }
}
