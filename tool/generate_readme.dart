// Regenerates README.md from tool/README.template.md, replacing each
// {{name}} with the code between "// readme:name" and "// readme:end" in
// example/lib/readme/*.dart. Those files are compiled by the analyzer and checked
// by example/lib/readme/readme_examples_test.dart, so the README always matches
// the real API.
//
// Usage: dart run tool/generate_readme.dart
// ignore_for_file: avoid_print

import 'dart:io';

void main() {
  final snippets = <String, String>{};
  final marker = RegExp(r'// readme:([a-z-]+)\n([\s\S]*?)// readme:end');
  for (final file in Directory('example/lib/readme').listSync()) {
    if (file is! File || !file.path.endsWith('.dart')) continue;
    for (final match in marker.allMatches(file.readAsStringSync())) {
      snippets[match.group(1)!] = _dedent(match.group(2)!);
    }
  }
  var readme = File('tool/README.template.md').readAsStringSync();
  final missing = <String>{};
  readme = readme.replaceAllMapped(RegExp(r'\{\{([a-z-]+)\}\}'), (match) {
    final snippet = snippets[match.group(1)!];
    if (snippet == null) missing.add(match.group(1)!);
    return snippet ?? match.group(0)!;
  });
  if (missing.isNotEmpty) {
    stderr.writeln('Missing snippets: ${missing.join(', ')}');
    exitCode = 1;
    return;
  }
  File('README.md').writeAsStringSync(readme);
  print('README.md updated (${snippets.length} snippets).');
}

String _dedent(String code) {
  final lines = code.trimRight().split('\n');
  final indents = lines
      .where((line) => line.trim().isNotEmpty)
      .map((line) => line.length - line.trimLeft().length);
  final indent = indents.isEmpty ? 0 : indents.reduce((a, b) => a < b ? a : b);
  return lines
      .map((line) => line.length >= indent ? line.substring(indent) : line)
      .join('\n');
}
