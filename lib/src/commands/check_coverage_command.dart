import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:cover/src/cover_command_runner.dart';
import 'package:cover/src/extensions/double_extension.dart';
import 'package:cover/src/extensions/record_extension.dart';
import 'package:cover/src/extensions/string_extension.dart';
import 'package:cover/src/models/coverage_result.dart';
import 'package:cover/src/models/exit_code.dart';
import 'package:cover/src/services/coverage_service.dart';
import 'package:dart_console/dart_console.dart';
import 'package:lcov_parser/lcov_parser.dart';

const filePathArgumentName = 'path';
const defaultFilePath = 'coverage/lcov.info';
const filePathHelp = 'Specify the coverage file path.';

const minCoverageArgumentName = 'min-coverage';
const defaultMinCoverage = 100.00;
const minCoverageHelp = 'Enforce a minimum coverage percentage.';

const displayFilesArgumentName = 'display-files';
const defaultDisplayFiles = true;
const displayFilesHelp = 'Print coverage files';

const excludeGeneratedArgumentName = 'exclude-generated';
const defaultExcludeGenerated = false;
const excludeGeneratedHelp =
    'Exclude common generated files (e.g., .g.dart, .freezed.dart)';

const excludePathsArgumentName = 'excluded-paths';
const defaultExcludePaths = '';
const excludePathsHelp =
    'Specify paths separate by comma to exclude from coverage';

const showUncoveredArgumentName = 'show-uncovered';
const defaultShowUncovered = false;
const showUncoveredHelp = 'Display uncovered line numbers';

const baselineArgumentName = 'baseline';
const baselineHelp = 'Specify a baseline coverage file to compare with.';

const githubAnnotationsArgumentName = githubAnnotationsFlag;
const defaultGithubAnnotations = false;
const githubAnnotationsHelp = githubAnnotationsDescription;

const commandDescription = 'Check code coverage';
const commandName = 'check';

class CheckCoverageCommand extends Command<int> {
  CheckCoverageCommand(this.console, {CoverageService? service})
      : _service = service ?? CoverageService() {
    argParser
      ..addFlag(
        jsonFlag,
        abbr: 'j',
        negatable: false,
        help: jsonDescription,
      )
      ..addFlag(
        markdownFlag,
        abbr: 'k',
        negatable: false,
        help: markdownDescription,
      )
      ..addFlag(
        githubAnnotationsArgumentName,
        abbr: 'g',
        negatable: false,
        help: githubAnnotationsHelp,
      )
      ..addFlag(
        displayFilesArgumentName,
        abbr: 'd',
        help: displayFilesHelp,
        defaultsTo: defaultDisplayFiles,
      )
      ..addOption(
        filePathArgumentName,
        defaultsTo: defaultFilePath,
        help: filePathHelp,
        abbr: 'p',
      )
      ..addOption(
        minCoverageArgumentName,
        defaultsTo: '$defaultMinCoverage',
        help: minCoverageHelp,
        abbr: 'm',
      )
      ..addOption(
        excludePathsArgumentName,
        defaultsTo: defaultExcludePaths,
        help: excludePathsHelp,
        abbr: 'e',
      )
      ..addFlag(
        excludeGeneratedArgumentName,
        help: excludeGeneratedHelp,
      )
      ..addFlag(
        showUncoveredArgumentName,
        abbr: 'u',
        help: showUncoveredHelp,
      )
      ..addOption(
        baselineArgumentName,
        abbr: 'b',
        help: baselineHelp,
      )
      ..addFlag(
        failuresOnlyArgumentName,
        abbr: 'f',
        help: failuresOnlyHelp,
        negatable: false,
      )
      ..addOption(
        fileMinCoverageArgumentName,
        abbr: 'c',
        help: fileMinCoverageHelp,
      );
  }

  final Console console;
  final CoverageService _service;

  @override
  String get description => commandDescription;

  @override
  String get name => commandName;

