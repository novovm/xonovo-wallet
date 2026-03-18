import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AppStrings key usage in lib should be defined in localization map', () {
    final sourcePattern = RegExp(
      r"(?<!\w)(?:AppStrings\.of\([^)]+\)\.|_)?(?:t|tf)\('([^']+)'\)",
      multiLine: true,
    );
    final keyPattern = RegExp(
      r"'([^']+)'\s*:",
      multiLine: true,
    );

    final libDir = Directory('lib');
    final usedKeys = <String>{};
    for (final entry in libDir.listSync(recursive: true)) {
      if (entry is! File || !entry.path.endsWith('.dart')) {
        continue;
      }
      final content = entry.readAsStringSync();
      for (final match in sourcePattern.allMatches(content)) {
        final key = match.group(1);
        if (key != null && key.isNotEmpty) {
          usedKeys.add(key);
        }
      }
    }

    final localizationSource = File(
      'lib/core/i18n/app_localizations.dart',
    ).readAsStringSync();
    final localizationKeys = <String>{
      for (final match in keyPattern.allMatches(localizationSource))
        if (match.group(1)?.isNotEmpty ?? false) match.group(1)!,
    };

    final missingKeys = usedKeys.difference(localizationKeys).toList()..sort();
    expect(
      missingKeys,
      isEmpty,
      reason:
          'Missing localization keys:\n${missingKeys.join('\\n')}',
    );
  });
}
