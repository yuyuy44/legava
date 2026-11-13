/// 下载管理页面 - 对应原 Android 项目的下载管理功能
///
/// 显示下载列表和进度，支持取消下载、打开文件等操作
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:legava/utils/app_i18n.dart';
import 'package:legava/view_models/download_view_model.dart';
import 'package:legava/services/download_service.dart';

/// 下载管理页面
class DownloadActivity extends ConsumerStatefulWidget {
  const DownloadActivity({super.key});

  @override
  ConsumerState<DownloadActivity> createState() => _DownloadActivityState();
}

class _DownloadActivityState extends ConsumerState<DownloadActivity> {
  @override
  Widget build(BuildContext context) {
    final downloadState = ref.watch(downloadViewModelProvider);
    final tasks = downloadState.tasks.values.toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('download_manage'.getString(context)),
        actions: [
          // 清除已完成任务
          if (downloadState.completedIds.isNotEmpty ||
              downloadState.failedIds.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.cleaning_services),
              tooltip: 'clear_finished'.getString(context),
              onPressed: () {
                ref.read(downloadViewModelProvider.notifier).clearCompleted();
              },
            ),
        ],
      ),
      body: tasks.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.download_outlined,
                    size: 64,
                    color: Theme.of(context).disabledColor,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'no_download_task'.getString(context),
                    style: Theme.of(context).textTheme.bodyLarge
                        ?.copyWith(color: Theme.of(context).disabledColor),
                  ),
                ],
              ),
            )
          : ListView.builder(
              itemCount: tasks.length,
              itemBuilder: (context, index) {
                final task = tasks[index];
                return _DownloadTaskItem(
                  task: task,
                  onCancel: () {
                    ref
                        .read(downloadViewModelProvider.notifier)
                        .cancelDownload(task.id);
                  },
                  onRemove: () {
                    ref
                        .read(downloadViewModelProvider.notifier)
                        .removeTask(task.id);
                  },
                  onOpen: () {
                    ref
                        .read(downloadViewModelProvider.notifier)
                        .openDownload(task.id);
                  },
                );
              },
            ),
    );
  }
}

/// 单个下载任务项（对应原项目 item_download.xml）
class _DownloadTaskItem extends StatelessWidget {
  final DownloadTaskInfo task;
  final VoidCallback onCancel;
  final VoidCallback onRemove;
  final VoidCallback onOpen;

  const _DownloadTaskItem({
    required this.task,
    required this.onCancel,
    required this.onRemove,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final isDownloading = task.status == DownloadStatus.downloading;
    final isCompleted = task.status == DownloadStatus.completed;
    final isFailed = task.status == DownloadStatus.failed;
    final isWaiting = task.status == DownloadStatus.waiting;

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (_) => onRemove(),
      child: ListTile(
        title: Text(
          task.fileName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 进度信息行
            Text(
              _getStatusText(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isFailed
                    ? Colors.red
                    : Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
            // 进度条（下载中或等待中显示）
            if (isDownloading || isWaiting)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: LinearProgressIndicator(
                  value: isWaiting ? null : (task.progress / 100),
                  backgroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest,
                ),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 下载中：显示取消按钮
            if (isDownloading || isWaiting)
              IconButton(
                icon: const Icon(Icons.stop),
                tooltip: 'download_cancel'.getString(context),
                onPressed: onCancel,
              ),
            // 已完成：显示打开按钮
            if (isCompleted)
              IconButton(
                icon: const Icon(Icons.open_in_new),
                tooltip: 'open_file'.getString(context),
                onPressed: onOpen,
              ),
            // 失败：显示删除按钮
            if (isFailed)
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'remove'.getString(context),
                onPressed: onRemove,
              ),
          ],
        ),
      ),
    );
  }

  /// 获取状态文本
  String _getStatusText() {
    switch (task.status) {
      case DownloadStatus.waiting:
        return AppI18n.t('waiting_dots');
      case DownloadStatus.downloading:
        return '${task.progressText}  ${task.formattedDownloadedSize} / ${task.formattedTotalSize}';
      case DownloadStatus.completed:
        return AppI18n.tFormat('download_completed_format', [
          task.formattedTotalSize,
        ]);
      case DownloadStatus.failed:
        return '${AppI18n.t('download_failed')}${task.error != null ? ': ${task.error}' : ''}';
      case DownloadStatus.paused:
        return AppI18n.tFormat('download_paused_format', [task.progressText]);
      case DownloadStatus.cancelled:
        return AppI18n.t('cancelled');
    }
  }
}