  @override
  FutureOr<int>? run() async {
    final isJson = getJsonArgument();

    try {
      final minCoverage = getMinCoverageArgument();
      final excludePaths = getExcludePathsArgument();
      final excludeGenerated = getExcludeGeneratedArgument();
      final fileMinCoverage = getFileMinCoverageArgument();

      final result = await _service.checkCoverage(
        filePath: getPathArgument(),
        minCoverage: minCoverage,
        excludePaths: excludePaths,
        excludeGenerated: excludeGenerated,
        baselinePath: getBaselineArgument(),
      );

      _displayResult(
        result,
        isJson: isJson,
        isMarkdown: getMarkdownArgument(),
        githubAnnotations: getGitHubAnnotationsArgument(),
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        excludePaths: excludePaths,
        excludeGenerated: excludeGenerated,
        displayFiles: getDisplayFilesArgument(),
        showUncovered: getShowUncoveredArgument(),
        failuresOnly: getFailuresOnlyArgument(),
      );

      return result.passesThresholds(
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
      )
          ? ExitCode.success.code
          : ExitCode.fail.code;
      // ignore: avoid_catching_errors
    } on ArgumentError catch (e) {
      return _handleError(
        e.message?.toString() ?? '',
        isJson: isJson,
        code: ExitCode.usage,
      );
    } on UsageException catch (e) {
      return _handleError(e.message, isJson: isJson, code: ExitCode.usage);
    } on PathNotFoundException catch (e) {
      return _handleError(
        e.osError?.message ?? e.message,
        isJson: isJson,
        code: ExitCode.osFile,
      );
    } on FileSystemException catch (e) {
      return _handleError(e.message, isJson: isJson, code: ExitCode.osFile);
    } on FileMustBeProvided catch (e) {
      return _handleError(e.errMsg(), isJson: isJson, code: ExitCode.osFile);
    } on FormatException catch (e) {
      return _handleError(e.message, isJson: isJson, code: ExitCode.usage);
    } catch (e) {
      return _handleError(
        'An unexpected error occurred: $e',
        isJson: isJson,
        code: ExitCode.software,
      );
    }
  }

  void _displayResult(
    CoverageResult result, {
    required bool isJson,
    required bool isMarkdown,
    required bool githubAnnotations,
    required double minCoverage,
    required List<String> excludePaths,
    required bool excludeGenerated,
    required bool displayFiles,
    required bool showUncovered,
    required bool failuresOnly,
    double? fileMinCoverage,
  }) {
    final currentCoverage = result.coverage;

    if (isJson) {
      final jsonOutput = const JsonEncoder.withIndent('  ').convert(
        result.toJson(
          minCoverage: minCoverage,
          fileMinCoverage: fileMinCoverage,
          excludePaths: excludePaths,
          excludeGenerated: excludeGenerated,
          failuresOnly: failuresOnly,
        ),
      );
      console.writeLine(jsonOutput);
    } else if (githubAnnotations) {
      for (final record in result.files) {
        final annotations = record.toGitHubAnnotations(
          minCoverage: fileMinCoverage ?? minCoverage,
        );
        for (final annotation in annotations) {
          console.writeLine(annotation);
        }
      }
    } else if (isMarkdown) {
      _displayMarkdownResult(
        result,
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        displayFiles: displayFiles,
        showUncovered: showUncovered,
        failuresOnly: failuresOnly,
      );
    } else {
      final color =
          currentCoverage.getCoverageColorAnsi(minCoverage: minCoverage);

      if (displayFiles) {
        final table = buildCoverageFileTable(showUncovered: showUncovered);
        for (final record in result.files) {
          final percentage = record.coveragePercentage;
          final threshold = fileMinCoverage ?? minCoverage;
          if (failuresOnly && percentage >= threshold) {
            continue;
          }
          table.insertRow(
            record.toRow(
              showUncovered: showUncovered,
              minCoverage: threshold,
              percentage: percentage,
            ),
          );
        }

        console.write(table);
      }

      console
        ..writeLine('Minimum coverage: $greenColor$minCoverage%\x1B[0m')
        ..resetColorAttributes();

      if (fileMinCoverage != null) {
        console
          ..writeLine(
            'Minimum file coverage: $greenColor$fileMinCoverage%\x1B[0m',
          )
          ..resetColorAttributes();
      }

      if (result.baselineCoverage != null) {
        final baseline = result.baselineCoverage!;
        final delta =
            (currentCoverage - baseline).roundToDoubleWithPrecision(2);
        final deltaPrefix = delta >= 0 ? '+' : '';
        final deltaColor = delta >= 0 ? greenColor : redColor;

        console
          ..writeLine('Baseline coverage: $yellowColor$baseline%\x1B[0m')
          ..resetColorAttributes()
          ..writeLine(
            'Current coverage: $color$currentCoverage% '
            '($deltaColor$deltaPrefix$delta%)\x1B[0m',
          );
      } else {
        console.writeLine('Current coverage: $color$currentCoverage%\x1B[0m');
      }
    }
  }

