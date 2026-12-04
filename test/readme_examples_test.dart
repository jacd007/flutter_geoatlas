@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every ```dart block in README.md must appear, line for line, in the
/// compiled example files of example/lib/readme. Regenerate the README with
/// `dart run tool/generate_readme.dart` after changing an example.
void main() {
  List<String> normalized(String code) => [
    for (final line in code.split('\n'))
      if (line.trim().isNotEmpty) line.trim(),
  ];

  final examples = normalized(
    Directory('example/lib/readme')
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .map((file) => file.readAsStringSync())
        .join('\n'),
  ).join('\n');

  final blocks = RegExp(r'```dart\n([\s\S]*?)```')
      .allMatches(File('README.md').readAsStringSync())
      .map((m) => m.group(1)!);

  test('the README has Dart examples', () {
    expect(blocks, isNotEmpty);
  });

  for (final (index, block) in blocks.indexed) {
    final lines = normalized(block);
    test('README example ${index + 1} (${lines.first}) is compiled code', () {
      expect(
        examples.contains(lines.join('\n')),
        isTrue,
        reason:
            'This README block is not in example/lib/readme/*.dart:\n$block\n'
            'Run dart run tool/generate_readme.dart',
      );
    });
  }

  test('the README is up to date with its template', () {
    final template = File('tool/README.template.md').readAsStringSync();
    final placeholders = RegExp(r'\{\{([a-z-]+)\}\}').allMatches(template);
    final dartBlocks = RegExp('```dart')
        .allMatches(File('README.md').readAsStringSync());
    expect(dartBlocks.length, placeholders.length);
  });
}
