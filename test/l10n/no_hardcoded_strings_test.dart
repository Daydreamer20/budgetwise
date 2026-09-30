import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the hard rule "no hardcoded user-facing UI strings".
///
/// Scans `lib/` for string literals passed directly to UI text widgets
/// (`Text('...')`) or label arguments (`label: '...'`). All user-facing
/// strings must come from `AppLocalizations` (ARB) instead.
///
/// This runs in CI via `flutter test`, so it enforces the rule without
/// requiring an IDE lint plugin. See DECISIONS.md for the rationale.
void main() {
  test('no hardcoded user-facing strings in lib/', () {
    final patterns = [
      // Text('literal') / Text("literal"), possibly across lines.
      RegExp(r'''Text\(\s*['"]'''),
      // label: 'literal' (e.g. NavigationDestination, Semantics).
      RegExp(r'''label:\s*['"]'''),
    ];

    final offenders = <String>[];
    final libDir = Directory('lib');
    final files =
        libDir
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    for (final file in files) {
      // Generated code owns its literals: Drift .g.dart files and the
      // gen-l10n output (whose source of truth is lib/l10n/*.arb).
      if (file.path.endsWith('.g.dart')) continue;
      if (file.path.contains(
        '${Platform.pathSeparator}l10n$Platform.pathSeparator',
      )) {
        continue;
      }

      // Strip line comments so commented-out code can't trip the scan.
      final code = file
          .readAsLinesSync()
          .map((line) => line.split('//').first)
          .join('\n');

      for (final pattern in patterns) {
        for (final match in pattern.allMatches(code)) {
          final lineNumber =
              '\n'.allMatches(code.substring(0, match.start)).length + 1;
          offenders.add('${file.path}:$lineNumber');
        }
      }
    }

    expect(
      offenders,
      isEmpty,
      reason:
          'Hardcoded user-facing strings found. Move them to lib/l10n/app_en.arb '
          'and use AppLocalizations instead:\n${offenders.join('\n')}',
    );
  });
}