  void _displayMarkdownResult(
    CoverageResult result, {
    required double minCoverage,
    required bool displayFiles,
    required bool showUncovered,
    required bool failuresOnly,
    double? fileMinCoverage,
  }) {
    final currentCoverage = result.coverage;
    final emoji = currentCoverage.getCoverageEmoji(minCoverage: minCoverage);
    final progressBar =
        currentCoverage.getProgressBar(minCoverage: minCoverage);

    final buffer = StringBuffer()
      ..writeln('# $emoji Coverage Report')
      ..writeln()
      ..writeln('## Summary')
      ..writeln()
      ..writeln('- **Total Coverage:** $currentCoverage%')
      ..writeln('- **Progress:** `$progressBar`')
      ..writeln('- **Minimum Required:** $minCoverage%');

    if (fileMinCoverage != null) {
      buffer.writeln('- **Minimum File Required:** $fileMinCoverage%');
    }
    buffer.writeln();

    if (result.baselineCoverage != null) {
      final baseline = result.baselineCoverage!;
      final delta = (currentCoverage - baseline).roundToDoubleWithPrecision(2);
      final deltaPrefix = delta >= 0 ? '+' : '';

      buffer
        ..writeln('## Comparison')
        ..writeln()
        ..writeln('- **Baseline:** $baseline%')
        ..writeln('- **Delta:** $deltaPrefix$delta%')
        ..writeln();
    }

    if (displayFiles) {
      buffer
        ..writeln('## Files')
        ..writeln();

      final headers = [
        'Status',
        'File name',
        'Found Lines',
        'Hit Lines',
        'Coverage',
      ];
      if (showUncovered) {
        headers.add('Uncovered Lines');
      }

      buffer
        ..writeln('| ${headers.join(' | ')} |')
        ..writeln('| ${headers.map((_) => '---').join(' | ')} |');

      for (final record in result.files) {
        final percentage = record.coveragePercentage;
        final threshold = fileMinCoverage ?? minCoverage;
        if (failuresOnly && percentage >= threshold) {
          continue;
        }

        buffer.writeln(
          record.toMarkdownRow(
            showUncovered: showUncovered,
            minCoverage: threshold,
            percentage: percentage,
          ),
        );
      }
      buffer.writeln();
    }

    console.write(buffer.toString());
  }

  int _handleError(
    String message, {
    required bool isJson,
    required ExitCode code,
  }) {
    final sanitizedMessage = message.sanitize();
    if (isJson) {
      final errorJson = jsonEncode({
        'error': sanitizedMessage,
        'exit_code': code.code,
        'status': code.name,
      });
      console.writeLine(errorJson);
    } else {
      console
        ..writeErrorLine(sanitizedMessage)
        ..writeLine()
        ..writeLine(usage);
    }
    return code.code;
  }

