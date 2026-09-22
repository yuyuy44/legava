/// 导入 HTTP TTS Notifier - 对应原项目 ImportHttpTtsViewModel
///
/// 功能：
/// - 从 JSON/URL 导入 HTTP TTS
/// - 对比现有 TTS（新增/更新）
/// - 批量选择/取消选择
/// - 导入到数据库
library;

import 'package:legava/utils/app_i18n.dart';
import '../../data/app_database.dart';
import '../../data/entities/http_tts.dart';
import '../../utils/json_utils.dart';
import 'association_import_helper.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'import_http_tts_view_model.g.dart';

/// HTTP TTS 项（包含选择状态）
class HttpTtsAdapter {
  final HttpTTS tts;
  final HttpTTS? existingTts;
  bool isSelected;

  HttpTtsAdapter({required this.tts, this.existingTts, this.isSelected = true});

  bool get isNew => existingTts == null;
  bool get isUpdate =>
      existingTts != null &&
      (existingTts?.lastUpdateTime ?? 0) < tts.lastUpdateTime;
}

/// 导入 HTTP TTS 状态
class ImportHttpTtsState {
  final List<HttpTtsAdapter> ttsList;
  final String? error;
  final bool isLoading;
  final int successCount;

  const ImportHttpTtsState({
    this.ttsList = const [],
    this.error,
    this.isLoading = false,
    this.successCount = 0,
  });

  /// 是否全选
  bool get isSelectAll {
    for (final item in ttsList) {
      if (!item.isSelected) {
        return false;
      }
    }
    return true;
  }

  /// 选中数量
  int get selectCount {
    var count = 0;
    for (final item in ttsList) {
      if (item.isSelected) {
        count++;
      }
    }
    return count;
  }

  ImportHttpTtsState copyWith({
    List<HttpTtsAdapter>? ttsList,
    String? error,
    bool? isLoading,
    int? successCount,
  }) {
    return ImportHttpTtsState(
      ttsList: ttsList ?? this.ttsList,
      error: error ?? this.error,
      isLoading: isLoading ?? this.isLoading,
      successCount: successCount ?? this.successCount,
    );
  }
}

/// 导入 HTTP TTS Notifier
@Riverpod(keepAlive: true)
class ImportHttpTtsViewModel extends _$ImportHttpTtsViewModel {
  @override
  ImportHttpTtsState build() => const ImportHttpTtsState();

  /// 导入 HTTP TTS（从 JSON 字符串/URL/URI）
  ///
  /// 对应原项目: ImportHttpTtsViewModel.importSource() L68-77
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

      // 解析 JSON 为 TTS 列表
      final ttsList = await _parseJsonToTts(jsonText);

      if (ttsList.isEmpty) {
        state = state.copyWith(isLoading: false, error: AppI18n.t('no_valid_http_tts'));
        return;
      }

      // 对比现有 TTS
      await _comparisonSource(ttsList);

      state = state.copyWith(isLoading: false, successCount: ttsList.length);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: AppI18n.tFormat('import_failed_format', [e]));
    }
  }

  /// 解析 JSON 为 TTS 列表
  ///
  /// 对应原项目: ImportHttpTtsViewModel.importSourceAwait() L79-101
  Future<List<HttpTTS>> _parseJsonToTts(String jsonText) async {
    final ttsList = <HttpTTS>[];

    try {
      // 尝试解析为数组
      final list = JsonUtils.fromJsonList<HttpTTS>(
        jsonText,
        (json) => HttpTTS.fromJson(json),
      );

      if (list != null && list.isNotEmpty) {
        ttsList.addAll(list);
        return ttsList;
      }

      // 尝试解析为单个对象
      final tts = JsonUtils.fromJson<HttpTTS>(
        jsonText,
        (json) => HttpTTS.fromJson(json),
      );

      if (tts != null) {
        ttsList.add(tts);
        return ttsList;
      }
    } catch (e) {
      throw Exception('JSON 解析失败: $e');
    }

    throw Exception('格式不对');
  }

  /// 对比现有 TTS
  ///
  /// 对应原项目: ImportHttpTtsViewModel.comparisonSource() L116-125
  Future<void> _comparisonSource(List<HttpTTS> newTtsList) async {
    final items = <HttpTtsAdapter>[];

    for (final tts in newTtsList) {
      // 查询现有 TTS（按 ID）
      final existingTts = await appDb.httpTTSDao.get(tts.id);

      // 判断是否需要选中（新 TTS 或需要更新）
      final shouldSelect =
          existingTts == null ||
          (existingTts.lastUpdateTime < tts.lastUpdateTime);

      items.add(
        HttpTtsAdapter(
          tts: tts,
          existingTts: existingTts,
          isSelected: shouldSelect,
        ),
      );
    }

    state = state.copyWith(ttsList: items);
  }

  /// 切换单个 TTS 的选择状态
  void toggleSelect(int index) {
    if (index < 0 || index >= state.ttsList.length) return;

    final updatedList = List<HttpTtsAdapter>.from(state.ttsList);
    updatedList[index] = HttpTtsAdapter(
      tts: updatedList[index].tts,
      existingTts: updatedList[index].existingTts,
      isSelected: !updatedList[index].isSelected,
    );

    state = state.copyWith(ttsList: updatedList);
  }

  /// 切换全选状态
  void toggleSelectAll() {
    final selectAll = !state.isSelectAll;
    final updatedList = state.ttsList.map((item) {
      return HttpTtsAdapter(
        tts: item.tts,
        existingTts: item.existingTts,
        isSelected: selectAll,
      );
    }).toList();

    state = state.copyWith(ttsList: updatedList);
  }

  /// 导入选中的 TTS 到数据库
  ///
  /// 对应原项目: ImportHttpTtsViewModel.importSelect() L54-66
  Future<void> importSelected() async {
    final selectedTts = <HttpTTS>[];

    for (final item in state.ttsList) {
      if (item.isSelected) {
        selectedTts.add(item.tts);
      }
    }

    if (selectedTts.isEmpty) {
      state = state.copyWith(error: AppI18n.t('no_selected_tts'));
      return;
    }

    try {
      // 批量插入数据库（单事务，避免逐条 await 的 N 次事务开销）
      await appDb.httpTTSDao.insertHttpTTS(ttsList: selectedTts);

      state = state.copyWith(error: null, successCount: selectedTts.length);
    } catch (e) {
      state = state.copyWith(error: AppI18n.tFormat('import_failed_format', [e]));
    }
  }

  /// 更新指定索引的 TTS（用于编辑功能）
  ///
  /// 对应原项目: ImportHttpTtsDialog.onCodeSave() L179-185
  void updateTts(int index, HttpTTS newTts) {
    if (index < 0 || index >= state.ttsList.length) return;

    final ttsList = List<HttpTtsAdapter>.from(state.ttsList);
    final oldAdapter = ttsList[index];

    // 创建新的 HttpTtsAdapter，保持选择状态和现有 TTS 信息
    ttsList[index] = HttpTtsAdapter(
      tts: newTts,
      existingTts: oldAdapter.existingTts,
      isSelected: oldAdapter.isSelected,
    );

    state = state.copyWith(ttsList: ttsList);
  }
}


