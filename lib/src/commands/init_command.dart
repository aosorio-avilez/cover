import 'dart:async';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:cover/src/extensions/string_extension.dart';
import 'package:cover/src/models/exit_code.dart';
import 'package:dart_console/dart_console.dart';
import 'package:path/path.dart' as path;

class InitCommand extends Command<int> {
  InitCommand(
    this.console, {
    Directory? currentDirectory,
  }) : _currentDirectory = currentDirectory ?? Directory.current {
    argParser.addFlag(
      'force',
      abbr: 'f',
      negatable: false,
      help: 'Overwrite an existing cover.yaml file.',
    );
  }

  final Console console;
  final Directory _currentDirectory;

  @override
  String get name => 'init';

  @override
  String get description => 'Create a default cover.yaml configuration file.';

  static const defaultTemplate = '''
# cover configuration file
# CLI flags always override values defined here.

path: coverage
min_coverage: 80.0
# file_min_coverage: 70.0
exclude_generated: true
excluded_paths: []
show_uncovered: true
failures_only: false
display_files: true
''';

  @override
  FutureOr<int> run() async {
    final force = argResults?.flag('force') ?? false;
    final targetFile = File(path.join(_currentDirectory.path, 'cover.yaml'));

    try {
      if (targetFile.existsSync() && !force) {
        console.writeErrorLine(
          'cover.yaml already exists. Use --force to overwrite it.',
        );
        return ExitCode.usage.code;
      }

      await targetFile.writeAsString(defaultTemplate);
      console.writeLine('Created cover.yaml at ${targetFile.path.sanitize()}');
      return ExitCode.success.code;
    } on FileSystemException catch (e) {
      console.writeErrorLine(e.message.sanitize());
      return ExitCode.osFile.code;
    }
  }
}
