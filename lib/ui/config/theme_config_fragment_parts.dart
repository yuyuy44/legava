part of 'theme_config_fragment.dart';

// 本文件为母文件的内联组件/弹窗拆分（part of），与母文件同属同一 library。
// 原 ThemeConfigFragment 中的内联 showDialog/AlertDialog/StatefulBuilder/
// showModalBottomSheet 块，抽成同一 library 的顶层私有函数 (part of)，减少母文件行数。
// 约定：统一命名参数 (required BuildContext context, required _ThemeConfigFragmentState state)，
// 跨 await 的 context 改用 state.context / state.mounted 以规避 use_build_context_synchronously；
// 对话框自身的 StatefulBuilder 局部状态内置；setState 经 state._requestRebuild() 调用。

/// 显示颜色选择器对话框（对应原项目 ThemeConfigFragment 颜色选择）
void _showColorPickerImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
  required bool isPrimary,
  required bool isBackground,
  required bool isNight,
}) {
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

  unawaited(
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            state._getColorPickerTitle(isPrimary, isBackground, isNight),
          ),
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
              child: Text('cancel'.getString(context)),
              onPressed: () => Navigator.of(context).pop(),
            ),
            TextButton(
              child: Text('confirm'.getString(context)),
              onPressed: () {
                if (!isPrimary && isBackground) {
                  if (!isNight) {
                    if (!state._isColorLight(pickerColor.toARGB32())) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'day_bg_not_too_dark'.getString(context),
                          ),
                        ),
                      );
                      return;
                    }
                  } else {
                    if (state._isColorLight(pickerColor.toARGB32())) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'night_bg_not_too_bright'.getString(context),
                          ),
                        ),
                      );
                      return;
                    }
                  }
                }
                state._saveColor(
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
    ),
  );
}

/// 选择背景图片操作（对应原项目 ThemeConfigFragment.selectBgAction Line 238-274）
void _selectBgActionImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
  required bool isNight,
}) {
  final currentBgPath = isNight
      ? AppConfig.instance.bgImageN
      : AppConfig.instance.bgImage;

  final actions = [AppI18n.t('bg_image_blur'), AppI18n.t('select_image')];
  if (currentBgPath != null && currentBgPath.isNotEmpty) {
    actions.add(AppI18n.t('delete'));
  }

  unawaited(
    showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: actions.asMap().entries.map((entry) {
            return ListTile(
              title: Text(entry.value),
              onTap: () {
                Navigator.pop(context);
                switch (entry.key) {
                  case 0:
                    state._alertImageBlurring(isNight);
                    break;
                  case 1:
                    unawaited(state._pickBgImage(isNight));
                    break;
                  case 2:
                    state._requestRebuild();
                    if (isNight) {
                      AppConfig.instance.bgImageN = null;
                    } else {
                      AppConfig.instance.bgImage = null;
                    }
                    state._upTheme(isNight);
                    break;
                }
              },
            );
          }).toList(),
        ),
      ),
    ),
  );
}

