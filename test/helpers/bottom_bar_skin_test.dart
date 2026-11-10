import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive_io.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:legava/helpers/bottom_bar_skin_format.dart';
import 'package:legava/helpers/bottom_bar_skin_manager.dart';
import 'package:legava/ui/config/bottom_bar_skin_activity.dart';
import 'package:legava/helpers/config/app_config.dart';
import 'package:legava/utils/app_paths.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 底栏图集（bottomBarSkin）回归。
///
/// 上游 4 个槽位 bookshelf/home/notes/settings，本端 4 个 Tab
/// bookshelf/explore/rss/my 按身份映射；每个槽位两张图，未选图缺失时
/// 用选中图 + 40% 透明度。默认不启用 = 保持内置 Material 图标。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempRoot;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppConfig.instance.init();
    tempRoot = await Directory.systemTemp.createTemp('bottom_bar_skin_test_');
    AppPaths.setRootForTest(tempRoot.path);
    BottomBarSkinManager.instance.setRootForTest(
      '${tempRoot.path}${Platform.pathSeparator}bottomBarSkins',
    );
    await BottomBarSkinManager.instance.init();
  });

  tearDown(() {
    AppPaths.setRootForTest(null);
    AppConfig.instance.bottomBarSkin = '';
    if (tempRoot.existsSync()) tempRoot.deleteSync(recursive: true);
  });

  String read(String path) => File(path).readAsStringSync();
  final Uint8List pngBytes = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]);

  group('文件名纯函数', () {
    test('本端 Tab 按身份映射到上游槽位（不依赖下标）', () {
      expect(bottomBarSkinSlotForTab('bookshelf'), 'bookshelf');
      expect(bottomBarSkinSlotForTab('explore'), 'home');
      expect(bottomBarSkinSlotForTab('rss'), 'notes');
      expect(bottomBarSkinSlotForTab('my'), 'settings');
      expect(bottomBarSkinSlotForTab('unknown'), '');
    });

    test('接受位图与 svg，拒绝目录 / 无扩展名', () {
      expect(isBottomBarSkinImage('a/bookshelf_selected.PNG'), isTrue);
      expect(isBottomBarSkinImage('x.webp'), isTrue);
      expect(isBottomBarSkinImage('x.svg'), isTrue);
      expect(isBottomBarSkinImage('x.SVG'), isTrue);
      expect(isBottomBarSkinImage('folder/'), isFalse);
      expect(isBottomBarSkinImage('bookshelf'), isFalse);
    });

    test('解析 selected / normal 条目名', () {
      expect(
        parseBottomBarSkinEntry('zip/home_normal.jpg')?.slot,
        'home',
      );
      expect(
        parseBottomBarSkinEntry('zip/home_normal.jpg')?.selected,
        isFalse,
      );
      expect(
        parseBottomBarSkinEntry('bookshelf_selected.png')?.selected,
        isTrue,
      );
      expect(parseBottomBarSkinEntry('other_selected.png'), isNull);
      expect(parseBottomBarSkinEntry('bookshelf.png'), isNull);
    });

    test('图集名清洗与重名去重', () {
      expect(sanitizeBottomBarSkinName(' a/b:c '), 'a_b_c');
      expect(sanitizeBottomBarSkinName('  '), 'skin');
      expect(
        uniqueBottomBarSkinName('skin', ['skin', 'skin (2)']),
        'skin (3)',
      );
    });

    test('防 Zip Slip：只取 basename，拒绝 .. 与控制字符', () {
      expect(
        bottomBarSkinImageBaseName('../../evil.png'),
        'evil.png',
      );
      expect(bottomBarSkinImageBaseName('..'), isNull);
      expect(bottomBarSkinImageBaseName('dir\\a.jpg'), 'a.jpg');
      expect(bottomBarSkinImageBaseName('a\x00.png'), isNull);
    });

    test('落盘文件名固定，不采用 zip 条目路径', () {
      expect(
        bottomBarSkinIconFileName('notes', selected: false),
        'notes_normal.png',
      );
    });
  });

  group('管理器集成', () {
    test('默认不启用时 resolveIconSync 返回 null（外观不变）', () {
      expect(AppConfig.instance.bottomBarSkin, isEmpty);
      expect(
        BottomBarSkinManager.instance
            .resolveIconSync('bookshelf', true),
        isNull,
      );
    });

    test('导入后按槽位解析图标，未选图缺失时淡化回退', () async {
      final manager = BottomBarSkinManager.instance;
      final name = await manager.importSkin(
        desiredName: '我的图集',
        selected: {
          'bookshelf': pngBytes,
          'home': pngBytes,
        },
        normal: {'bookshelf': pngBytes},
      );
      expect(manager.listSync(), contains(name));
      expect(manager.hasSkin(name), isTrue);
      manager.active = name;
      expect(AppConfig.instance.bottomBarSkin, name);

      final selected = manager.resolveIconSync('bookshelf', true);
      expect(selected, isNotNull);
      expect(selected!.faded, isFalse);
      expect(selected.file.existsSync(), isTrue);

      final normal = manager.resolveIconSync('bookshelf', false);
      expect(normal, isNotNull);
      expect(normal!.faded, isFalse);

      // home 没给未选图 -> 用选中图 + faded
      final fallback = manager.resolveIconSync('home', false);
      expect(fallback, isNotNull);
      expect(fallback!.faded, isTrue);
      expect(
        fallback.file.path,
        manager.resolveIconSync('home', true)!.file.path,
      );

      // 没分配图片的槽位返回 null，回退内置图标
      expect(manager.resolveIconSync('notes', true), isNull);
    });

    test('至少一个槽位要有选中图', () async {
      expect(
        () => BottomBarSkinManager.instance.importSkin(
          desiredName: 'empty',
          selected: <String, Uint8List>{},
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('删除当前图集会回到默认图标', () async {
      final manager = BottomBarSkinManager.instance;
      final name = await manager.importSkin(
        desiredName: 'todelete',
        selected: {'bookshelf': pngBytes},
      );
      manager.active = name;
      await manager.delete(name);
      expect(manager.hasSkin(name), isFalse);
      expect(AppConfig.instance.bottomBarSkin, isEmpty);
    });

    test('同名导入自动追加序号，不覆盖已有图集', () async {
      final manager = BottomBarSkinManager.instance;
      final first = await manager.importSkin(
        desiredName: 'same',
        selected: {'bookshelf': pngBytes},
      );
      final second = await manager.importSkin(
        desiredName: 'same',
        selected: {'home': pngBytes},
      );
      expect(first, 'same');
      expect(second, 'same (2)');
      expect(manager.listSync().length, 2);
    });

    test('zip 内的位图可被读取并智能预填', () async {
      final archive = Archive()
        ..addFile(ArchiveFile('bookshelf_selected.png', 7, pngBytes))
        ..addFile(ArchiveFile('home_normal.png', 7, pngBytes))
        ..addFile(ArchiveFile('readme.txt', 4, [1, 2, 3, 4]));
      final zip = File(
        '${tempRoot.path}${Platform.pathSeparator}skin.zip',
      )..writeAsBytesSync(ZipEncoder().encode(archive));
      final images = await BottomBarSkinManager.readZipImages(zip.path);
      expect(images.keys, containsAll(<String>[
        'bookshelf_selected.png',
        'home_normal.png',
      ]));
      expect(images.containsKey('readme.txt'), isFalse);
      final assigned = BottomBarSkinManager.autoAssign(images);
      expect(assigned.selected.keys, contains('bookshelf'));
      expect(assigned.normal.keys, contains('home'));
    });

    test('zip 内的 SVG 渲染成 PNG 并以标准名进入预填', () async {
      const svg = '<svg xmlns="http://www.w3.org/2000/svg" width="8" '
          'height="8" viewBox="0 0 8 8">'
          '<rect width="8" height="8" fill="#ff0000"/></svg>';
      final svgBytes = Uint8List.fromList(utf8.encode(svg));
      final archive = Archive()
        ..addFile(ArchiveFile(
          'bookshelf_selected.svg',
          svgBytes.length,
          svgBytes,
        ));
      final zip = File(
        '${tempRoot.path}${Platform.pathSeparator}svg-skin.zip',
      )..writeAsBytesSync(ZipEncoder().encode(archive));
      final images = await BottomBarSkinManager.readZipImages(zip.path);
      expect(images.keys, contains('bookshelf_selected.png'));
      final png = images['bookshelf_selected.png']!;
      // PNG magic：确认落盘的不是原始 SVG 文本
      expect(png.sublist(0, 8), <int>[137, 80, 78, 71, 13, 10, 26, 10]);
      final assigned = BottomBarSkinManager.autoAssign(images);
      expect(assigned.selected.keys, contains('bookshelf'));
    });

    test('位图统一等比缩放到 512px 并编码 PNG（对齐上游 writePng）', () async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(
        const ui.Rect.fromLTWH(0, 0, 600, 300),
        ui.Paint()..color = const ui.Color(0xffff0000),
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(600, 300);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      final big =
          data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      picture.dispose();
      image.dispose();

      final normalized = await BottomBarSkinManager.normalizeIconBytes(big);
      expect(normalized.sublist(0, 8), <int>[137, 80, 78, 71, 13, 10, 26, 10]);
      // PNG IHDR: 宽高各 4 字节，big-endian
      final header = ByteData.sublistView(normalized);
      expect(header.getUint32(16), 512);
      expect(header.getUint32(20), 256);

      // 落盘时也必须走规范化，而不是原样保存超大图
      final manager = BottomBarSkinManager.instance;
      final name = await manager.importSkin(
        desiredName: '规范化',
        selected: {'bookshelf': big},
      );
      final stored = File(
        '${manager.skinDir(name).path}${Platform.pathSeparator}'
        'bookshelf_selected.png',
      ).readAsBytesSync();
      expect(ByteData.sublistView(stored).getUint32(16), 512);
    });

    test('无法解码的字节原样保留，不阻断导入', () async {
      final fallback =
          await BottomBarSkinManager.normalizeIconBytes(pngBytes);
      expect(fallback, same(pngBytes));
    });

    test('导出 zip 内含标准文件名且可解压，分享缓存可写', () async {
      final manager = BottomBarSkinManager.instance;
      final name = await manager.importSkin(
        desiredName: '导出用',
        selected: {'bookshelf': pngBytes},
      );
      final bytes = await manager.buildZipBytes(name);
      final archive = ZipDecoder().decodeBytes(bytes);
      expect(
        archive.files.map((f) => f.name),
        contains('bookshelf_selected.png'),
      );
      final shared = await manager.cacheShareZip(name);
      expect(shared.existsSync(), isTrue);
      expect(shared.path, contains('bottom-bar-skin.zip'));
    });

    test('空图集导出抛 FormatException（对齐上游 empty skin）', () {
      expect(
        () => BottomBarSkinManager.instance.buildZipBytes('不存在的图集'),
        throwsFormatException,
      );
    });

    test('编辑图集：同名原地覆盖，改名后删除旧目录并更新 active', () async {
      final manager = BottomBarSkinManager.instance;
      final name = await manager.importSkin(
        desiredName: '可编辑',
        selected: {'bookshelf': pngBytes},
        normal: {'bookshelf': pngBytes},
      );
      manager.active = name;

      final same = await manager.importSkin(
        desiredName: name,
        selected: {'bookshelf': pngBytes},
        editName: name,
      );
      expect(same, name, reason: '同名编辑不应追加 (2)');
      expect(
        File(
          '${manager.skinDir(name).path}${Platform.pathSeparator}'
          'bookshelf_normal.png',
        ).existsSync(),
        isFalse,
        reason: '编辑时移除的 normal 图不应残留',
      );

      final renamed = await manager.importSkin(
        desiredName: '新名字',
        selected: {'bookshelf': pngBytes},
        editName: name,
      );
      expect(renamed, '新名字');
      expect(manager.hasSkin(name), isFalse);
      expect(manager.active, '新名字');
    });
  });

  group('链路护栏', () {
    test('管理页提供编辑 / 导出 / 分享 / 删除四项菜单', () {
      final page = read('lib/ui/config/bottom_bar_skin_activity.dart');
      for (final key in ['edit', 'export', 'share', 'delete']) {
        expect(page.contains("AppI18n.t('$key')"), isTrue,
            reason: '菜单项应复用上游同名通用文案 $key');
      }
      expect(page.contains('buildZipBytes('), isTrue);
      expect(page.contains('cacheShareZip('), isTrue);
      expect(page.contains('editName: name'), isTrue);
    });

    test('主题页有入口、底栏消费图集、事件订阅齐全', () {
      final theme = read('lib/ui/config/theme_config_fragment.dart');
      expect(theme.contains("'bottom_bar_skin'"), isTrue);
      expect(theme.contains('BottomBarSkinActivity()'), isTrue);
      final main = read('lib/ui/main/main_activity.dart');
      expect(main.contains('bottomBarSkinSlotForTab(tab.name)'), isTrue,
          reason: '必须按 tab 身份映射，不能靠下标');
      expect(main.contains('resolveIconSync('), isTrue);
      expect(main.contains('EventBus.bottomBarSkin'), isTrue);
      expect(main.contains('BottomBarSkinManager.instance.init()'), isTrue);
    });

    test('搜索索引与 8 语言文案齐全', () {
      final index = read('lib/ui/config/settings_search_index.dart');
      expect(index.contains("titleKey: 'bottom_bar_skin'"), isTrue);
      expect(index.contains('ConfigTag.themeConfig'), isTrue);
      for (final name in [
        'zh.json',
        'zh_TW.json',
        'zh_HK.json',
        'en.json',
        'es.json',
        'pt.json',
        'vi.json',
        'ja.json',
      ]) {
        final map =
            jsonDecode(read('assets/i18n/$name')) as Map<String, dynamic>;
        for (final key in [
          'bottom_bar_skin',
          'bottom_bar_skin_summary',
          'bottom_bar_skin_assign',
          'bottom_bar_skin_need_selected',
        ]) {
          expect(map.containsKey(key), isTrue, reason: '$name 缺 $key');
        }
      }
    });
  });

  group('管理页', () {
    testWidgets('可打开且显示默认图标与导入入口', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: BottomBarSkinActivity()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ListTile), findsWidgets);
      expect(find.byIcon(Icons.add), findsOneWidget);
      expect(find.byIcon(Icons.file_open_outlined), findsOneWidget);
    });
  });
}
