import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A file the user picked for import.
class PickedImportFile {
  /// Creates the picked file.
  const new({required this.name, required this.bytes});

  /// Display name (e.g. `statement.csv`).
  final String name;

  /// Raw file bytes.
  final List<int> bytes;
}

/// Seam over the platform file picker, so widget tests can inject fake
/// file bytes without the OS picker.
abstract class ImportFileSource {
  /// Opens the picker; returns null when the user cancels.
  Future<PickedImportFile?> pickCsv();
}

/// [ImportFileSource] backed by the `file_picker` plugin.
///
/// Uses the system document picker (Storage Access Framework on
/// Android, UIDocumentPicker on iOS); bytes are read on demand through
/// the content resolver, so no storage permission and no
/// AndroidManifest/Info.plist changes are needed.
class FilePickerImportFileSource implements ImportFileSource {
  /// Creates the source.
  const new();

  @override
  Future<PickedImportFile?> pickCsv() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv', 'tsv', 'txt'],
    );
    if (files.isEmpty) return null;
    final file = files.first;
    final bytes = await file.readAsBytes();
    return PickedImportFile(name: file.name, bytes: bytes);
  }
}

/// The active [ImportFileSource]; overridden with a fake in tests.
final importFileSourceProvider = Provider<ImportFileSource>((ref) {
  return const FilePickerImportFileSource();
});
