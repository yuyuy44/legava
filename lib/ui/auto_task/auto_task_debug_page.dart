import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_localization/flutter_localization.dart';
import 'package:legava/data/app_database.dart';
import 'package:legava/data/entities/auto_task_rule.dart';
import 'package:legava/services/auto_task_runner.dart';

/// 定时任务调试页 - 对应上游 `ui/autoTask/AutoTaskDebugActivity.kt`
///
/// 上游是「选任务 → 运行 → 实时输出」的独立页。本端调度器已有，
/// 这里复用 [AutoTaskRunner.runTask] 的 `onLog` 回调把动作日志实时刷新出来，
/// 且 `persist: false` 不污染任务的运行记录。
class AutoTaskDebugPage extends StatefulWidget {
  const AutoTaskDebugPage({super.key, this.initialTaskId});

  final String? initialTaskId;

  @override
  State<AutoTaskDebugPage> createState() => _AutoTaskDebugPageState();
}

class _AutoTaskDebugPageState extends State<AutoTaskDebugPage> {
  final ScrollController _scroll = ScrollController();
  final List<String> _logs = <String>[];

  List<AutoTaskRule> _tasks = const [];
  String? _taskId;
  bool _running = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final tasks = await appDb.autoTaskDao.all;
    if (!mounted) return;
    setState(() {
      _tasks = tasks;
      _taskId = widget.initialTaskId ?? (tasks.isEmpty ? null : tasks.first.id);
      _loaded = true;
    });
  }

  void _append(String line) {
    if (!mounted) return;
    setState(() => _logs.add(line));
    // 追加后滚到底，和上游实时日志一致
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _run() async {
    final id = _taskId;
    if (id == null || _running) return;
    final task = _tasks.firstWhere((item) => item.id == id);
    setState(() {
      _running = true;
      _logs
        ..clear()
        ..add('▶ ${task.name}');
    });
    try {
      final result = await AutoTaskRunner.runTask(
        task,
        persist: false,
        onLog: _append,
      );
      if (!mounted) return;
      _append(
        result.success ? '✔ ${result.result ?? ''}' : '✘ ${result.error}',
      );
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('auto_task_debug'.getString(context)),
        actions: [
          IconButton(
            onPressed: _running ? null : () => unawaited(_run()),
            icon: const Icon(Icons.play_arrow),
            tooltip: 'run'.getString(context),
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: DropdownButtonFormField<String>(
                    initialValue: _taskId,
                    decoration: InputDecoration(
                      labelText: 'auto_task_manage'.getString(context),
                      border: const OutlineInputBorder(),
                    ),
                    items: [
                      for (final task in _tasks)
                        DropdownMenuItem<String>(
                          value: task.id,
                          child: Text(
                            task.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _running
                        ? null
                        : (value) => setState(() => _taskId = value),
                  ),
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _logs.isEmpty
                        ? Center(
                            child: Text(
                              'auto_task_empty'.getString(context),
                              style: theme.textTheme.bodySmall,
                            ),
                          )
                        : ListView.builder(
                            controller: _scroll,
                            itemCount: _logs.length,
                            itemBuilder: (context, index) => Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                _logs[index],
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                  ),
                ),
              ],
            ),
    );
  }
}
