/// 导入主题 Notifier - 对应原项目 ImportThemeViewModel
///
/// 功能：
/// - 从 JSON/URL 导入主题配置
/// - 对比现有主题（新增/更新）
/// - 批量选择/取消选择
/// - 导入到 ThemeConfig
library;

import 'package:legava/utils/app_i18n.dart';
import '../../helpers/config/theme_config.dart';
import '../../utils/json_utils.dart';
import 'association_import_helper.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_theme_view_model.g.dart';

/// 主题项（包含选择状态）
class ThemeAdapter {
  final Config theme;
  final Config? existingTheme;
  bool isSelected;

  ThemeAdapter({required this.theme, this.existingTheme, this.isSelected = true});

  bool get isNew => existingTheme == null;
  bool get isUpdate => existingTheme != null && theme != existingTheme;
}

/// 导入主题状态
class ImportThemeState {
  final List<ThemeAdapter> themes;
  final String? error;
  final bool isLoading;
  final int successCount;

  const ImportThemeState({
    this.themes = const [],
    this.error,
    this.isLoading = false,
    this.successCount = 0,
  });

  /// 是否全选
  bool get isSelectAll {
    for (final item in themes) {
      if (!item.isSelected) {
        return false;
      }
    }
    return true;
  }

  /// 选中数量
  int get selectCount {
    var count = 0;
    for (final item in themes) {
      if (item.isSelected) {
        count++;
      }
    }
    return count;
  }

  ImportThemeState copyWith({
    List<ThemeAdapter>? themes,
    String? error,
    bool? isLoading,
    int? successCount,
  }) {
    return ImportThemeState(
      themes: themes ?? this.themes,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
    );
  }
}

/// 导入主题 Notifier
@Riverpod(keepAlive: true)
class ImportThemeViewModel extends _$ImportThemeViewModel {
  @override
  ImportThemeState build() => const ImportThemeState();

  /// 导入主题（从 JSON 字符串/URL/URI）
  ///
  /// 对应原项目: ImportThemeViewModel.importSource() L68-77
  Future<void> import(String text) async {
    state = state.copyWith(isLoading: true);

    try {
      // 判断输入类型并处理
      String jsonText;
      final trimmedText = text.trim();

      if (AssociationImportHelper.isAbsUrl(trimmedText)) {
        // URL 导入
        jsonText = await AssociationImportHelper.importFromUrl(trimmedText);
      } else if (AssociationImportHelper.isUri(trimmedText)) {
        // URI/文件导入
        jsonText = await AssociationImportHelper.importFromUri(trimmedText);
      } else {
        // 直接 JSON 字符串
        jsonText = trimmedText;
      }

      // 解析 JSON 为主题列表
      final themes = await _parseJsonToThemes(jsonText);

      if (themes.isEmpty) {
        state = state.copyWith(isLoading: false, error: AppI18n.t('no_valid_theme_config'));
        return;
      }

      // 对比现有主题
      await _comparisonSource(themes);

      state = state.copyWith(isLoading: false, successCount: themes.length);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: AppI18n.tFormat('import_failed_format', [e]));
    }
  }

  /// 解析 JSON 为主题列表
  ///
  /// 对应原项目: ImportThemeViewModel.importSourceAwait() L79-102
  Future<List<Config>> _parseJsonToThemes(String jsonText) async {
    final themes = <Config>[];

    try {
      // 尝试解析为数组
      final themeList = JsonUtils.fromJsonList<Config>(
        jsonText,
        (json) => Config.fromJson(json),
      );

      if (themeList != null && themeList.isNotEmpty) {
        themes.addAll(themeList);
        return themes;
      }

      // 尝试解析为单个对象
      final theme = JsonUtils.fromJson<Config>(
        jsonText,
        (json) => Config.fromJson(json),
      );

      if (theme != null) {
        themes.add(theme);
        return themes;
      }
    } catch (e) {
      throw Exception('JSON 解析失败: $e');
    }

    throw Exception('格式不对');
  }

  /// 对比现有主题
  ///
  /// 对应原项目: ImportThemeViewModel.comparisonSource() L117-128
  Future<void> _comparisonSource(List<Config> newThemes) async {
    final items = <ThemeAdapter>[];

    for (final theme in newThemes) {
      // 查询现有主题（按主题名称）
      final existingTheme = ThemeConfig.configList.firstWhere(
        (config) => config.themeName == theme.themeName,
        orElse: () => Config(
          themeName: '',
          isNightTheme: false,
          primaryColor: '',
          accentColor: '',
          backgroundColor: '',
          bottomBackground: '',
        ),
      );

      // 判断是否需要选中（新主题或需要更新）
      final shouldSelect =
          existingTheme.themeName.isEmpty || theme != existingTheme;

      items.add(
        ThemeAdapter(
          theme: theme,
          existingTheme: existingTheme.themeName.isEmpty ? null : existingTheme,
          isSelected: shouldSelect,
        ),
      );
    }

    state = state.copyWith(themes: items);
  }

  /// 切换单个主题的选择状态
  void toggleSelect(int index) {
    if (index < 0 || index >= state.themes.length) return;

    final updatedThemes = List<ThemeAdapter>.from(state.themes);
    updatedThemes[index] = ThemeAdapter(
      theme: updatedThemes[index].theme,
      existingTheme: updatedThemes[index].existingTheme,
      isSelected: !updatedThemes[index].isSelected,
    );

    state = state.copyWith(themes: updatedThemes);
  }

  /// 切换全选状态
  void toggleSelectAll() {
    final selectAll = !state.isSelectAll;
    final updatedThemes = state.themes.map((item) {
      return ThemeAdapter(
        theme: item.theme,
        existingTheme: item.existingTheme,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(themes: updatedThemes);
  }

  /// 导入选中的主题到 ThemeConfig
  ///
  /// 对应原项目: ImportThemeViewModel.importSelect() L56-66
  Future<void> importSelected() async {
    final selectedThemes = <Config>[];

    for (final item in state.themes) {
      if (item.isSelected) {
        selectedThemes.add(item.theme);
      }
    }

    if (selectedThemes.isEmpty) {
      state = state.copyWith(error: AppI18n.t('no_selected_theme'));
      return;
    }

    try {
      // 逐个添加到 ThemeConfig
      for (final theme in selectedThemes) {
        ThemeConfig.addConfig(theme);
      }

      state = state.copyWith(error: null, successCount: selectedThemes.length);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('import_failed_format', [e]));
    }
  }
}


