/// RSS 收藏列表页面 - 对应原项目的 RssFavoritesFragment.kt
library;

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legado_flutter/data/app_database.dart';
import 'package:legado_flutter/data/entities/rss_star.dart';
import 'package:legado_flutter/ui/rss/favorites/rss_favorites_adapter.dart';
import 'package:legado_flutter/ui/rss/read/read_rss_activity.dart';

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
    _favoritesSubscription?.cancel();
    super.dispose();
  }

  /// 监听数据库变化，使用 Stream 替代 .first
  void _listenFavoritesStream() {
    _favoritesSubscription?.cancel();
    _favoritesSubscription = appDb.rssStarDao
        .flowByGroup(widget.group)
        .listen((favorites) {
      if (mounted) {
        setState(() {
          _favorites = favorites;
        });
      }
    });
  }

  @override
  void readRss(RssStar rssStar) {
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

  @override
  void delStar(RssStar rssStar) {
    showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认'),
        content: Text('确定要删除\n<${rssStar.title}>'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确定'),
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
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async {
          // 重新订阅 Stream 以刷新数据
          _listenFavoritesStream();
        },
        child: RssFavoritesAdapter(favorites: _favorites, callback: this),
      ),
    );
  }
}