  Table buildCoverageFileTable({bool showUncovered = false}) {
    final table = Table()
      ..insertColumn(header: 'File name')
      ..insertColumn(header: 'Found Lines', alignment: TextAlignment.center)
      ..insertColumn(header: 'Hit Lines', alignment: TextAlignment.center)
      ..insertColumn(header: 'Coverage', alignment: TextAlignment.center);

    if (showUncovered) {
      table.insertColumn(
        header: 'Uncovered Lines',
        alignment: TextAlignment.center,
      );
    }

    return table..borderColor = ConsoleColor.black;
  }

  String? _getOption(String name) {
    final local = argResults;
    if (local != null && local.wasParsed(name)) {
      return local[name] as String?;
    }
    return globalResults?[name] as String? ?? local?[name] as String?;
  }

  bool? _getFlag(String name) {
    final local = argResults;
    if (local != null && local.wasParsed(name)) {
      return local[name] as bool?;
    }
    final global = globalResults;
    if (global != null && global.wasParsed(name)) {
      return global[name] as bool?;
    }
    return local?[name] as bool? ?? global?[name] as bool?;
  }

  double getMinCoverageArgument() {
    final minCoverageArg = _getOption(minCoverageArgumentName);

    if (minCoverageArg == null || minCoverageArg.isEmpty) {
      return defaultMinCoverage;
    }

    final minCoverage = double.tryParse(minCoverageArg);

    if (minCoverage == null ||
        minCoverage.isNaN ||
        minCoverage < 0 ||
        minCoverage > 100) {
      throw UsageException(
        'Invalid value for --$minCoverageArgumentName. '
            'Expected a number between 0 and 100.',
        '--$minCoverageArgumentName $minCoverageArg',
      );
    }

    return minCoverage;
  }

  String getPathArgument() {
    return _getOption(filePathArgumentName) ?? defaultFilePath;
  }

  bool getDisplayFilesArgument() {
    return _getFlag(displayFilesArgumentName) ?? defaultDisplayFiles;
  }

  List<String> getExcludePathsArgument() {
    final excludePathsString =
        _getOption(excludePathsArgumentName) ?? defaultExcludePaths;

    if (excludePathsString.isEmpty) {
      return [];
    }

    return excludePathsString.split(',').map((e) => e.trim()).toList();
  }

  bool getExcludeGeneratedArgument() {
    return _getFlag(excludeGeneratedArgumentName) ?? defaultExcludeGenerated;
  }

  bool getJsonArgument() {
    return _getFlag(jsonFlag) ?? false;
  }

  bool getMarkdownArgument() {
    return _getFlag(markdownFlag) ?? false;
  }

  bool getShowUncoveredArgument() {
    return _getFlag(showUncoveredArgumentName) ?? defaultShowUncovered;
  }

  bool getGitHubAnnotationsArgument() {
    return _getFlag(githubAnnotationsArgumentName) ?? defaultGithubAnnotations;
  }

  String? getBaselineArgument() {
    return _getOption(baselineArgumentName);
  }

  bool getFailuresOnlyArgument() {
    return _getFlag(failuresOnlyArgumentName) ?? defaultFailuresOnly;
  }

  double? getFileMinCoverageArgument() {
    final fileMinCoverageArg = _getOption(fileMinCoverageArgumentName);

    if (fileMinCoverageArg == null || fileMinCoverageArg.isEmpty) {
      return null;
    }

    final fileMinCoverage = double.tryParse(fileMinCoverageArg);

    if (fileMinCoverage == null ||
        fileMinCoverage.isNaN ||
        fileMinCoverage < 0 ||
        fileMinCoverage > 100) {
      throw UsageException(
        'Invalid value for --$fileMinCoverageArgumentName. '
            'Expected a number between 0 and 100.',
        '--$fileMinCoverageArgumentName $fileMinCoverageArg',
      );
    }

    return fileMinCoverage;
  }
}
