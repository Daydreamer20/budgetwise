import 'package:budgetwise/features/import_export/data/import_file_source.dart';
import 'package:budgetwise/features/import_export/data/import_wizard_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Scripted file source: returns [file] (or null for a user cancel).
class _ScriptedFileSource implements ImportFileSource {
  new(this.file);

  final PickedImportFile? file;

  @override
  Future<PickedImportFile?> pickCsv() async => file;
}

ProviderContainer _container(PickedImportFile? file) {
  final container = ProviderContainer(
    overrides: [
      importFileSourceProvider.overrideWithValue(_ScriptedFileSource(file)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Exercises the `pickFile` error branches that the widget tests never
/// hit: oversized files and structurally unparseable files.
void main() {
  test('pickFile reports tooLarge for an oversized file', () async {
    final container = _container(
      PickedImportFile(
        name: 'huge.csv',
        bytes: List<int>.filled(maxImportBytes + 1, 0x61),
      ),
    );
    await container.read(importWizardProvider.notifier).pickFile();
    final state = container.read(importWizardProvider);
    expect(state.fileError, equals(ImportFileError.tooLarge));
    expect(state.fileName, isNull);
    expect(state.allRows, isEmpty);
  });

  test('pickFile is a no-op when the user cancels', () async {
    final container = _container(null);
    await container.read(importWizardProvider.notifier).pickFile();
    final state = container.read(importWizardProvider);
    expect(state.fileError, isNull);
    expect(state.fileName, isNull);
  });

  // NOTE: the `ImportFileError.unreadable` branch is defensive-only. It
  // catches `ImportParseException` from `parseCsvRows`, but through this
  // path the delimiter always comes from `delimiterChar` (a single char)
  // and the `csv` package's decoder is fully lenient (verified by probe:
  // unterminated quotes, stray quotes and control bytes all parse
  // without throwing). The branch stays as a guard against future
  // `csv`-package strictness changes; it is documented as unreachable
  // rather than covered by a fabricated test.
}
