/// 底栏图集管理页（对应上游 BottomBarSkinActivity / 分配图集对话框）
///
/// 上游流程：选 zip → 校验解压 → 每个槽位分别指定「选中图 / 未选图」
/// → 落盘 → 设为启用。本端保留同样的语义，但把两套下拉合成一页，
/// 并用文件名 `bookshelf_selected.png` 之类做智能预填。
library;

import 'package:legava/ui/widget/safe_fab_location.dart';
import 'package:legava/generated/i18n_keys.dart';

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_drop/file_selector.dart' hide XFile;
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../helpers/bottom_bar_skin_format.dart';
import '../../helpers/storage/export_file.dart';
import '../../helpers/bottom_bar_skin_manager.dart';
import '../../utils/app_i18n.dart';

import 'package:path/path.dart' as p;
import 'package:legava/utils/app_toast.dart';

class BottomBarSkinActivity extends StatefulWidget {
  const BottomBarSkinActivity({super.key});

  @override
  State<BottomBarSkinActivity> createState() => _BottomBarSkinActivityState();
}

class _BottomBarSkinActivityState extends State<BottomBarSkinActivity> {
  final BottomBarSkinManager _manager = BottomBarSkinManager.instance;

  @override
  void initState() {
    super.initState();
    unawaited(
      _manager.init().then((_) {
        if (mounted) setState(() {});
      }),
    );
  }

  void _snack(String text) {
    if (!mounted) return;
    AppToast.showMessage(text);
  }

  Future<void> _import() async {
    try {
      const group = XTypeGroup(label: 'ZIP', extensions: <String>['zip']);
      final file = await openFile(acceptedTypeGroups: const [group]);
      if (file == null) return;
      final images = await BottomBarSkinManager.readZipImages(file.path);
      if (images.isEmpty) {
        _snack(AppI18n.t('bottom_bar_skin_no_images'));
        return;
      }
      if (!mounted) return;
      final result = await showDialog<_AssignResult>(
        context: context,
        builder: (_) => _AssignDialog(
          images: images,
          defaultName: p.basenameWithoutExtension(file.name),
        ),
      );
      if (result == null) return;
      final name = await _manager.importSkin(
        desiredName: result.name,
        selected: result.selected,
        normal: result.normal,
      );
      _manager.active = name;
      if (mounted) setState(() {});
    } catch (e) {
      _snack('${AppI18n.t('bottom_bar_skin_import_failed')}: $e');
    }
  }

  /// 编辑既有图集：把落盘的标准文件名读回来，复用分配对话框，保存时
  /// 通过 editName 原地覆盖（改名则写新目录、成功后删旧目录）。
  Future<void> _edit(String name) async {
    try {
      final images = <String, Uint8List>{};
      for (final file in _manager.canonicalSkinFiles(name)) {
        images[file.path.split(Platform.pathSeparator).last] = await file
            .readAsBytes();
      }
      if (images.isEmpty) {
        _snack(AppI18n.t('bottom_bar_skin_no_images'));
        return;
      }
      if (!mounted) return;
      final result = await showDialog<_AssignResult>(
        context: context,
        builder: (_) => _AssignDialog(images: images, defaultName: name),
      );
      if (result == null) return;
      await _manager.importSkin(
        desiredName: result.name,
        selected: result.selected,
        normal: result.normal,
        editName: name,
      );
      if (mounted) setState(() {});
    } catch (e) {
      _snack('${AppI18n.t('bottom_bar_skin_import_failed')}: $e');
    }
  }

  /// 导出图集 zip 到用户选定位置（对应上游 exportSkin）。
  Future<void> _export(String name) async {
    try {
      final bytes = await _manager.buildZipBytes(name);
      final savedPath = await saveExportBytes(
        bytes: bytes,
        suggestedName: '$name.zip',
        acceptedTypeGroups: const <XTypeGroup>[
          XTypeGroup(label: 'ZIP', extensions: <String>['zip']),
        ],
      );
      if (savedPath == null) return;
      _snack(AppI18n.t('export_success'));
    } catch (e) {
      _snack(I18nFmt.exportFailedArg(e));
    }
  }

  /// 分享图集 zip 给其它应用（对应上游 shareSkin）。
  Future<void> _share(String name) async {
    try {
      final file = await _manager.cacheShareZip(name);
      await SharePlus.instance.share(
        ShareParams(files: <XFile>[XFile(file.path)], subject: name),
      );
    } catch (e) {
      _snack(I18nFmt.exportFailedArg(e));
    }
  }

