import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:legava/ui/association/base_association_view_model.dart';

class _TestImport with BaseAssociationViewModel {
  String? detectedType;

  @override
  Future<void> onImportSuccess(String type, String json) async {
    detectedType = type;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('本端导出的 snake_case 书源 JSON 能被识别为书源', () async {
    final file = File(
      '${Directory.systemTemp.path}/legava_import_type_probe.json',
    );
    await file.writeAsString(
      '[{"book_source_url":"https://probe.test","book_source_name":"probe"}]',
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    final vm = _TestImport();
    await vm.importJson(Uri.file(file.path));
    expect(vm.detectedType, 'bookSource');
  });

  test('带 UTF-8 BOM 的书源 JSON 仍能被识别', () async {
    final file = File(
      '${Directory.systemTemp.path}/legava_import_bom_probe.json',
    );
    await file.writeAsString(
      '\uFEFF[{"book_source_url":"https://bom.test","book_source_name":"bom"}]',
    );
    addTearDown(() => file.existsSync() ? file.deleteSync() : null);

    final vm = _TestImport();
    await vm.importJson(Uri.file(file.path));
    expect(vm.detectedType, 'bookSource');
  });
}
