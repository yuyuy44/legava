/// RSS 收藏列表页面 - 对应原项目的 RssFavoritesFragment.kt
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/i18n_format_extension.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/rss_star.dart';
import 'package:legava/ui/rss/favorites/rss_favorites_adapter.dart';
import 'package:legava/ui/rss/read/read_rss_activity.dart';
import 'package:legava/data/entities/rss_article.dart';
import 'package:legava/helpers/rss/rss_video_url_resolver.dart';
import 'package:legava/ui/video/video_player_activity.dart';

/// RSS 收藏列表页面
class RssFavoritesScreen extends ConsumerStatefulWidget {
  final String group;

  const RssFavoritesScreen({super.key, required this.group});

  @override
  ConsumerState<RssFavoritesScreen> createState() => _RssFavoritesScreenState();
}

class _RssFavoritesScreenState extends ConsumerState<RssFavoritesScreen>
    implements RssFavoritesCallback {
  List<RssStar> _favorites = [];
  StreamSubscription<List<RssStar>>? _favoritesSubscription;

  @override
  void initState() {
    super.initState();
    _listenFavoritesStream();
  }

  @override
  void dispose() {
    unawaited(_favoritesSubscription?.cancel());
    super.dispose();
  }

  /// 监听数据库变化，使用 Stream 替代 .first
  void _listenFavoritesStream() {
    unawaited(_favoritesSubscription?.cancel());
    _favoritesSubscription = appDb.rssStarDao.flowByGroup(widget.group).listen((
      favorites,
    ) {
      if (mounted) {
        setState(() {
          _favorites = favorites;
        });
      }
    });
  }

  @override
  void readRss(RssStar rssStar) {
    // 上游 ReadRss.kt：收藏的视频文章（type==2）直接跳播放器
    final article = rssStar.toRssArticle();
    if (article.type == 2) {
      unawaited(_openVideoArticle(article));
      return;
    }
    // 跳转到阅读页面（对应原项目 Line 71-75）
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ReadRssActivity(
          origin: rssStar.origin,
          link: rssStar.link,
          title: rssStar.title,
        ),
      ),
    );
  }

  Future<void> _openVideoArticle(RssArticle article) async {
    final directUrl = RssVideoUrlResolver.fromArticle(article);
    if (!mounted) return;
    if (directUrl == null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReadRssActivity(
            origin: article.origin,
            link: article.link,
            title: article.title,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VideoPlayerActivity(
          bookUrl: article.link,
          origin: article.origin,
          record: article.link,
          directUrl: directUrl,
          videoTitle: article.title,
        ),
      ),
    );
  }

  @override
  void delStar(RssStar rssStar) {
    // 对应原项目 RssFavoritesFragment.kt:78-86:
    //   alert(R.string.draw) { setMessage(R.string.sure_del + "\n<" + title + ">")
    //     noButton(); yesButton() }
    // R.string.draw = "提醒", R.string.sure_del = "是否确认删除？"
    unawaited(
      showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('draw'.getString(context)),
          content: Text(
            'confirm_delete_with_name'.getStringFormat(context, ['<${rssStar.title}>']),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text('no'.getString(context)),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text('yes'.getString(context)),
            ),
          ],
        ),
      ).then((confirmed) async {
        if (confirmed == true && mounted) {
          await appDb.rssStarDao.deleteRssStar(
            origin: rssStar.origin,
            link: rssStar.link,
          );
          // Stream 监听会自动更新 UI，无需手动 _loadFavorites
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 对应原项目 refreshLayout.isEnabled = false，不使用下拉刷新
    return Scaffold(
      body: RssFavoritesAdapter(favorites: _favorites, callback: this),
    );
  }
}
