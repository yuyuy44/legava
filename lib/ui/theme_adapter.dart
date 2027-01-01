/// 主题适配器 - 将 ThemeConfig 集成到 Flutter Material 主题
///
/// 对应原项目：io.legado.app.help.config.ThemeConfig
///
/// 功能：
/// - 根据 AppConfig 配置生成 ThemeData
/// - 支持亮色/暗色模式
/// - 支持自定义主色调、强调色、背景色、底部背景色
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

import '../helpers/config/app_config.dart'; // AppConfig
import '../utils/color_utils.dart'; // ColorUtils

/// 主题适配器
class ThemeAdapter {
  /// 根据 AppConfig 生成亮色主题（对应原项目 ThemeConfig.applyTheme 日间模式）
  static ThemeData get lightTheme {
    final config = AppConfig.instance;
    // EInk 的黑白由派生值提供，不读（也不写）用户保存的配色。
    final isEInk = config.isEInkMode;
    return _buildTheme(
      primaryColor: Color(isEInk ? 0xFFFFFFFF : config.colorPrimary),
      // 用固定的日间强调色：两套 ThemeData 在构建时同时存在，
      // 若用动态的 getAccentColor()，切主题后 darkTheme 里仍是旧值
      accentColor: Color(isEInk ? 0xFF000000 : config.colorAccent),
      backgroundColor: Color(isEInk ? 0xFFFFFFFF : config.colorBackground),
      bottomBackground: Color(
        isEInk ? 0xFFFFFFFF : config.colorBottomBackground,
      ),
      brightness: Brightness.light,
    );
  }

  /// 根据 AppConfig 生成暗色主题（对应原项目 ThemeConfig.applyTheme 夜间模式）
  static ThemeData get darkTheme {
    final config = AppConfig.instance;
    return _buildTheme(
      primaryColor: Color(config.colorPrimaryNight),
      // 用固定的夜间强调色（理由同 lightTheme）
      accentColor: Color(
        config.isEInkMode ? 0xFF000000 : config.colorAccentNight,
      ),
      backgroundColor: Color(config.colorBackgroundNight),
      bottomBackground: Color(config.colorBottomBackgroundNight),
      brightness: Brightness.dark,
    );
  }

