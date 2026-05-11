/// RSS 阅读 ViewModel - 对应原项目的 ReadRssViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/data/entities/rss_star.dart';
import 'package:legado_flutter/models/debug.dart';

/// RSS 阅读状态
class ReadRssState {
  final String? content;
  final String? url;
  final bool isStarred;
  final bool isTtsPlaying;

  const ReadRssState({
    this.content,
    this.url,
    this.isStarred = false,
    this.isTtsPlaying = false,
  });

  ReadRssState copyWith({
    String? content,
    String? url,
    bool? isStarred,
    bool? isTtsPlaying,
  }) {
    return ReadRssState(
      content: content ?? this.content,
      url: url ?? this.url,
      isStarred: isStarred ?? this.isStarred,
      isTtsPlaying: isTtsPlaying ?? this.isTtsPlaying,
    );
  }
}

/// RSS 阅读 ViewModel
class ReadRssViewModel extends StateNotifier<ReadRssState> {
  RssSource? rssSource;
  RssArticle? rssArticle;
  RssStar? rssStar;
  Map<String, String> headerMap = {};

  ReadRssViewModel() : super(const ReadRssState());

  /// 初始化数据
  Future<void> initData({
    required String origin,
    String? link,
    String? title,
  }) async {
    try {
      // 获取 RSS 源
      rssSource = await appDb.rssSourceDao.getByKey(origin);

      if (link != null) {
        // 获取收藏
        rssStar = await appDb.rssStarDao.get(origin, link);

        // 获取文章
        rssArticle =
            rssStar?.toRssArticle() ??
            await appDb.rssArticleDao.get(origin, link);

        final article = rssArticle;
        if (article == null) return;

        // 如果有描述，直接显示
        if (article.description != null && article.description!.isNotEmpty) {
          state = state.copyWith(content: article.description);
        } else {
          // 否则加载内容
          final source = rssSource;
          if (source != null) {
            final ruleContent = source.ruleContent;
            if (ruleContent != null && ruleContent.isNotEmpty) {
              await _loadContent(article, ruleContent);
            } else {
              state = state.copyWith(url: article.link);
            }
          }
        }
      } else {
        // 没有链接，显示源主页
        final ruleContent = rssSource?.ruleContent;
        if (ruleContent == null || ruleContent.isEmpty) {
          state = state.copyWith(url: origin);
        } else {
          final article = RssArticle(
            origin: origin,
            link: origin,
            title: rssSource!.sourceName,
          );
          await _loadContent(article, ruleContent);
        }
      }

      // 更新收藏状态
      state = state.copyWith(isStarred: rssStar != null);
    } catch (e) {
      Debug.log(msg: 'RSS阅读初始化失败: $e', print: false);
    }
  }

  /// 加载内容
  Future<void> _loadContent(RssArticle article, String ruleContent) async {
    try {
      final source = rssSource;
      if (source == null) return;

      // TODO: 实现 Rss.getContent
      // final result = await Rss.getContent(
      //   article: article,
      //   ruleContent: ruleContent,
      //   source: source,
      // );

      // 临时实现：直接使用链接
      state = state.copyWith(url: article.link);

      /*
      if (result != null) {
        article.description = result;
        await appDb.rssArticleDao.insert(article);
        
        rssStar?.let((star) async {
          star.description = result;
          await appDb.rssStarDao.insert(star);
        });

        state = state.copyWith(content: result);
      }
      */
    } catch (e) {
      state = state.copyWith(content: '加载正文失败\n$e');
      Debug.log(msg: '加载内容失败: $e', print: false);
    }
  }

  /// 刷新
  Future<void> refresh() async {
    final article = rssArticle;
    if (article == null) return;

    if (article.description != null && article.description!.isNotEmpty) {
      return;
    }

    final source = rssSource;
    if (source == null) {
      Debug.log(msg: '订阅源不存在', print: false);
      return;
    }

    final ruleContent = source.ruleContent;
    if (ruleContent != null && ruleContent.isNotEmpty) {
      await _loadContent(article, ruleContent);
    }
  }

  /// 收藏/取消收藏
  Future<void> favorite() async {
    try {
      if (rssStar != null) {
        // 取消收藏
        await appDb.rssStarDao.deleteOne(rssStar!.origin, rssStar!.link);
        rssStar = null;
      } else if (rssArticle != null) {
        // 添加收藏
        final star = rssArticle!.toStar();
        await appDb.rssStarDao.insert(star);
        rssStar = star;
      }
      state = state.copyWith(isStarred: rssStar != null);
    } catch (e) {
      Debug.log(msg: '收藏操作失败: $e', print: false);
    }
  }

  /// 添加收藏
  Future<void> addFavorite() async {
    try {
      if (rssStar == null && rssArticle != null) {
        final star = rssArticle!.toStar();
        await appDb.rssStarDao.insert(star);
        rssStar = star;
        state = state.copyWith(isStarred: true);
      }
    } catch (e) {
      Debug.log(msg: '添加收藏失败: $e', print: false);
    }
  }

  /// 更新收藏
  Future<void> updateFavorite() async {
    try {
      if (rssArticle != null) {
        final star = rssArticle!.toStar();
        await appDb.rssStarDao.update(star);
        rssStar = star;
        state = state.copyWith(isStarred: true);
      }
    } catch (e) {
      Debug.log(msg: '更新收藏失败: $e', print: false);
    }
  }

  /// 删除收藏
  Future<void> delFavorite() async {
    try {
      if (rssStar != null) {
        await appDb.rssStarDao.deleteOne(rssStar!.origin, rssStar!.link);
        rssStar = null;
        state = state.copyWith(isStarred: false);
      }
    } catch (e) {
      Debug.log(msg: '删除收藏失败: $e', print: false);
    }
  }

  /// 清理 HTML（添加样式）
  String clHtml(String content) {
    final style = rssSource?.style;

    if (style != null && style.isNotEmpty) {
      return '''
        <style>
          $style
        </style>
        $content
      ''';
    } else if (RegExp(r'<style>').hasMatch(content)) {
      return content;
    } else {
      return '''
        <style>
          img{max-width:100% !important; width:auto; height:auto;}
          video{object-fit:fill; max-width:100% !important; width:auto; height:auto;}
          body{word-wrap:break-word; height:auto;max-width: 100%; width:auto;}
        </style>
        $content
      ''';
    }
  }
}

final readRssViewModelProvider =
    StateNotifierProvider<ReadRssViewModel, ReadRssState>((ref) {
      return ReadRssViewModel();
    });