/// 显示背景图片模糊度设置对话框（对应原项目 ThemeConfigFragment.alertImageBlurring Line 276-302）
void _alertImageBlurringImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
  required bool isNight,
}) {
  final blurringKey = isNight;
  int currentValue = blurringKey
      ? AppConfig.instance.bgImageNBlurring
      : AppConfig.instance.bgImageBlurring;

  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('bg_image_blur'.getString(context)),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Slider(
                  value: currentValue.toDouble(),
                  max: 25,
                  divisions: 25,
                  label: '$currentValue',
                  onChanged: (value) {
                    setDialogState(() => currentValue = value.round());
                  },
                ),
                Text(AppI18n.tFormat('blurriness_arg', [currentValue])),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              state._requestRebuild();
              if (isNight) {
                AppConfig.instance.bgImageNBlurring = currentValue;
              } else {
                AppConfig.instance.bgImageBlurring = currentValue;
              }
              state._upTheme(isNight);
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 保存主题配置（对应原项目 ThemeConfigFragment.alertSaveTheme Line 215-236）
Future<void> _alertSaveThemeImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
  required bool isNight,
}) async {
  final controller = TextEditingController();
  try {
    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('theme_name'.getString(context)),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              final themeName = controller.text.trim();
              if (themeName.isNotEmpty) {
                if (isNight) {
                  theme_config_helper.ThemeConfig.addConfig(
                    theme_config_helper.Config(
                      themeName: themeName,
                      isNightTheme: true,
                      primaryColor:
                          '#${AppConfig.instance.colorPrimaryNight.toRadixString(16).padLeft(8, '').substring(2)}',
                      accentColor:
                          '#${AppConfig.instance.colorAccentNight.toRadixString(16).padLeft(8, '').substring(2)}',
                      backgroundColor:
                          '#${AppConfig.instance.colorBackgroundNight.toRadixString(16).padLeft(8, '').substring(2)}',
                      bottomBackground:
                          '#${AppConfig.instance.colorBottomBackgroundNight.toRadixString(16).padLeft(8, '').substring(2)}',
                    ),
                  );
                } else {
                  theme_config_helper.ThemeConfig.addConfig(
                    theme_config_helper.Config(
                      themeName: themeName,
                      isNightTheme: false,
                      primaryColor:
                          '#${AppConfig.instance.colorPrimary.toRadixString(16).padLeft(8, '').substring(2)}',
                      accentColor:
                          '#${AppConfig.instance.colorAccent.toRadixString(16).padLeft(8, '').substring(2)}',
                      backgroundColor:
                          '#${AppConfig.instance.colorBackground.toRadixString(16).padLeft(8, '').substring(2)}',
                      bottomBackground:
                          '#${AppConfig.instance.colorBottomBackground.toRadixString(16).padLeft(8, '').substring(2)}',
                    ),
                  );
                }
                unawaited(theme_config_helper.ThemeConfig.save());
                if (state.mounted) {
                  ScaffoldMessenger.of(state.context).showSnackBar(
                    SnackBar(
                      content: Text(
                        AppI18n.tFormat('theme_saved_arg', [themeName]),
                      ),
                    ),
                  );
                }
              }
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    );
  } finally {
    controller.dispose();
  }
}

