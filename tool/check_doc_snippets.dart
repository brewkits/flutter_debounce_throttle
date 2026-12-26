// Compiles the Dart samples in the documentation.
//
// Every ```dart block has to pass the analyzer. A block may contain
// declarations, statements, or one expression such as a widget. Names like
// `api` or `showError` come from tool/doc_snippets_prelude.dart. Blocks that
// need other packages or only show an outline are marked ```dart no-check.
//
// Usage: dart tool/check_doc_snippets.dart
import 'dart:io';

const _documents = [
  'README.md',
  'FAQ.md',
  'MIGRATION_GUIDE.md',
  'docs/API_REFERENCE.md',
  'docs/BEST_PRACTICES.md',
  'docs/COMPARISON.md',
  'docs/FROM_EASY_DEBOUNCE.md',
  'packages/dart_debounce_throttle/README.md',
  'packages/dart_debounce_throttle_redis/README.md',
  'packages/flutter_debounce_throttle/README.md',
  'packages/flutter_debounce_throttle_hooks/README.md',
  'packages/flutter_debounce_throttle_riverpod/README.md',
];

void main() {
  final root = File.fromUri(Platform.script).parent.parent.path;
  final app = Directory.systemTemp.createTempSync('doc_snippets');
  try {
    File('${app.path}/pubspec.yaml').writeAsStringSync(_pubspec(root));
    Directory('${app.path}/lib').createSync();
    File('$root/tool/doc_snippets_prelude.dart')
        .copySync('${app.path}/lib/prelude.dart');

    final origins = <String, String>{};
    var skipped = 0;
    for (final document in _documents) {
      final lines = File('$root/$document').readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (!lines[i].startsWith('```dart')) continue;
        final check = lines[i].trim() == '```dart';
        final start = i + 1;
        while (lines[++i] != '```') {}
        if (!check) {
          skipped++;
          continue;
        }
        final name = 'snippet_${origins.length}.dart';
        origins[name] = '$document:$start';
        File('${app.path}/lib/$name')
            .writeAsStringSync(_wrap(lines.sublist(start, i)));
      }
    }

    _run('flutter', ['pub', 'get'], app.path);
    final result = Process.runSync(
      'dart',
      ['analyze', '--no-fatal-warnings', '.'],
      workingDirectory: app.path,
      runInShell: true,
    );
    final errors = '${result.stdout}'
        .split('\n')
        .where((line) => line.trimLeft().startsWith('error'))
        .map((line) => line.replaceAllMapped(
              RegExp(r'lib/(snippet_\d+\.dart):\d+:\d+'),
              (m) => origins[m[1]]!,
            ))
        .toList();
    errors.forEach(stderr.writeln);
    if (result.exitCode != 0 && errors.isEmpty) {
      stderr.write('${result.stdout}${result.stderr}');
    }
    stdout.writeln('${origins.length} samples checked, $skipped marked '
        'no-check, ${errors.length} errors');
    exitCode = result.exitCode;
  } finally {
    app.deleteSync(recursive: true);
  }
}

String _wrap(List<String> lines) {
  final imports = lines.where((l) => l.startsWith('import '));
  final body = lines.where((l) => !l.startsWith('import ')).join('\n').trim();
  final code = body
      .split('\n')
      .where((l) => !l.trimLeft().startsWith('//'))
      .join('\n')
      .trim();

  final String content;
  if (RegExp(r'^(class|mixin|void main\(|@riverpod)', multiLine: true)
      .hasMatch(code)) {
    content = body;
  } else {
    final isExpression = !code.endsWith(';') && !code.endsWith('}');
    // Inside a State, so that setState and context exist.
    content = 'abstract class _S extends State<SearchPage> {\n'
        '  List<User> _users = [];\n'
        '  bool _isLoading = false;\n'
        '  Future<void> snippet() async {\n'
        '${isExpression ? 'final value =\n$body\n;' : body}\n'
        '  }\n}';
  }
  return '${imports.join('\n')}\n'
      "import 'package:flutter/material.dart' hide SearchController;\n"
      "import 'package:flutter_debounce_throttle_hooks/"
      "flutter_debounce_throttle_hooks.dart';\n"
      "import 'package:flutter_hooks/flutter_hooks.dart';\n"
      "import 'package:doc_snippets/prelude.dart';\n\n$content\n";
}

String _pubspec(String root) => '''
name: doc_snippets
publish_to: none
environment:
  sdk: ^3.8.0
dependencies:
  flutter:
    sdk: flutter
  flutter_hooks: any
  flutter_debounce_throttle_hooks:
    path: $root/packages/flutter_debounce_throttle_hooks
dependency_overrides:
  dart_debounce_throttle:
    path: $root/packages/dart_debounce_throttle
  flutter_debounce_throttle:
    path: $root/packages/flutter_debounce_throttle
''';

void _run(String command, List<String> arguments, String directory) {
  final result = Process.runSync(command, arguments,
      workingDirectory: directory, runInShell: true);
  if (result.exitCode != 0) {
    stderr.write('${result.stdout}${result.stderr}');
    exit(1);
  }
}
