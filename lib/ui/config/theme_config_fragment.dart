/// 主题设置页面 - 对应原 Android 项目的 ThemeConfigFragment.kt
library;

import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava_flutter/constants/event_bus.dart';
import 'package:legava_flutter/helpers/config/app_config.dart';
import 'package:legava_flutter/helpers/config/theme_config.dart'
    as theme_config_helper;
import 'package:legava_flutter/helpers/launcher_icon_help.dart';
import 'package:legava_flutter/utils/app_i18n.dart';
import 'package:legava_flutter/utils/color_utils.dart';
import 'package:legava_flutter/utils/md5_utils.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'cover_config_fragment.dart';
import 'config_activity.dart';
import 'config_tag.dart';
import 'theme_list_dialog.dart';

part 'theme_config_fragment_parts.dart';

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
    return ListView(
      children: [
        // ==================== 主题模式切换（对应原项目 menu_theme_mode）====================
        // 对应原项目 ThemeConfigFragment.onMenuItemSelected Line 127-136:
        // R.id.menu_theme_mode -> AppConfig.isNightTheme = !AppConfig.isNightTheme;
        //                        ThemeConfig.applyDayNight(requireContext())
        ListTile(
          title: Text('switch_theme_mode'.getString(context)),
          subtitle: Text(
            AppConfig.instance.isNightTheme
                ? 'current_night_mode'.getString(context)
                : 'current_day_mode'.getString(context),
          ),
          trailing: Icon(
            AppConfig.instance.isNightTheme
                ? Icons.dark_mode
                : Icons.light_mode,
          ),
          onTap: () {
            // 切换日间/夜间主题（对应原项目 AppConfig.isNightTheme = !AppConfig.isNightTheme）
            AppConfig.instance.isNightTheme = !AppConfig.instance.isNightTheme;
            // 应用主题变更（对应原项目 ThemeConfig.applyDayNight(requireContext())）
            theme_config_helper.ThemeConfig.applyDayNight(context);
            setState(() {});
          },
        ),

        const Divider(),

        // ==================== 通用设置（对应原项目 XML Line 5-60）====================

        // 更换图标（对应原项目 XML Line 5-13, launcherIcon IconListPreference）
        // 使用 dynamic_app_icon_flutter_plus 实现，对应原项目 LauncherIconHelp.changeIcon()
        ListTile(
          title: Text('change_app_icon'.getString(context)),
          subtitle: Text(_getLauncherIconSummary()),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showLauncherIconDialog(),
        ),

        // 启动界面样式（对应原项目 XML Line 15-28, welcomeStyle）
        ListTile(
          title: Text('welcome_style'.getString(context)),
          subtitle: Text('welcome_style_summary'.getString(context)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) =>
                    const ConfigActivity(configTag: ConfigTag.welcomeConfig),
              ),
            );
          },
        ),

        // 沉浸式状态栏（对应原项目 XML Line 20-25）
        SwitchListTile(
          title: Text('immersive_status_bar'.getString(context)),
          subtitle: Text('status_bar_transparent_summary'.getString(context)),
          value: AppConfig.instance.transparentStatusBar,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.transparentStatusBar = value;
            });
            // 重建 Activity（对应原项目 Line 54）
            postEvent('RECREATE', '');
          },
        ),

        // 沉浸式导航栏（对应原项目 XML Line 27-32）
        SwitchListTile(
          title: Text('immersive_navigation_bar'.getString(context)),
          subtitle: Text(
            'navigation_bar_transparent_summary'.getString(context),
          ),
          value: AppConfig.instance.immNavigationBar,
          onChanged: (value) {
            setState(() {
              AppConfig.instance.immNavigationBar = value;
            });
            // 重建 Activity（对应原项目 Line 67）
            postEvent('RECREATE', '');
          },
        ),

        // 导航栏阴影（对应原项目 XML Line 34-38, barElevation）
        ListTile(
          title: Text('navigation_bar_shadow'.getString(context)),
          subtitle: Text(
            AppI18n.tFormat('current_elevation_arg', [
              AppConfig.instance.elevation,
            ]),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showElevationDialog(),
        ),

        // 字体大小（对应原项目 XML Line 40-44, fontScale）
        ListTile(
          title: Text('font_size'.getString(context)),
          subtitle: Text(_getFontScaleSummary(AppConfig.instance.fontScale)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _showFontScaleDialog(),
        ),

        // 封面设置（对应原项目 XML Line 46-52）
        ListTile(
          title: Text('cover_setting'.getString(context)),
          subtitle: Text('cover_setting_summary'.getString(context)),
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
          title: Text('theme_list'.getString(context)),
          subtitle: Text('theme_list_summary'.getString(context)),
          trailing: const Icon(Icons.palette),
          onTap: () {
            showDialog(
              context: context,
              builder: (context) => const ThemeListDialog(),
            );
          },
        ),

        const Divider(),

        // ==================== 白天模式（对应原项目 XML Line 62-116）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'day_label'.getString(context),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),

        // 主色调（对应原项目 XML Line 70-76）
        ListTile(
          title: Text('primary_color'.getString(context)),
          subtitle: Text('day_primary_color'.getString(context)),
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
          title: Text('accent_color'.getString(context)),
          subtitle: Text('day_accent_color'.getString(context)),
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
          title: Text('background_color'.getString(context)),
          subtitle: Text('day_background_color'.getString(context)),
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

        // 底部操作栏颜色（对应原项目 XML Line 94-102）
        ListTile(
          title: Text('bottom_bar_color'.getString(context)),
          subtitle: Text('day_bottom_bar_color'.getString(context)),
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

        // 日间背景图片（对应原项目 XML Line 104-106）
        ListTile(
          title: Text('background_image'.getString(context)),
          subtitle: Text(
            AppConfig.instance.bgImage ?? 'select_image'.getString(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.image),
          onTap: () => _selectBgAction(false),
        ),

        // 保存日间主题（对应原项目 XML Line 108-114）
        ListTile(
          title: Text('save_theme_config'.getString(context)),
          subtitle: Text('save_day_theme_summary'.getString(context)),
          trailing: const Icon(Icons.save),
          onTap: () => _alertSaveTheme(false),
        ),

        const Divider(),

        // ==================== 夜间（对应原项目 XML Line 118-170，标题为"夜间"）====================
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'night_label'.getString(context),
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),

        // 主色调（对应原项目 XML Line 126-132）
        ListTile(
          title: Text('primary_color'.getString(context)),
          subtitle: Text('night_primary_color'.getString(context)),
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
          title: Text('accent_color'.getString(context)),
          subtitle: Text('night_accent_color'.getString(context)),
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
          title: Text('background_color'.getString(context)),
          subtitle: Text('night_background_color'.getString(context)),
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

        // 底部操作栏颜色（对应原项目 XML Line 150-156）
        ListTile(
          title: Text('bottom_bar_color'.getString(context)),
          subtitle: Text('night_bottom_bar_color'.getString(context)),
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

        // 夜间背景图片（对应原项目 XML Line 158-160）
        ListTile(
          title: Text('background_image'.getString(context)),
          subtitle: Text(
            AppConfig.instance.bgImageN ?? 'select_image'.getString(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.image),
          onTap: () => _selectBgAction(true),
        ),

        // 保存夜间主题（对应原项目 XML Line 162-168）
        ListTile(
          title: Text('save_theme_config'.getString(context)),
          subtitle: Text('save_night_theme_summary'.getString(context)),
          trailing: const Icon(Icons.save),
          onTap: () => _alertSaveTheme(true),
        ),
      ],
    );
  }

  /// 获取字体缩放描述
  String _getFontScaleSummary(int value) {
    if (value == 0) {
      return AppI18n.t('flow_sys');
    }
    return '${(value / 10).toStringAsFixed(1)}x';
  }

  /// 显示颜色选择器对话框（对应原项目 XML 中的颜色配置项）
  void _showColorPicker(
    bool isPrimary,
    bool isBackground, {
    bool isNight = false,
  }) =>
      _showColorPickerImpl(
        context: context,
        state: this,
        isPrimary: isPrimary,
        isBackground: isBackground,
        isNight: isNight,
      );

  /// 判断颜色是否为亮色（对应原项目 ColorUtils.isColorLight）
  bool _isColorLight(int color) {
    final r = (color >> 16) & 0xFF;
    final g = (color >> 8) & 0xFF;
    final b = color & 0xFF;
    // 使用相对亮度公式
    final luminance = (0.299 * r + 0.587 * g + 0.114 * b) / 255;
    return luminance > 0.5;
  }

  /// 获取颜色选择器标题
  String _getColorPickerTitle(bool isPrimary, bool isBackground, bool isNight) {
    if (isPrimary) {
      return isNight
          ? AppI18n.t('night_primary_color')
          : AppI18n.t('day_primary_color');
    } else if (isBackground) {
      return isNight
          ? AppI18n.t('night_background_color')
          : AppI18n.t('day_background_color');
    } else {
      return isNight
          ? AppI18n.t('night_bottom_bar_color')
          : AppI18n.t('day_bottom_bar_color');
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

    // 应用主题变更（对应原项目 upTheme）
    _upTheme(isNight);
  }

  /// 应用主题变更（对应原项目 ThemeConfigFragment.upTheme Line 304-311）
  void _upTheme(bool isNightTheme) {
    if (AppConfig.instance.isNightTheme == isNightTheme) {
      theme_config_helper.ThemeConfig.applyTheme(context);
      postEvent('RECREATE', '');
    }
  }

  /// 选择背景图片操作（对应原项目 ThemeConfigFragment.selectBgAction Line 238-274）
  void _selectBgAction(bool isNight) =>
      _selectBgActionImpl(context: context, state: this, isNight: isNight);

  /// 显示背景图片模糊度设置对话框（对应原项目 ThemeConfigFragment.alertImageBlurring Line 276-302）
  void _alertImageBlurring(bool isNight) =>
      _alertImageBlurringImpl(context: context, state: this, isNight: isNight);

  /// 选择背景图片（对应原项目 ThemeConfigFragment.setBgFromUri Line 339-357）
  Future<void> _pickBgImage(bool isNight) async {
    const typeGroup = XTypeGroup(
      label: 'Images',
      extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
    );

    final file = await openFile(acceptedTypeGroups: [typeGroup]);
    if (file == null || !mounted) return;

    try {
      // 读取文件内容
      final bytes = await File(file.path).readAsBytes();

      // 计算 MD5 哈希值作为文件名（对应原项目 MD5Utils.md5Encode）
      final md5Hash = MD5Utils.md5EncodeBytes(bytes);
      final suffix = path.extension(file.path);
      final fileName = '$md5Hash$suffix';

      // 获取存储目录（对应原项目 externalFiles）
      final appDocDir = await getApplicationDocumentsDirectory();
      final bgDirName = isNight ? 'bgImageN' : 'bgImage';
      final bgDir = Directory(path.join(appDocDir.path, 'legado', bgDirName));

      // 创建目录（如果不存在）
      if (!await bgDir.exists()) {
        await bgDir.create(recursive: true);
      }

      // 保存文件
      final bgFile = File(path.join(bgDir.path, fileName));
      await bgFile.writeAsBytes(bytes);

      // 更新配置
      setState(() {
        if (isNight) {
          AppConfig.instance.bgImageN = bgFile.path;
        } else {
          AppConfig.instance.bgImage = bgFile.path;
        }
      });

      // 应用主题变更
      _upTheme(isNight);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppI18n.t('bg_image_set_success'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppI18n.tFormat('set_bg_image_failed_arg', [e])),
          ),
        );
      }
    }
  }

  /// 保存主题配置（对应原项目 ThemeConfigFragment.alertSaveTheme Line 215-236）
  Future<void> _alertSaveTheme(bool isNight) =>
      _alertSaveThemeImpl(context: context, state: this, isNight: isNight);

  /// 显示工具栏高度设置对话框（对应原项目 ThemeConfigFragment barElevation Line 169-181）
  void _showElevationDialog() =>
      _showElevationDialogImpl(context: context, state: this);

  /// 获取当前图标描述
  String _getLauncherIconSummary() {
    final launcherIcon = AppConfig.instance.launcherIcon;
    if (launcherIcon == null ||
        launcherIcon.isEmpty ||
        launcherIcon == 'ic_launcher') {
      return AppI18n.t('default_label');
    }
    final iconInfo = LauncherIconHelp.availableIcons.firstWhere(
      (e) => e.key == launcherIcon,
      orElse: () => const IconInfo(key: '', name: '', assetPath: ''),
    );
    return iconInfo.name.isEmpty ? AppI18n.t('unknown') : iconInfo.name;
  }

  /// 显示图标选择对话框（对应原项目 IconListPreference）
  void _showLauncherIconDialog() =>
      _showLauncherIconDialogImpl(context: context, state: this);

  /// 显示字体缩放设置对话框（对应原项目 ThemeConfigFragment fontScale Line 183-195）
  void _showFontScaleDialog() =>
      _showFontScaleDialogImpl(context: context, state: this);

  /// 供分片文件在回调中触发重建（避免在 part 中直接调用受保护的 setState）
  void _requestRebuild() {
    if (mounted) setState(() {});
  }
}