  /// 构建主题（统一亮色/暗色主题构建逻辑）
  ///
  /// **关键设计**：
  /// 直接构造 [ColorScheme] 而非使用 [ColorScheme.fromSeed]，
  /// 因为 `fromSeed` 生成的 surface container 变体（surfaceContainer, surfaceContainerHigh 等）
  /// 来自种子色的色调调色板，与显式设置的 `surface` 不一致，
  /// 导致 M3 组件（AlertDialog, PopupMenu, Dialog 等）使用不匹配的颜色。
  static ThemeData _buildTheme({
    required Color primaryColor,
    required Color accentColor,
    required Color backgroundColor,
    required Color bottomBackground,
    required Brightness brightness,
  }) {
    final isLight = brightness == Brightness.light;
    // iOS 习惯分支：仅调整系统控件观感，不改动业务配色与布局逻辑
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;

    // 对应原项目 MaterialValueHelper.kt
    // isDarkTheme = isColorLight(primaryColor)
    final isPrimaryLight = ColorUtils.isColorLight(primaryColor);
    // primaryTextColor: 用于 primaryColor 背景上的文字（如 AppBar 标题/图标）
    final primaryTextColor = ColorUtils.getPrimaryTextColor(isPrimaryLight);

    // onSurface: 用于 backgroundColor 背景上的文字（如列表项、正文）
    // 对应原项目 styles.xml: Style.Text.Primary.Normal textColor = #000 (light) / #FFF (dark)
    // 使用 getPrimaryTextColor 按 backgroundColor 亮度计算
    final isBgLight = ColorUtils.isColorLight(backgroundColor);
    final onSurfaceColor = ColorUtils.getPrimaryTextColor(isBgLight);

    // onSurfaceVariant: 次要文字色（对应原项目 Style.Text.Second.Normal = #676767 / #B3FFFFFF）
    final onSurfaceVariantColor = ColorUtils.getSecondaryTextColor(isBgLight);

    // 底部导航栏文字/图标色（对应原项目 ThemeBottomNavigationVIew）
    final isBottomBgLight = ColorUtils.isColorLight(bottomBackground);
    final secondaryTextColor = ColorUtils.getSecondaryTextColor(
      isBottomBgLight,
    );

    // onSecondary: 用于 accentColor 背景上的文字
    final isAccentLight = ColorUtils.isColorLight(accentColor);
    final onSecondaryColor = ColorUtils.getPrimaryTextColor(isAccentLight);

    // outline: 边框色（对应原项目 Style.Text.Second.Normal = #676767）
    // 暗色模式使用 ate_secondary_text_dark = #B3FFFFFF (alpha=B3, RGB=FFFFFF)
    final outlineColor = isLight
        ? const Color(0xFF676767) // md_grey_500 (#676767)
        : const Color(0xB3FFFFFF); // ate_secondary_text_dark (#B3FFFFFF)

    // 直接构造 ColorScheme，所有 surface 变体统一使用 backgroundColor
    // 避免 fromSeed 生成的色调与显式 surface 不一致
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: primaryColor,
      onPrimary: primaryTextColor,
      primaryContainer: isLight
          ? ColorUtils.lighten(primaryColor, 0.2)
          : ColorUtils.darken(primaryColor, 0.2),
      onPrimaryContainer: isLight
          ? ColorUtils.getPrimaryTextColor(
              ColorUtils.isColorLight(ColorUtils.lighten(primaryColor, 0.2)),
            )
          : Colors.white,
      secondary: accentColor,
      onSecondary: onSecondaryColor,
      secondaryContainer: isLight
          ? ColorUtils.lighten(accentColor, 0.3)
          : ColorUtils.darken(accentColor, 0.2),
      onSecondaryContainer: isLight
          ? ColorUtils.getPrimaryTextColor(
              ColorUtils.isColorLight(ColorUtils.lighten(accentColor, 0.3)),
            )
          : Colors.white,
      tertiary: accentColor,
      onTertiary: onSecondaryColor,
      tertiaryContainer: isLight
          ? ColorUtils.lighten(accentColor, 0.3)
          : ColorUtils.darken(accentColor, 0.2),
      onTertiaryContainer: isLight
          ? ColorUtils.getPrimaryTextColor(
              ColorUtils.isColorLight(ColorUtils.lighten(accentColor, 0.3)),
            )
          : Colors.white,
      error: const Color(0xFFB00020),
      onError: Colors.white,
      errorContainer: isLight
          ? const Color(0xFFFFDAD6)
          : const Color(0xFF93000A),
      onErrorContainer: isLight
          ? const Color(0xFF410002)
          : const Color(0xFFFFDAD6),
      surface: backgroundColor,
      onSurface: onSurfaceColor,
      surfaceContainerLowest: backgroundColor,
      surfaceContainerLow: backgroundColor,
      surfaceContainer: backgroundColor,
      surfaceContainerHigh: backgroundColor,
      surfaceContainerHighest: backgroundColor,
      onSurfaceVariant: onSurfaceVariantColor,
      outline: outlineColor,
      outlineVariant: outlineColor.withValues(alpha: 0.5),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: isLight
          ? const Color(0xFF313031)
          : const Color(0xFFE6E1E5),
      onInverseSurface: isLight
          ? const Color(0xFFE6E1E5)
          : const Color(0xFF313031),
      inversePrimary: isLight
          ? ColorUtils.darken(primaryColor, 0.2)
          : ColorUtils.lighten(primaryColor, 0.2),
      // M3 中 surfaceTint 会通过 elevation overlay 给所有 surface 色组件（包括 AppBar）
      // 叠加一层色调，导致 backgroundColor 被遮盖/变色。
      // 设置为 transparent 确保 AppBar 等组件显示原始 backgroundColor
      surfaceTint: Colors.transparent,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: backgroundColor,
      // 对应原项目 selector_image.xml:
      //   pressed = #63ACACAC, focused = #63858585
      // 用于 BottomNavigationBar 的 hover/press overlay（矩形，覆盖整个 item 区域）
      splashColor: const Color(0x63ACACAC),
      highlightColor: const Color(0x63858585),
      // 卡片背景色（对应原项目 background_card = md_grey_100）
      cardColor: backgroundColor,
      dividerColor: isLight
          ? const Color(0x66666666) // divider = #66666666
          : const Color(0x66FFFFFF),
      hintColor: onSurfaceVariantColor.withValues(alpha: 0.6),
      appBarTheme: AppBarTheme(
        // 对齐原项目 Toolbar 默认左对齐（非居中）
        centerTitle: false,
        // 对应原项目 TitleBar.kt: `elevation = context.elevation`，
        // 默认 design_appbar_elevation = 4dp（AppConfig.sysElevation），
        // EInk 模式为 0，且可在「界面设置 - 工具栏阴影」里调。
        //
        // 之前写死 0：AppBar 底边完全没有阴影，列表首项那 36dp 设计留白
        // 变成一整块纯背景色，看起来像一段突兀的间隔；原生有一道 4dp
        // 阴影压在留白上沿，视觉上要紧凑得多。
        elevation: isIOS ? 0 : AppConfig.instance.elevation.toDouble(),
        // 原项目 TitleBar 设了 `stateListAnimator = null`，阴影是恒定的，
        // 不随列表滚动变化。M3 里让滚动前后取同一个值即可；
        // surfaceTintColor 已置 transparent，所以滚动时背景色仍不会变。
        scrolledUnderElevation: isIOS
            ? 0
            : AppConfig.instance.elevation.toDouble(),
        backgroundColor: primaryColor,
        // 对齐原项目：前景色按 primaryColor 亮度计算
        // 对应 MaterialValueHelper: isDarkTheme = isColorLight(primaryColor)
        foregroundColor: primaryTextColor,
        // M3 默认会通过 surfaceTintColor 给 AppBar 背景叠加一层色调（elevation overlay），
        // 导致 backgroundColor（primaryColor）被遮盖/变色。设置为 transparent 以显示原始 primaryColor
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: primaryTextColor,
          fontSize: isIOS ? 17 : 20,
          fontWeight: isIOS ? FontWeight.w600 : FontWeight.w500,
        ),
        iconTheme: IconThemeData(color: primaryTextColor),
        // actions 区图标主题（更多菜单等按钮）。
        //
        // 原先缺失，而 AppBar 的 PopupMenuButton（更多菜单）不会从
        // iconTheme 取色，落到默认黑色，与同排按钮不一致。
        // 补上后 AppBar 会用它包裹 actions，无需在 41 处逐个指定 iconColor。
        actionsIconTheme: IconThemeData(color: primaryTextColor),
      ),
      // 对应原项目 ThemeBottomNavigationVIew（继承 BottomNavigationView, Material 2）
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: bottomBackground,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: accentColor,
        unselectedItemColor: secondaryTextColor,
        showSelectedLabels: false,
        showUnselectedLabels: false,
        // 对应原项目 ThemeBottomNavigationVIew.init: elevation = context.elevation
        elevation: AppConfig.instance.elevation.toDouble(),
      ),
      navigationBarTheme: _buildNavigationBarTheme(
        bottomBackground: bottomBackground,
        accentColor: accentColor,
      ),
      // 对话框主题（对应原项目 AlertDialog 默认背景 = surface）
      dialogTheme: DialogThemeData(
        backgroundColor: backgroundColor,
        surfaceTintColor: onSurfaceColor,
        elevation: 0,
        shape: isIOS
            ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))
            : null,
      ),
      // 弹出菜单主题（对应原项目 Style.PopupMenu + Style.MenuItemText）
      // 原项目 popupBackground = bg_popup_menu（浅色背景）
      // 原项目 itemTextAppearance textColor = menu_color_default (#383838)
      popupMenuTheme: PopupMenuThemeData(
        color: backgroundColor,
        surfaceTintColor: Colors.transparent,
        textStyle: TextStyle(color: onSurfaceColor, fontSize: 16),
        labelTextStyle: WidgetStateProperty.all(
          TextStyle(color: onSurfaceColor, fontSize: 16),
        ),
        // ⚠️ 这里**不要**设置 iconColor。
        //
        // PopupMenuButton 的取色顺序是：
        //   widget.iconColor ?? popupMenuTheme.iconColor ?? IconTheme.of(context).color
        // 一旦全局设了 popupMenuTheme.iconColor，就会**盖掉** AppBar 的
        // actionsIconTheme —— 于是 AppBar（primaryColor 底）上的「更多菜单」
        // 图标用 body 文字色，看起来就是颜色不对。之前每次都在页面里单独
        // 指定颜色、或补 appBarTheme.actionsIconTheme，都被这个全局值盖掉，
        // 所以同类问题反复出现。
        //
        // 去掉后：AppBar 里回落到 actionsIconTheme（primaryTextColor），
        // 正文里回落到全局 iconTheme（onSurfaceColor），二者都正确。
        elevation: 2,
      ),
      // 卡片主题（对应原项目 background_card）
      cardTheme: CardThemeData(
        color: backgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
      ),
      // 列表项主题
      listTileTheme: ListTileThemeData(
        iconColor: onSurfaceColor,
        textColor: onSurfaceColor,
      ),
      // 图标主题（body 区域的图标）
      iconTheme: IconThemeData(color: onSurfaceColor),
      // 文本主题（对应原项目 styles.xml: #000 / #676767）
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: onSurfaceColor),
        bodyMedium: TextStyle(color: onSurfaceColor),
        bodySmall: TextStyle(color: onSurfaceVariantColor),
        titleLarge: TextStyle(color: onSurfaceColor),
        titleMedium: TextStyle(color: onSurfaceColor),
        titleSmall: TextStyle(color: onSurfaceColor),
        labelLarge: TextStyle(color: onSurfaceColor),
        labelMedium: TextStyle(color: onSurfaceVariantColor),
        labelSmall: TextStyle(color: onSurfaceVariantColor),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: primaryTextColor,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accentColor),
      ),
      // OutlinedButton 主题（对应原项目 Button 默认使用 colorAccent）
      // M3 默认 OutlinedButton 文字色为 colorScheme.primary（primaryColor），
      // 在浅色背景上可能对比度不足。改用 accentColor 提高可见性，对齐原项目按钮配色
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentColor,
          side: BorderSide(color: accentColor.withValues(alpha: 0.6)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primaryColor,
        foregroundColor: primaryTextColor,
      ),
      // 输入框主题（对应原项目 EditText 默认样式）
      inputDecorationTheme: InputDecorationTheme(
        labelStyle: TextStyle(color: onSurfaceVariantColor),
        hintStyle: TextStyle(
          color: onSurfaceVariantColor.withValues(alpha: 0.6),
        ),
        iconColor: onSurfaceVariantColor,
        prefixIconColor: onSurfaceVariantColor,
        suffixIconColor: onSurfaceVariantColor,
      ),
      // 复选框/单选框主题（对应原项目 checkbox 颜色 = colorAccent）
      // checkColor 对齐原项目: isColorLight(accentColor) ? BLACK : WHITE
      // Material 3 默认 checkColor 为白色，浅色 accentColor 时勾选符号不可见
      checkboxTheme: CheckboxThemeData(
        // iOS 勾选控件为圆形（对齐 Reminders / 设置习惯）
        shape: isIOS ? const CircleBorder() : null,
        side: isIOS ? BorderSide(color: outlineColor, width: 1.5) : null,
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return accentColor;
          }
          return null;
        }),
        checkColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return ColorUtils.isColorLight(accentColor)
                ? Colors.black
                : Colors.white;
          }
          return null;
        }),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return accentColor;
          }
          return null;
        }),
      ),
      // 开关主题（对应原项目 switch 颜色 = colorAccent）
      switchTheme: SwitchThemeData(
        // iOS UISwitch：无描边胶囊轨道，关闭态灰色、开启态强调色 50%
        trackOutlineColor: isIOS
            ? WidgetStateProperty.all(Colors.transparent)
            : null,
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return accentColor.withValues(alpha: 0.5);
          }
          return isIOS
              ? (isLight ? const Color(0xFFE9E9EA) : const Color(0xFF39393D))
              : null;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (isIOS) {
            return states.contains(WidgetState.selected)
                ? accentColor
                : Colors.white;
          }
          if (states.contains(WidgetState.selected)) return accentColor;
          return null;
        }),
        splashRadius: isIOS ? 20 : null,
      ),
      // SnackBar 主题
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isIOS
            ? (isLight ? const Color(0xD9333333) : const Color(0xE5F5F5F5))
            : (isLight ? const Color(0xFF323232) : const Color(0xFFF5F5F5)),
        contentTextStyle: isLight
            ? const TextStyle(color: Colors.white)
            : const TextStyle(color: Colors.black),
        // 上游用 Toast（浮层，不参与布局）。本端 SnackBar 默认 fixed 模式
        // 会被 Scaffold 的底栏/SafeArea 顶起，在没底栏的阅读页也留出空白。
        // floating 让它浮在内容之上，不推挤布局、不吃底栏高度。
        behavior: SnackBarBehavior.floating,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      tabBarTheme: TabBarThemeData(indicatorColor: accentColor),
    );
  }

  /// 构建底部导航栏主题（对应原项目 ThemeBottomNavigationVIew）
  ///
  /// 原项目逻辑：
  /// - 背景色 = bottomBackground
  /// - 默认图标/文字色 = getSecondaryTextColor(isColorLight(bgColor))
  /// - 选中图标/文字色 = accentColor
  /// - 无圆角矩形指示器（itemActiveIndicatorStyle = transparent）
  /// - labelVisibilityMode = unlabeled（隐藏标签）
  static NavigationBarThemeData _buildNavigationBarTheme({
    required Color bottomBackground,
    required Color accentColor,
  }) {
    final isBottomBgLight = ColorUtils.isColorLight(bottomBackground);
    final secondaryTextColor = ColorUtils.getSecondaryTextColor(
      isBottomBgLight,
    );

    return NavigationBarThemeData(
      backgroundColor: bottomBackground,
      // 无圆角矩形指示器（对应原项目 itemActiveIndicatorStyle = @color/transparent）
      indicatorColor: Colors.transparent,
      // 图标颜色：选中=accentColor（红色），默认=secondaryTextColor
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return IconThemeData(color: accentColor);
        }
        return IconThemeData(color: secondaryTextColor);
      }),
      // 对应原项目 selector_image.xml：pressed=#63ACACAC, focused=#63858585
      // 实现"鼠标放置在上方时背景加深"
      overlayColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.pressed)) {
          return const Color(0x63ACACAC);
        }
        if (states.contains(WidgetState.focused) ||
            states.contains(WidgetState.hovered)) {
          return const Color(0x63858585);
        }
        return Colors.transparent;
      }),
      // 隐藏标签（对应原项目 labelVisibilityMode = unlabeled）
      labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return TextStyle(color: accentColor, fontSize: 12);
        }
        return TextStyle(color: secondaryTextColor, fontSize: 12);
      }),
    );
  }

  /// 获取主题模式（对应原项目 AppConfig.themeMode Line 39 + isNightTheme Line 100-115）
  ///
  /// 返回值：
  /// - ThemeMode.light: 浅色模式（"1"）或墨水屏（"3"）
  /// - ThemeMode.dark: 深色模式（"2"）
  /// - ThemeMode.system: 跟随系统（"0"）
  static ThemeMode get themeMode {
    final mode = AppConfig.instance.themeMode;
    switch (mode) {
      case '0':
        return ThemeMode.system; // 跟随系统
      case '1':
        return ThemeMode.light; // 浅色模式
      case '2':
        return ThemeMode.dark; // 深色模式
      case '3':
        return ThemeMode.light; // 墨水屏（使用浅色背景）
      default:
        return ThemeMode.system; // 默认跟随系统
    }
  }
}
