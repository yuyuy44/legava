/// 书源相似度过滤对话框（对应上游 SourceSimilarityFilterActivity）
///
/// 输入已知正版章节的书名/作者/章节名/基准正文，批量校验文本书源，
/// 展示通过 / 正文不符 / 需复核分类，支持仅禁用不符项。
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../data/app_database.dart';
import '../../../../data/entities/book_source.dart';
import '../../../../services/similarity/source_similarity_filter_service.dart';
import '../../../../services/similarity/text_similarity.dart';
import '../../../../utils/app_i18n.dart';
import '../../../../utils/app_toast.dart';

class SimilarityFilterDialog extends ConsumerStatefulWidget {
  final List<BookSource> initialSources;

  const SimilarityFilterDialog({super.key, required this.initialSources});

  @override
  ConsumerState<SimilarityFilterDialog> createState() =>
      _SimilarityFilterDialogState();
}

class _SimilarityFilterDialogState
    extends ConsumerState<SimilarityFilterDialog> {
  final _bookName = TextEditingController();
  final _author = TextEditingController();
  final _chapterTitle = TextEditingController();
  final _benchmark = TextEditingController();
  bool _running = false;
  List<SourceSimilarityResult>? _results;

  @override
  void dispose() {
    _bookName.dispose();
    _author.dispose();
    _chapterTitle.dispose();
    _benchmark.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_benchmark.text.trim().isEmpty || _chapterTitle.text.trim().isEmpty) {
      return;
    }
    setState(() {
      _running = true;
      _results = null;
    });
    try {
      final sources = widget.initialSources;
      final results = await SourceSimilarityFilterService.filter(
        benchmarkText: _benchmark.text,
        sources: sources,
        bookName: _bookName.text.trim(),
        author: _author.text.trim(),
        chapterTitle: _chapterTitle.text.trim(),
      );
      if (mounted) setState(() => _results = results);
    } catch (e) {
      if (mounted) AppToast.showMessage(e.toString());
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  Future<void> _disableMismatch() async {
    final results = _results;
    if (results == null) return;
    final all = await appDb.bookSourceDao.all;
    final count = await SourceSimilarityFilterService.disableLowSimilarity(
      results,
      currentSources: all,
    );
    if (!mounted) return;
    AppToast.showMessage('$count');
    Navigator.of(context).pop();
  }

  String _statusLabel(SimilarityFilterStatus status, BuildContext context) =>
      switch (status) {
        SimilarityFilterStatus.passed => 'similarity_passed'.getString(context),
        SimilarityFilterStatus.lowSimilarity ||
        SimilarityFilterStatus.lengthMismatch =>
          'similarity_mismatch'.getString(context),
        _ => 'similarity_review'.getString(context),
      };

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final passed =
        results
            ?.where((r) => r.status == SimilarityFilterStatus.passed)
            .length ??
        0;
    final mismatch = results?.where((r) => r.canDisable).length ?? 0;
    final review = results != null ? results.length - passed - mismatch : 0;

    return AlertDialog(
      title: Text('source_similarity_filter'.getString(context)),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _bookName,
                decoration: InputDecoration(
                  labelText: 'similarity_filter_book_name'.getString(context),
                ),
              ),
              TextField(
                controller: _author,
                decoration: InputDecoration(
                  labelText: 'similarity_filter_author'.getString(context),
                ),
              ),
              TextField(
                controller: _chapterTitle,
                decoration: InputDecoration(
                  labelText: 'similarity_filter_chapter_title'.getString(
                    context,
                  ),
                ),
              ),
              TextField(
                controller: _benchmark,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'similarity_filter_content'.getString(context),
                ),
              ),
              const SizedBox(height: 12),
              if (_running) const Center(child: CircularProgressIndicator()),
              if (results != null) ...[
                Text(
                  AppI18n.tFormat('similarity_filter_summary', [
                    passed,
                    mismatch,
                    review,
                  ]),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 260,
                  child: ListView.builder(
                    itemCount: results.length,
                    itemBuilder: (context, i) {
                      final r = results[i];
                      return ListTile(
                        title: Text(r.sourceName),
                        subtitle: Text(
                          r.evaluation != null
                              ? '${(r.evaluation!.similarity * 100).toStringAsFixed(1)}% · ${r.sourceUrl}'
                              : '${r.reason ?? ''} · ${r.sourceUrl}',
                        ),
                        trailing: Text(_statusLabel(r.status, context)),
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('cancel'.getString(context)),
        ),
        if (mismatch > 0)
          TextButton(
            onPressed: _disableMismatch,
            child: Text('similarity_filter_disable_only'.getString(context)),
          ),
        FilledButton(
          onPressed: _running ? null : _start,
          child: Text('similarity_filter_start'.getString(context)),
        ),
      ],
    );
  }
}
