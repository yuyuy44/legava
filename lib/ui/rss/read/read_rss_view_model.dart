/// RSS 阅读 ViewModel - 对应原项目的 ReadRssViewModel.kt
library;

import 'package:legava/generated/i18n_keys.dart';

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:legava/constants/app_const.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/data/entities/rss_source.dart';
import 'package:legava/data/entities/rss_star.dart';
import 'package:legava/models/debug.dart';
import 'package:legava/view_models/rss.dart'; // 添加 Rss 模块
import 'package:legava/services/tts_read_aloud_service.dart';
import 'package:legava/utils/a_cache.dart';
import 'package:legava/utils/app_i18n.dart';

import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'read_rss_view_model.g.dart';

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
///
/// 刻意**不**用 keepAlive：改为 family 后每个 (origin, link) 一份实例，
/// 若再 keepAlive，读过的文章状态（含整篇 HTML 正文）会一直累积。
/// autoDispose 下页面关闭即释放；阅读页是唯一监听者且用 ref.watch，
/// 页面存在期间不会被回收。
@Riverpod()
class ReadRssViewModel extends _$ReadRssViewModel {
  /// 数据库（经 provider 获取，测试可 override）
  /// 见 [appDatabaseProvider]——暴露的仍是同一个 appDb 单例，行为不变。
  AppDb get _appDb => ref.read(appDatabaseProvider);
  RssSource? rssSource;
  RssArticle? rssArticle;
  RssStar? rssStar;
  Map<String, String> headerMap = {};

  // TTS 实例（对应原项目 Line 85）
  final TtsReadAloudService _ttsService = TtsReadAloudService();

  /// 正文解析的超时时间
  ///
  /// `_loadContent` 要走网络请求并执行 JS 规则，实测存在长时间不返回的情况，
  /// 会让页面一直停在「加载中」。超时后退化为直接用链接打开。
  static const Duration _contentLoadTimeout = Duration(seconds: 20);

  /// family 参数：订阅源标识 + 文章链接
  ///
  /// 二者共同决定「这是哪一篇」，作为 provider 的 key。不同文章各自持有
  /// 独立的实例与 state，**从根本上不会串味**，也就不需要在各处手动重置
  /// （原先 keepAlive 单实例会让上一篇的 url/content 残留到下一篇）。
  ///
  /// 仍保留 keepAlive（符合项目迁移约定），改为 family 只是把状态按条目
  /// 隔离，不改变生命周期语义。
  late final String _origin;
  late final String? _link;

  @override
  ReadRssState build(String origin, String? link) {
    _origin = origin;
    _link = link;
    return const ReadRssState();
  }

  /// 当前渲染的是否为「启动页」（`RssSource.startHtml`）
  ///
  /// 启动页使用 `startStyle ?: style`（上游 `clHtml(html, startStyle ?: style)`），
  /// 且不参与正文解析流程。
  bool isStartHtml = false;

  /// 把 `startJs` 注入到 HTML 的 `</body>` 前（对应上游 `loadStartHtml`）
  static String injectStartJs(String html, String? startJs) {
    if (startJs == null || startJs.trim().isEmpty) return html;
    final script = '<script>$startJs</script>';
    final bodyEnd = html.indexOf('</body>');
    if (bodyEnd >= 0) {
      return '${html.substring(0, bodyEnd)}$script${html.substring(bodyEnd)}';
    }
    final bodyEndUpper = html.indexOf('</BODY>');
    if (bodyEndUpper >= 0) {
      return '${html.substring(0, bodyEndUpper)}$script'
          '${html.substring(bodyEndUpper)}';
    }
    return '$html$script';
  }