  Future<void> _confirmDelete(String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppI18n.t('bottom_bar_skin_delete')),
        content: Text(name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(AppI18n.t('cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(AppI18n.t('confirm')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _manager.delete(name);
    if (mounted) setState(() {});
  }

  Widget _preview(String skin) {
    // 直接按目录找第一张选中图，不切换 active、不动 root
    final file = File(
      '${_manager.skinDir(skin).path}${Platform.pathSeparator}'
      '${bottomBarSkinIconFileName('bookshelf', selected: true)}',
    );
    if (!file.existsSync()) {
      return const Icon(Icons.image_not_supported_outlined);
    }
    return Image.file(file, width: 28, height: 28, fit: BoxFit.contain);
  }

  @override
  Widget build(BuildContext context) {
    final skins = _manager.listSync();
    final active = _manager.active;
    return Scaffold(
      appBar: AppBar(
        title: Text(AppI18n.t('bottom_bar_skin')),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: AppI18n.t('bottom_bar_skin_import'),
            onPressed: _import,
          ),
        ],
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.apps),
            title: Text(AppI18n.t('bottom_bar_skin_default')),
            trailing: active.isEmpty ? const Icon(Icons.check) : null,
            onTap: () => setState(() => _manager.active = ''),
          ),
          const Divider(),
          for (final name in skins)
            ListTile(
              leading: _preview(name),
              title: Text(name),
              subtitle: active == name
                  ? Text(AppI18n.t('bottom_bar_skin_active'))
                  : null,
              // 对应上游长按菜单：编辑 / 导出 / 分享 / 删除。
              trailing: PopupMenuButton<int>(
                tooltip: AppI18n.t('edit'),
                onSelected: (value) {
                  if (value == 0) unawaited(_edit(name));
                  if (value == 1) unawaited(_export(name));
                  if (value == 2) unawaited(_share(name));
                  if (value == 3) unawaited(_confirmDelete(name));
                },
                itemBuilder: (context) => <PopupMenuEntry<int>>[
                  PopupMenuItem<int>(value: 0, child: Text(AppI18n.t('edit'))),
                  PopupMenuItem<int>(
                    value: 1,
                    child: Text(AppI18n.t('export')),
                  ),
                  PopupMenuItem<int>(value: 2, child: Text(AppI18n.t('share'))),
                  PopupMenuItem<int>(
                    value: 3,
                    child: Text(AppI18n.t('delete')),
                  ),
                ],
              ),
              onTap: () => setState(() => _manager.active = name),
            ),
          if (skins.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                AppI18n.t('bottom_bar_skin_summary'),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
      floatingActionButtonLocation: const SafeFabLocation(),
      floatingActionButton: FloatingActionButton(
        onPressed: _import,
        tooltip: AppI18n.t('bottom_bar_skin_import'),
        child: const Icon(Icons.file_open_outlined),
      ),
    );
  }
}

class _AssignResult {
  const _AssignResult(this.name, this.selected, this.normal);

  final String name;
  final Map<String, Uint8List> selected;
  final Map<String, Uint8List> normal;
}

class _AssignDialog extends StatefulWidget {
  const _AssignDialog({required this.images, required this.defaultName});

  final Map<String, Uint8List> images;
  final String defaultName;

  @override
  State<_AssignDialog> createState() => _AssignDialogState();
}

class _AssignDialogState extends State<_AssignDialog> {
  late final TextEditingController _nameController;
  late final Map<String, String> _selected;
  late final Map<String, String> _normal;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.defaultName);
    _selected = {for (final slot in bottomBarSkinSlots) slot: ''};
    _normal = {for (final slot in bottomBarSkinSlots) slot: ''};
    // 智能预填：bookshelf_selected.png / home_normal.jpg …
    for (final name in widget.images.keys) {
      final parsed = parseBottomBarSkinEntry(name);
      if (parsed == null) continue;
      if (parsed.selected) {
        if (_selected[parsed.slot]!.isEmpty) _selected[parsed.slot] = name;
      } else if (_normal[parsed.slot]!.isEmpty) {
        _normal[parsed.slot] = name;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Widget _dropdown({required String slot, required bool selected}) {
    final names = widget.images.keys.toList();
    final value = (selected ? _selected : _normal)[slot]!;
    final noneLabel = selected
        ? '—'
        : AppI18n.t('bottom_bar_skin_same_as_selected');
    return Expanded(
      child: DropdownButton<String>(
        isExpanded: true,
        value: value,
        hint: Text(
          selected
              ? AppI18n.t('bottom_bar_skin_selected')
              : AppI18n.t('bottom_bar_skin_normal'),
        ),
        items: [
          DropdownMenuItem<String>(value: '', child: Text(noneLabel)),
          ...names.map(
            (name) => DropdownMenuItem<String>(
              value: name,
              child: Text(name, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
        onChanged: (v) => setState(() {
          (selected ? _selected : _normal)[slot] = v ?? '';
        }),
      ),
    );
  }

  void _confirm() {
    final selected = <String, Uint8List>{};
    final normal = <String, Uint8List>{};
    for (final slot in bottomBarSkinSlots) {
      final s = _selected[slot]!;
      if (s.isNotEmpty) selected[slot] = widget.images[s]!;
      final n = _normal[slot]!;
      if (n.isNotEmpty) normal[slot] = widget.images[n]!;
    }
    if (selected.isEmpty) {
      setState(() => _error = AppI18n.t('bottom_bar_skin_need_selected'));
      return;
    }
    Navigator.pop(
      context,
      _AssignResult(
        sanitizeBottomBarSkinName(_nameController.text),
        selected,
        normal,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(AppI18n.t('bottom_bar_skin_assign')),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _nameController,
                decoration: InputDecoration(
                  labelText: AppI18n.t('bottom_bar_skin_name'),
                ),
              ),
              const SizedBox(height: 8),
              for (final slot in bottomBarSkinSlots) ...[
                const SizedBox(height: 8),
                Text(
                  AppI18n.t('bottom_bar_skin_slot_$slot'),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Row(
                  children: [
                    _dropdown(slot: slot, selected: true),
                    const SizedBox(width: 8),
                    _dropdown(slot: slot, selected: false),
                  ],
                ),
              ],
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(AppI18n.t('cancel')),
        ),
        TextButton(onPressed: _confirm, child: Text(AppI18n.t('confirm'))),
      ],
    );
  }
}