/// 显示工具栏高度设置对话框（对应原项目 ThemeConfigFragment barElevation Line 169-181）
void _showElevationDialogImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
}) {
  int selectedValue = AppConfig.instance.elevation;
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('navigation_bar_shadow'.getString(context)),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        if (selectedValue > 0) {
                          setDialogState(() => selectedValue--);
                        }
                      },
                    ),
                    Container(
                      width: 80,
                      alignment: Alignment.center,
                      child: Text(
                        '$selectedValue',
                        style: const TextStyle(fontSize: 24),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        if (selectedValue < 32) {
                          setDialogState(() => selectedValue++);
                        }
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              state._requestRebuild();
              // 对应原项目 ThemeConfigFragment: 默认写回 AppConst.sysElevation
              AppConfig.instance.elevation = AppConfig.sysElevation;
              postEvent('RECREATE', '');
              Navigator.pop(context);
            },
            child: Text('default_label'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              state._requestRebuild();
              AppConfig.instance.elevation = selectedValue;
              postEvent('RECREATE', '');
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示图标选择对话框（对应原项目 IconListPreference）
void _showLauncherIconDialogImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
}) {
  final launcherIconHelp = LauncherIconHelp();

  if (!launcherIconHelp.isSupported()) {
    ScaffoldMessenger.of(state.context).showSnackBar(
      SnackBar(content: Text(launcherIconHelp.getUnsupportedReason())),
    );
    return;
  }

  final currentIcon = AppConfig.instance.launcherIcon ?? 'ic_launcher';

  unawaited(
    showDialog(
      context: state.context,
      builder: (context) => AlertDialog(
        title: Text('change_app_icon'.getString(context)),
        content: SizedBox(
          width: 300,
          child: GridView.builder(
            shrinkWrap: true,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
            ),
            itemCount: LauncherIconHelp.availableIcons.length,
            itemBuilder: (_, index) {
              final iconInfo = LauncherIconHelp.availableIcons[index];
              final isSelected = iconInfo.key == currentIcon;
              return InkWell(
                onTap: () async {
                  final success = await launcherIconHelp.changeIcon(
                    iconInfo.key,
                  );
                  if (!state.mounted) return;
                  if (success) {
                    AppConfig.instance.launcherIcon = iconInfo.key;
                    Navigator.pop(state.context);
                    state._requestRebuild();
                    ScaffoldMessenger.of(state.context).showSnackBar(
                      SnackBar(
                        content: Text(
                          AppI18n.tFormat('icon_changed_to_arg', [
                            iconInfo.name,
                          ]),
                        ),
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(state.context).showSnackBar(
                      SnackBar(content: Text(AppI18n.t('icon_change_failed'))),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(8),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: isSelected
                          ? Color(
                              theme_config_helper.ThemeConfig.getAccentColor(),
                            )
                          : Colors.transparent,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Builder(
                        builder: (context) {
                          final iconBgColor = iconInfo.key == 'ic_launcher'
                              ? const Color(0xFF4D4D4D)
                              : iconInfo.key == 'Launcher1'
                              ? const Color(0xFFFDD835)
                              : iconInfo.key == 'Launcher2'
                              ? const Color(0xFFFAFAFA)
                              : iconInfo.key == 'Launcher3'
                              ? const Color(0xFFFFFFFF)
                              : iconInfo.key == 'Launcher4'
                              ? const Color(0xFF495867)
                              : iconInfo.key == 'Launcher5'
                              ? const Color(0xFFFAFAFA)
                              : const Color(0xFFEFEFEF);
                          final iconColor = ColorUtils.isColorLight(iconBgColor)
                              ? Colors.black
                              : Colors.white;
                          return Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              color: iconBgColor,
                            ),
                            child: Icon(
                              Icons.menu_book_rounded,
                              color: iconColor,
                              size: 24,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 4),
                      Text(
                        iconInfo.name,
                        style: TextStyle(
                          fontSize: 11,
                          color: isSelected
                              ? Color(
                                  theme_config_helper
                                      .ThemeConfig.getAccentColor(),
                                )
                              : null,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
        ],
      ),
    ),
  );
}

/// 显示字体缩放设置对话框（对应原项目 ThemeConfigFragment fontScale Line 183-195）
void _showFontScaleDialogImpl({
  required BuildContext context,
  required _ThemeConfigFragmentState state,
}) {
  int selectedValue = AppConfig.instance.fontScale;
  unawaited(
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('font_size'.getString(context)),
        content: StatefulBuilder(
          builder: (context, setDialogState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove),
                      onPressed: () {
                        if (selectedValue > 8) {
                          setDialogState(() => selectedValue--);
                        }
                      },
                    ),
                    Container(
                      width: 80,
                      alignment: Alignment.center,
                      child: Text(
                        selectedValue == 0
                            ? AppI18n.t('flow_sys')
                            : '${(selectedValue / 10).toStringAsFixed(1)}x',
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add),
                      onPressed: () {
                        if (selectedValue < 16) {
                          setDialogState(() => selectedValue++);
                        }
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () {
              state._requestRebuild();
              AppConfig.instance.fontScale = 0;
              postEvent('RECREATE', '');
              Navigator.pop(context);
            },
            child: Text('default_label'.getString(context)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('cancel'.getString(context)),
          ),
          TextButton(
            onPressed: () {
              state._requestRebuild();
              AppConfig.instance.fontScale = selectedValue;
              postEvent('RECREATE', '');
              Navigator.pop(context);
            },
            child: Text('confirm'.getString(context)),
          ),
        ],
      ),
    ),
  );
}
