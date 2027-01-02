/// RSS ViewModel - 对应原 Android 项目的 RssViewModel.kt
library;

import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_source.dart'; // RssSource
import 'package:legava/helpers/source/source_help.dart'; // SourceHelp
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'rss_view_model.g.dart';

/// RSS 状态
class RssState {
  final bool isLoading;
  final String? error;

  const RssState({this.isLoading = false, this.error});

  RssState copyWith({bool? isLoading, String? error}) {
    return RssState(isLoading: isLoading ?? this.isLoading, error: error);
  }
}

/// RSS ViewModel
@Riverpod(keepAlive: true)
class RssViewModel extends _$RssViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  @override
  RssState build() => const RssState();

  /// 置顶 订阅源
  ///
  /// 对应原项目: topSource(vararg sources: RssSource)
  Future<void> topSource(List<dynamic> sources) async {
    try {
      state = state.copyWith(isLoading: true);

      // 按 customOrder 排序（对应原项目 Line 15）
      sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取最小 order（对应原项目 Line 16）
      final minOrder = await _appDb.rssSourceDao.minOrder;

      final baseOrder = minOrder - 1;

      // 创建更新列表（对应原项目 Line 17-19）
      final updatedSources = <RssSource>[];
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i] as RssSource;
        updatedSources.add(source.copyWith(customOrder: baseOrder - i));
      }

      // 批量更新（对应原项目 Line 20: appDb.rssSourceDao.update(*array)）
      await _appDb.rssSourceDao.updateRssSource(rssSourcesList: updatedSources);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 置底 订阅源
  ///
  /// 对应原项目: bottomSource(vararg sources: RssSource)
  Future<void> bottomSource(List<dynamic> sources) async {
    try {
      state = state.copyWith(isLoading: true);

      // 按 customOrder 排序（对应原项目 Line 26）
      sources.sort((a, b) => a.customOrder.compareTo(b.customOrder));

      // 获取最大 order（对应原项目 Line 27）
      final maxOrder = await _appDb.rssSourceDao.maxOrder;

      final baseOrder = maxOrder + 1;

      // 创建更新列表（对应原项目 Line 28-30）
      final updatedSources = <RssSource>[];
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i] as RssSource;
        updatedSources.add(source.copyWith(customOrder: baseOrder + i));
      }

      // 批量更新（对应原项目 Line 31: appDb.rssSourceDao.update(*array)）
      await _appDb.rssSourceDao.updateRssSource(rssSourcesList: updatedSources);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 删除 订阅源
  ///
  /// 对应原项目: del(vararg rssSource: RssSource)
  Future<void> del(List<dynamic> rssSources) async {
    try {
      state = state.copyWith(isLoading: true);

      // 使用 SourceHelp.deleteRssSources 统一删除（对应原项目 Line 37）
      await SourceHelp.deleteRssSources(rssSources.cast());
    } catch (e) {
      state = state.copyWith(error: e.toString());
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 禁用 订阅源
  ///
  /// 对应原项目: disable(rssSource: RssSource)
  Future<void> disable(dynamic rssSource) async {
    try {
      state = state.copyWith(isLoading: true);

      // 设置为禁用
      rssSource.enabled = false;

      // 更新数据库（对齐原项目 RssSourceDao.update(rssSource)）
      // 注意：必须调用 updateRssSource 而非 drift 基类的 update(table)，
      // 后者返回 UpdateStatement 而非 Future，会导致数据未持久化。
      await _appDb.rssSourceDao.updateRssSource(
        rssSource: rssSource as RssSource,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString());
    } finally {
      state = state.copyWith(isLoading: false);
    }
  }

  /// 获取单个 URL
  ///
  /// 对应原项目: getSingleUrl(rssSource: RssSource, onSuccess: (url: String) -> Unit)
  Future<String?> getSingleUrl(dynamic rssSource) async {
    try {
      // rssSource 是 dynamic：必须显式收窄为 String，否则调用
      // startsWith('<js>', false) 会把 Kotlin 的 ignoreCase 参数当 Dart 位置参数，
      // 运行时抛 NoSuchMethodError 被 catch 吞掉 → 返回 null → 点击订阅源无任何反应。
      String? sortUrl = rssSource.sortUrl is String
          ? rssSource.sortUrl as String
          : null;

      if (sortUrl != null && sortUrl.isNotEmpty) {
        // 检查是否为 JavaScript 代码（对应原项目 Line 52-54）
        final lower = sortUrl.toLowerCase();
        if (lower.startsWith('<js>') || lower.startsWith('@js:')) {
          final jsStr = sortUrl.startsWith('@')
              ? sortUrl.substring(4)
              : sortUrl.substring(4, sortUrl.lastIndexOf('</js>'));

          // 执行 JavaScript 代码（对应原项目 Line 60-62）
          try {
            final result = (await rssSource.evalJSAsync(jsStr))?.toString();
            if (result != null && result.isNotEmpty) {
              sortUrl = result;
            }
          } catch (_) {
            // 忽略 JS 执行错误（对应原项目 RssViewModel.getSingleUrl 中 JS 执行失败不处理）
          }
        }

        // 解析 URL（处理 :: 分隔符）
        final resolved = sortUrl;
        if (resolved != null) {
          if (resolved.contains('::')) {
            return resolved.split('::')[1];
          }
          return resolved;
        }
      }

      // 返回源 URL
      return rssSource.sourceUrl is String
          ? rssSource.sourceUrl as String
          : null;
    } catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(error: e.toString());
      return null;
    }
  }
}