  /// 初始化数据
  ///
  /// origin / link 已由 family 参数提供，此处只需可选的标题。
  /// [startHtml] 非空时渲染启动页（对应上游 `ReadRssActivity` 的 startHtml extra）。
  Future<void> initData({String? title, String? startHtml}) async {
    final origin = _origin;
    final link = _link;
    try {
      // 获取订阅源
      rssSource = await _appDb.rssSourceDao.getByKey(origin);

      // 获取请求头（对应原项目 Line 44: headerMap = rssSource?.getHeaderMap()）
      headerMap = rssSource?.getHeaderMap() ?? {};

      // 启动页：直接渲染（对应上游 loadStartHtml），不请求正文
      if (startHtml != null && startHtml.trim().isNotEmpty) {
        isStartHtml = true;
        if (!ref.mounted) return;
        state = state.copyWith(
          content: injectStartJs(startHtml, rssSource?.startJs),
        );
        return;
      }

      if (link != null) {
        // 获取收藏 / 文章。
        //
        // 这两次查询单独 try：此前任一抛异常都会跳到外层 catch，
        // state 完全不更新，页面永久停在「加载中」——表现为打开文章一片空白。
        // 而单 url 模式（link == null）不做这两次查询，所以唯独它能正常打开。
        try {
          rssStar = await _appDb.rssStarDao.get(origin, link);
        } catch (e) {
          Debug.log(msg: '查询收藏失败: $e', print: false);
          rssStar = null;
        }
        try {
          rssArticle =
              rssStar?.toRssArticle() ??
              await _appDb.rssArticleDao.get(origin, link);
        } catch (e) {
          Debug.log(msg: '查询文章失败: $e', print: false);
          rssArticle = null;
        }

        final article = rssArticle;
        if (article == null) {
          // 数据库里查不到该文章（列表页展示的文章可能是网络解析后尚未入库的
          // 结果），此时原先直接 return，state 既不设 content 也不设 url，
          // 页面会永久停在「加载中」——表现为打开文章一片空白。
          // 改为直接用链接加载，与单 url 模式（下方 link == null 分支）行为一致。
          if (!ref.mounted) return;
          state = state.copyWith(url: link);
        } else if (article.description != null &&
            article.description!.isNotEmpty) {
          // 如果有描述，直接显示
          if (!ref.mounted) return;
          state = state.copyWith(content: article.description);
        } else {
          // 否则加载内容（对应原项目 ReadRssViewModel.initData Line 48-53）
          final source = rssSource;
          if (source != null) {
            final ruleContent = source.ruleContent;
            if (ruleContent != null && ruleContent.isNotEmpty) {
              // 超时兜底：正文解析要走网络请求并执行 JS 规则，可能长时间不返回。
              // 实测表现就是页面一直停在「加载中」转圈、state 始终没被设置。
              // 超时后退化为直接用链接打开，避免永久等待。
              await _loadContent(article, ruleContent).timeout(
                _contentLoadTimeout,
                onTimeout: () {
                  if (!ref.mounted) return;
                  state = state.copyWith(url: article.link);
                },
              );
            } else {
              if (!ref.mounted) return;
              state = state.copyWith(url: article.link);
            }
          } else {
            // rssSource 为 null 时，直接使用 WebView 加载链接
            // 对应原项目: rssSource?.let { ... } ?: loadUrl(rssArticle.link, rssArticle.origin)
            if (!ref.mounted) return;
            state = state.copyWith(url: article.link);
          }
        }
      } else {
        // 没有链接，显示源主页
        final ruleContent = rssSource?.ruleContent;
        if (ruleContent == null || ruleContent.isEmpty) {
          if (!ref.mounted) return;
          state = state.copyWith(url: origin);
        } else {
          final article = RssArticle(
            origin: origin,
            link: origin,
            title: rssSource!.sourceName,
          );
          await _loadContent(article, ruleContent).timeout(
            _contentLoadTimeout,
            onTimeout: () {
              if (!ref.mounted) return;
              state = state.copyWith(url: origin);
            },
          );
        }
      }

      // 更新收藏状态
      if (!ref.mounted) return;
      state = state.copyWith(isStarred: rssStar != null);
    } catch (e) {
      Debug.log(msg: 'RSS阅读初始化失败: $e', print: false);
      // 出错时同样不能让页面停在「加载中」一片空白：至少按链接打开。
      if (!ref.mounted) return;
      state = state.copyWith(url: link ?? origin);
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
        await _appDb.rssArticleDao.insertRssArticle(article: article);

        // 如果已收藏，同步更新收藏的描述
        if (rssStar != null) {
          rssStar!.description = result;
          await _appDb.rssStarDao.updateRssStar(star: rssStar);
        }

        if (!ref.mounted) return;
        state = state.copyWith(content: result);
      } else {
        // 解析结果为空时回退到直接用 WebView 加载链接。
        //
        // 原先此处什么都不做，state 既不设 content 也不设 url，页面会一直
        // 停在「加载中」转圈——这正是多数订阅源打不开的直接原因。
        // 至少让用户能看到原文页。
        if (!ref.mounted) return;
        state = state.copyWith(url: article.link);
      }
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(content: I18nFmt.loadContentFailedArg(e));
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
        await _appDb.rssStarDao.deleteRssStar(
          origin: rssStar!.origin,
          link: rssStar!.link,
        );
        rssStar = null;
      } else if (rssArticle != null) {
        // 添加收藏
        final star = rssArticle!.toStar();
        await _appDb.rssStarDao.insertRssStar(star: star);
        rssStar = star;
      }
      if (!ref.mounted) return;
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
        await _appDb.rssStarDao.insertRssStar(star: star);
        rssStar = star;
        if (!ref.mounted) return;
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
        await _appDb.rssStarDao.updateRssStar(star: star);
        rssStar = star;
        if (!ref.mounted) return;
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
        await _appDb.rssStarDao.deleteRssStar(
          origin: rssStar!.origin,
          link: rssStar!.link,
        );
        rssStar = null;
        if (!ref.mounted) return;
        state = state.copyWith(isStarred: false);
      }
    } catch (e) {
      Debug.log(msg: '删除收藏失败: $e', print: false);
    }
  }

  /// 保存图片（对应原项目 saveImage Line 176-188）
  ///
  /// 将文章中的图片保存到本地。
  /// [webPic] 图片数据（URL 或 Base64 data URI）
  /// [savePath] 保存目录路径
  Future<void> saveImage(
    String? webPic,
    String savePath, {
    required void Function(String message) onSuccess,
    required void Function(String message) onError,
  }) async {
    // 对应原项目: webPic ?: return
    if (webPic == null || webPic.isEmpty) return;

    try {
      // 1. 生成文件名（对应原项目 Line 179: AppConst.fileNameFormat.format(...)）
      final fileName =
          '${DateFormat(AppConst.fileNameFormat).format(DateTime.now())}.jpg';

      // 2. 将 webData 转换为 bitmap（对应原项目 Line 180）
      final byteArray = await _webData2Bitmap(webPic);
      if (byteArray == null) {
        // 对应原项目: throw NoStackTraceException("NULL")
        throw Exception('NULL');
      }

      // 3. 写入文件（对应原项目 Line 181: uri.writeBytes(context, fileName, byteArray)）
      final file = File('$savePath${Platform.pathSeparator}$fileName');
      await file.writeAsBytes(byteArray);

      // 对应原项目 Line 186: context.toastOnUi("保存成功")
      onSuccess(AppI18n.t('save_success'));
    } catch (e) {
      // 4. 清除缓存（对应原项目 Line 183: ACache.get().remove(imagePathKey)）
      try {
        final cache = await ACache.get();
        await cache.remove(AppConst.imagePathKey);
      } catch (_) {
        // 原项目无 AppLog 调用
      }
      // 对应原项目 Line 184: context.toastOnUi("保存图片失败:...")
      onError(I18nFmt.saveImageFailedWithArg(e.toString()));
    }
  }

  /// 将 Web 数据转换为字节数组（对应原项目 webData2bitmap Line 190-198）
  ///
  /// 如果是有效 URL 则下载图片，否则按 Base64 解码。
  Future<Uint8List?> _webData2Bitmap(String data) async {
    try {
      if (_isValidUrl(data)) {
        // 从 URL 下载图片（对应原项目 Line 191-194: okHttpClient.newCallResponseBody）
        final response = await http.get(Uri.parse(data));
        if (response.statusCode == 200) {
          return Uint8List.fromList(response.bodyBytes);
        }
        return null;
      } else {
        // Base64 解码（对应原项目 Line 196: Base64.decode(data.split(",")[1])）
        final parts = data.split(',');
        if (parts.length > 1) {
          return base64.decode(parts[1]);
        }
        return base64.decode(data);
      }
    } catch (e) {
      return null;
    }
  }

  /// 判断是否是有效 URL（对应原项目 URLUtil.isValidUrl）
  bool _isValidUrl(String url) {
    return url.startsWith('http://') || url.startsWith('https://');
  }

  /// 默认样式（对应上游 clHtml 里的兜底 CSS）
  static const String _defaultRssStyle =
      'img{max-width:100% !important; width:auto; height:auto;}'
      'video{object-fit:fill; max-width:100% !important; width:auto; height:auto;}'
      'body{word-wrap:break-word; height:auto;max-width: 100%; width:auto;}';

  /// 清理 HTML（添加样式）——对齐上游 ReadRssViewModel.clHtml
  ///
  /// 关键差异：**源样式要插在正文自带 `</style>` 之后**。
  /// CSS 后者覆盖前者，插在最前面会被正文样式覆盖，订阅源自定义排版失效。
  /// 没有 `</style>` 时才插到 `</head>` 前（都没有则置于开头）。
  String clHtml(String content) {
    // 启动页优先用 startStyle（对应上游 clHtml(html, startStyle ?: style)）
    final style = isStartHtml
        ? (rssSource?.startStyle ?? rssSource?.style)
        : rssSource?.style;
    return buildContentHtml(content, style);
  }

  /// [clHtml] 的纯函数实现（便于单测，不依赖 Riverpod）
  ///
  /// [sourceStyle] 订阅源自定义样式；为空时用默认样式。
  /// 视频点击脚本：给正文里每个 <video> 加透明覆盖链接，
  /// 点击走 legadovideo:// scheme，由阅读页导航拦截打开播放器。
  /// 对应上游通过 JS 调用 java.openVideoPlayer 的直链播放支线。
  static const String _videoClickScript = '''
<script type="text/javascript">
(function(){
  try {
    var videos = document.querySelectorAll('video');
    for (var i = 0; i < videos.length; i++) {
      var v = videos[i];
      var src = v.getAttribute('src') || v.currentSrc || '';
      if (!src) {
        var s = v.querySelector('source');
        if (s) src = s.getAttribute('src') || '';
      }
      if (!src) continue;
      var wrap = v.parentNode;
      if (!wrap) continue;
      if (getComputedStyle(wrap).position === 'static') wrap.style.position = 'relative';
      var a = document.createElement('a');
      a.href = 'legadovideo://' + encodeURIComponent(src);
      a.style.cssText = 'position:absolute;left:0;top:0;width:100%;height:100%;z-index:5;';
      wrap.appendChild(a);
    }
  } catch (e) {}
})();
</script>
''';

  static String buildContentHtml(String content, String? sourceStyle) {
    final hasStyle = sourceStyle != null && sourceStyle.trim().isNotEmpty;
    final style = hasStyle ? sourceStyle : _defaultRssStyle;

    // 视频点击脚本必须最后注入，确保 video 元素已解析；
    // 放在 </body> 前，没有则追加到末尾。
    final bodyEnd = content.toLowerCase().lastIndexOf('</body>');
    final withVideoClick = bodyEnd >= 0
        ? '${content.substring(0, bodyEnd)}$_videoClickScript'
              '${content.substring(bodyEnd)}'
        : '$content$_videoClickScript';

    final styleEndIndex = withVideoClick.indexOf('</style>');
    if (styleEndIndex >= 0) {
      // 正文自带样式：源样式必须插在它之后才有更高优先级。
      // 没有源样式时保持正文原样（上游同样只在 style 非空时插入）。
      if (!hasStyle) return withVideoClick;
      final insertAt = styleEndIndex + '</style>'.length;
      return '${withVideoClick.substring(0, insertAt)}'
          '<style>$style</style>'
          '${withVideoClick.substring(insertAt)}';
    }

    final headEndIndex = withVideoClick.indexOf('</head>');
    if (headEndIndex >= 0) {
      return '${withVideoClick.substring(0, headEndIndex)}'
          '<style>$style</style>'
          '${withVideoClick.substring(headEndIndex)}';
    }
    return '<style>$style</style>$withVideoClick';
  }

  /// 朗读（对应原项目 Line 345-361）
  Future<void> readAloud(String text) async {
    try {
      // 初始化 TTS（如果尚未初始化）
      await _ttsService.initTts();

      // 如果正在朗读，则停止
      if (_ttsService.isSpeaking) {
        await _ttsService.stopTts();
        if (!ref.mounted) return;
        state = state.copyWith(isTtsPlaying: false);
        return;
      }

      // 将文本分割成段落（对应原项目 Jsoup.parse(html).textArray()）
      final paragraphs = _splitIntoParagraphs(text);

      // 开始朗读
      await _ttsService.playWithContent(contentList: paragraphs);
      if (!ref.mounted) return;
      state = state.copyWith(isTtsPlaying: true);
    } catch (e) {
      Debug.log(msg: 'TTS 朗读失败: $e', print: false);
      if (!ref.mounted) return;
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
