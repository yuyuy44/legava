import 'package:code_assets/code_assets.dart';
import 'package:sqlite3/src/hook/assets.dart';

void main() {
  final lib = PrebuiltSqliteLibrary(
    os: TargetOperatingSystem.windows,
    architecture: Architecture.x64,
    type: LibraryType.sqlite3,
  );
  print('dirname: ${lib.dirname}');
  print('sourceFilename: ${lib.sourceFilename}');

  final fileName = OS.windows.libraryFileName(
    lib.type.basename,
    DynamicLoadingBundled(),
  );
  print('fileName: $fileName');
}
