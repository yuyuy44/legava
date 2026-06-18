/// RSS 阅读 ViewModel - 对应原项目的 ReadRssViewModel.kt
library;

import 'package:flutter_riverpod/legacy.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_article.dart';
import 'package:legado_flutter/data/entities/rss_source.dart';
import 'package:legado_flutter/data/entities/rss_star.dart';
import 'package:legado_flutter/models/debug.dart';
import 'package:legado_flutter/models/rss/rss.dart'; // 添加 Rss 模块
import 'package:legado_flutter/services/tts_read_aloud_service.dart';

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

  // TTS 实例（对应原项目 Line 85）
  final TtsReadAloudService _ttsService = TtsReadAloudService();

  ReadRssViewModel() : super(const ReadRssState());

  /// 初始化数据
  Future<void> initData({
    required String origin,
    String? link,
    String? title,
  }) async {
    try {
      // 获取订阅源
      rssSource = await appDb.rssSourceDao.getByKey(origin);

      // 获取请求头（对应原项目 Line 44: headerMap = rssSource?.getHeaderMap()）
      headerMap = rssSource?.getHeaderMap() ?? {};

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
          // 否则加载内容（对应原项目 ReadRssViewModel.initData Line 48-53）
          final source = rssSource;
          if (source != null) {
            final ruleContent = source.ruleContent;
            if (ruleContent != null && ruleContent.isNotEmpty) {
              await _loadContent(article, ruleContent);
            } else {
              state = state.copyWith(url: article.link);
            }
          } else {
            // rssSource 为 null 时，直接使用 WebView 加载链接
            // 对应原项目: rssSource?.let { ... } ?: loadUrl(rssArticle.link, rssArticle.origin)
            state = state.copyWith(url: article.link);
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

      // 调用 Rss.getContentAwait（对应原项目 Line 66-89）
      final result = await RssNotifier.getContentAwait(
        article,
        ruleContent,
        source,
      );

      if (result.isNotEmpty) {
        // 保存文章内容到数据库
        article.description = result;
        await appDb.rssArticleDao.insertRssArticle(article: article);

        // 如果已收藏，同步更新收藏的描述
        if (rssStar != null) {
          rssStar!.description = result;
          await appDb.rssStarDao.updateRssStar(star: rssStar!);
        }

        state = state.copyWith(content: result);
      }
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
        await appDb.rssStarDao.deleteRssStar(
          origin: rssStar!.origin,
          link: rssStar!.link,
        );
        rssStar = null;
      } else if (rssArticle != null) {
        // 添加收藏
        final star = rssArticle!.toStar();
        await appDb.rssStarDao.insertRssStar(star: star);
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
        await appDb.rssStarDao.insertRssStar(star: star);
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
        await appDb.rssStarDao.updateRssStar(star: star);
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
        await appDb.rssStarDao.deleteRssStar(
          origin: rssStar!.origin,
          link: rssStar!.link,
        );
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

  /// 朗读（对应原项目 Line 345-361）
  Future<void> readAloud(String text) async {
    try {
      // 初始化 TTS（如果尚未初始化）
      await _ttsService.initTts();

      // 如果正在朗读，则停止
      if (_ttsService.isSpeaking) {
        await _ttsService.stopTts();
        state = state.copyWith(isTtsPlaying: false);
        return;
      }

      // 将文本分割成段落（对应原项目 Jsoup.parse(html).textArray()）
      final paragraphs = _splitIntoParagraphs(text);

      // 开始朗读
      await _ttsService.playWithContent(contentList: paragraphs);
      state = state.copyWith(isTtsPlaying: true);
    } catch (e) {
      Debug.log(msg: 'TTS 朗读失败: $e', print: false);
      state = state.copyWith(isTtsPlaying: false);
    }
  }

  /// 将文本分割成段落（对应原项目 Jsoup.parse(html).textArray()）
  List<String> _splitIntoParagraphs(String text) {
    // 清理 HTML 标签
    final cleanText = _removeHtmlTags(text);

    // 按换行符分割
    final lines = cleanText.split('\n');

    // 过滤空行并合并短行
    final paragraphs = <String>[];
    StringBuffer? currentParagraph;

    for (final line in lines) {
      final trimmedLine = line.trim();
      if (trimmedLine.isEmpty) {
        // 空行表示段落结束
        if (currentParagraph != null && currentParagraph.isNotEmpty) {
          paragraphs.add(currentParagraph.toString().trim());
          currentParagraph = null;
        }
      } else {
        // 非空行，添加到当前段落
        if (currentParagraph == null) {
          currentParagraph = StringBuffer();
        } else {
          currentParagraph.write(' ');
        }
        currentParagraph.write(trimmedLine);
      }
    }

    // 添加最后一个段落
    if (currentParagraph != null && currentParagraph.isNotEmpty) {
      paragraphs.add(currentParagraph.toString().trim());
    }

    return paragraphs.where((p) => p.isNotEmpty).toList();
  }

  /// 移除 HTML 标签（对应原项目 Jsoup.parse(html).text()）
  String _removeHtmlTags(String html) {
    try {
      // 使用 html 包解析 HTML 并提取文本
      final document = html_parser.parse(html);
      return document.body?.text ?? '';
    } catch (e) {
      // 如果解析失败，使用正则表达式作为后备方案
      Debug.log(msg: 'HTML 解析失败: $e', print: false);
      return html.replaceAll(RegExp(r'<[^>]*>'), '');
    }
  }

  /// 停止朗读
  Future<void> stopReadAloud() async {
    await _ttsService.stopTts();
    state = state.copyWith(isTtsPlaying: false);
  }

  /// 暂停朗读
  Future<void> pauseReadAloud() async {
    await _ttsService.pauseTts();
    state = state.copyWith(isTtsPlaying: false);
  }

  /// 继续朗读
  Future<void> resumeReadAloud() async {
    await _ttsService.resumeTts();
    state = state.copyWith(isTtsPlaying: true);
  }

  /// 获取 TTS 状态
  bool get isTtsSpeaking => _ttsService.isSpeaking;
}

final readRssViewModelProvider =
    StateNotifierProvider<ReadRssViewModel, ReadRssState>((ref) {
      return ReadRssViewModel();
    });
