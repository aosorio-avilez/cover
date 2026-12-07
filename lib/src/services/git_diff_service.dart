import 'dart:io';

import 'package:cover/src/models/diff_coverage_result.dart';
import 'package:lcov_parser/lcov_parser.dart';
import 'package:path/path.dart' as path;

typedef ProcessRunner = Future<ProcessResult> Function(
  String executable,
  List<String> arguments, {
  String? workingDirectory,
});

class GitDiffService {
  GitDiffService({
    Directory? currentDirectory,
    ProcessRunner? processRunner,
  }) : _currentDirectory = currentDirectory ?? Directory.current,
       _processRunner = processRunner ?? _defaultProcessRunner;

  final Directory _currentDirectory;
  final ProcessRunner _processRunner;

  static final _hunkHeaderRegExp = RegExp(
    r'^@@ -\d+(?:,\d+)? \+(\d+)(?:,(\d+))? @@',
  );

  static Future<ProcessResult> _defaultProcessRunner(
    String executable,
    List<String> arguments, {
    String? workingDirectory,
  }) {
    return Process.run(
      executable,
      arguments,
      workingDirectory: workingDirectory,
    );
  }

  Future<Map<String, Set<int>>> getChangedLines(String diffTarget) async {
    if (diffTarget.isEmpty) {
      throw const FormatException('Diff target cannot be empty.');
    }

    final potentialFile = File(
      path.isAbsolute(diffTarget)
          ? diffTarget
          : path.join(_currentDirectory.path, diffTarget),
    );

    if (potentialFile.existsSync()) {
      final diffContent = await potentialFile.readAsString();
      return parseUnifiedDiff(diffContent);
    }

    if (diffTarget.startsWith('-')) {
      throw FormatException('Invalid git diff reference: "$diffTarget".');
    }

    final result = await _processRunner(
      'git',
      ['diff', '--unified=0', '--no-color', diffTarget, '--'],
      workingDirectory: _currentDirectory.path,
    );

    if (result.exitCode != 0) {
      final stderrText = result.stderr.toString().trim();
      throw FormatException(
        'Failed to run git diff for "$diffTarget"'
        '${stderrText.isNotEmpty ? ': $stderrText' : '.'}',
      );
    }

    return parseUnifiedDiff(result.stdout.toString());
  }

  Map<String, Set<int>> parseUnifiedDiff(String diffContent) {
    final changedLines = <String, Set<int>>{};
    String? currentFile;

    for (final rawLine in diffContent.split('\n')) {
      final line = rawLine.endsWith('\r')
          ? rawLine.substring(0, rawLine.length - 1)
          : rawLine;

      if (line.startsWith('+++ ')) {
        final target = line.substring(4).trim();
        if (target == '/dev/null') {
          currentFile = null;
        } else if (target.startsWith('b/')) {
          currentFile = target.substring(2).replaceAll(r'\', '/');
        } else {
          currentFile = target.replaceAll(r'\', '/');
        }
        continue;
      }

      if (currentFile != null && line.startsWith('@@ ')) {
        final match = _hunkHeaderRegExp.firstMatch(line);
        if (match != null) {
          final startLine = int.parse(match.group(1)!);
          final countGroup = match.group(2);
          final lineCount = countGroup == null ? 1 : int.parse(countGroup);
          if (lineCount > 0) {
            final fileLines = changedLines.putIfAbsent(currentFile, () => {});
            for (var i = 0; i < lineCount; i++) {
              fileLines.add(startLine + i);
            }
          }
        }
      }
    }

    return changedLines;
  }

  DiffCoverageResult evaluateDiffCoverage(
    List<Record> records,
    Map<String, Set<int>> changedLinesByFile,
  ) {
    var linesFound = 0;
    var linesHit = 0;

    for (final record in records) {
      final file = record.file;
      if (file == null) continue;
      final changedLines = changedLinesByFile[file];
      if (changedLines == null || changedLines.isEmpty) continue;

      final details = record.lines?.details;
      if (details == null) continue;

      for (final detail in details) {
        final line = detail.line;
        if (line != null && changedLines.contains(line)) {
          linesFound++;
          if ((detail.hit ?? 0) > 0) {
            linesHit++;
          }
        }
      }
    }

    final coverage = linesFound == 0
        ? 100.0
        : ((linesHit * 100 / linesFound) * 100).roundToDouble() / 100;

    return DiffCoverageResult(
      changedFiles: changedLinesByFile.keys.toSet(),
      linesFound: linesFound,
      linesHit: linesHit,
      coverage: coverage,
    );
  }
}
