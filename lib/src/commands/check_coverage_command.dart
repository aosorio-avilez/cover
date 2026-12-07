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
import 'package:cover/src/services/badge_service.dart';
import 'package:cover/src/services/config_service.dart';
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

const String githubAnnotationsArgumentName = githubAnnotationsFlag;
const defaultGithubAnnotations = false;
const String githubAnnotationsHelp = githubAnnotationsDescription;

const configArgumentName = 'config';
const configHelp = 'Specify a path to a cover.yaml configuration file.';

const diffArgumentName = 'diff';
const diffHelp =
    'Compare coverage against a Git ref or unified diff file (.diff/.patch).';

const diffMinCoverageArgumentName = 'diff-min-coverage';
const diffMinCoverageHelp =
    'Enforce a minimum coverage percentage on lines changed in --diff.';

const changedOnlyArgumentName = 'changed-only';
const changedOnlyHelp =
    'Filter coverage checks and reports to files changed in --diff.';

const outputLcovArgumentName = 'output-lcov';
const outputLcovHelp =
    'Export merged and filtered coverage data to an LCOV .info file.';

const reportFileArgumentName = 'report-file';
const reportFileHelp = 'Write a Markdown (or JSON) report to a file.';

const badgeArgumentName = 'badge';
const badgeHelp = 'Generate an SVG coverage badge at the specified path.';

const colorArgumentName = 'color';
const colorHelp = 'Enable or disable ANSI colors (respects NO_COLOR).';

const verboseArgumentName = 'verbose';
const verboseHelp = 'Print diagnostic details to stderr.';

const allowExternalPathsArgumentName = 'allow-external-paths';
const allowExternalPathsHelp =
    'Allow reading or writing files outside the current working directory.';

const commandDescription = 'Check code coverage';
const commandName = 'check';

class CheckCoverageCommand extends Command<int> {
  CheckCoverageCommand(
    this.console, {
    CoverageService? service,
    ConfigService? configService,
    BadgeService? badgeService,
    Map<String, String>? environment,
  }) : _service = service ?? CoverageService(),
       _configService = configService ?? ConfigService(),
       _badgeService = badgeService ?? const BadgeService(),
       _environment = environment ?? Platform.environment {
    argParser
      ..addFlag(jsonFlag, abbr: 'j', negatable: false, help: jsonDescription)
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
      ..addFlag(excludeGeneratedArgumentName, help: excludeGeneratedHelp)
      ..addFlag(showUncoveredArgumentName, abbr: 'u', help: showUncoveredHelp)
      ..addOption(baselineArgumentName, abbr: 'b', help: baselineHelp)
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
      )
      ..addOption(configArgumentName, help: configHelp)
      ..addOption(diffArgumentName, help: diffHelp)
      ..addOption(diffMinCoverageArgumentName, help: diffMinCoverageHelp)
      ..addFlag(
        changedOnlyArgumentName,
        negatable: false,
        help: changedOnlyHelp,
      )
      ..addOption(outputLcovArgumentName, abbr: 'l', help: outputLcovHelp)
      ..addOption(reportFileArgumentName, abbr: 'o', help: reportFileHelp)
      ..addOption(badgeArgumentName, help: badgeHelp)
      ..addFlag(colorArgumentName, defaultsTo: true, help: colorHelp)
      ..addFlag(verboseArgumentName, negatable: false, help: verboseHelp)
      ..addFlag(
        allowExternalPathsArgumentName,
        negatable: false,
        help: allowExternalPathsHelp,
      );
  }

  final Console console;
  final CoverageService _service;
  final ConfigService _configService;
  final BadgeService _badgeService;
  final Map<String, String> _environment;

  @override
  String get description => commandDescription;

  @override
  String get name => commandName;

  @override
  FutureOr<int>? run() async {
    final isJson = getJsonArgument();

    try {
      final config = await _configService.loadConfig(
        configPath: _getExplicitOption(configArgumentName),
      );
      final isVerbose =
          _resolveFlag(verboseArgumentName, config.verbose) ?? false;
      final allowExternalPaths =
          _resolveFlag(
            allowExternalPathsArgumentName,
            config.allowExternalPaths,
          ) ??
          false;
      final filePath =
          _resolveOption(filePathArgumentName, config.path) ?? defaultFilePath;
      final minCoverage = getMinCoverageArgument(
        configDefault: config.minCoverage,
      );
      final fileMinCoverage = getFileMinCoverageArgument(
        configDefault: config.fileMinCoverage,
      );
      final diffTarget = _resolveOption(diffArgumentName, config.diff);
      final diffMinCoverage = getDiffMinCoverageArgument(
        configDefault: config.diffMinCoverage,
      );
      final changedOnly =
          _resolveFlag(changedOnlyArgumentName, config.changedOnly) ?? false;
      final excludePaths = getExcludePathsArgument(
        configDefault: config.excludedPaths,
      );
      final excludeGenerated =
          _resolveFlag(excludeGeneratedArgumentName, config.excludeGenerated) ??
          defaultExcludeGenerated;
      final baselinePath = _resolveOption(
        baselineArgumentName,
        config.baseline,
      );
      final outputLcovPath = _resolveOption(
        outputLcovArgumentName,
        config.outputLcov,
      );
      final reportFilePath = _resolveOption(
        reportFileArgumentName,
        config.reportFile,
      );
      final badgePath = _resolveOption(badgeArgumentName, config.badge);

      if (isVerbose) {
        console.writeErrorLine(
          '[cover] Checking coverage for "${filePath.sanitize()}" '
          '(min: $minCoverage%, excludeGenerated: $excludeGenerated)',
        );
      }

      final result = await _service.checkCoverage(
        filePath: filePath,
        minCoverage: minCoverage,
        excludePaths: excludePaths,
        excludeGenerated: excludeGenerated,
        baselinePath: baselinePath,
        allowExternalPaths: allowExternalPaths,
        diffTarget: diffTarget,
        changedOnly: changedOnly,
        outputLcovPath: outputLcovPath,
      );

      final isMarkdown = getMarkdownArgument();
      final displayFiles =
          _resolveFlag(displayFilesArgumentName, config.displayFiles) ??
          defaultDisplayFiles;
      final showUncovered =
          _resolveFlag(showUncoveredArgumentName, config.showUncovered) ??
          defaultShowUncovered;
      final failuresOnly =
          _resolveFlag(failuresOnlyArgumentName, config.failuresOnly) ??
          defaultFailuresOnly;
      final useColor = _resolveUseColor(config.color);

      _displayResult(
        result,
        isJson: isJson,
        isMarkdown: isMarkdown,
        githubAnnotations: getGitHubAnnotationsArgument(),
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        diffMinCoverage: diffMinCoverage,
        excludePaths: excludePaths,
        excludeGenerated: excludeGenerated,
        displayFiles: displayFiles,
        showUncovered: showUncovered,
        failuresOnly: failuresOnly,
        changedOnly: changedOnly,
        useColor: useColor,
      );

      await _writeSideOutputs(
        result,
        isJson: isJson,
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        diffMinCoverage: diffMinCoverage,
        excludePaths: excludePaths,
        excludeGenerated: excludeGenerated,
        displayFiles: displayFiles,
        showUncovered: showUncovered,
        failuresOnly: failuresOnly,
        changedOnly: changedOnly,
        allowExternalPaths: allowExternalPaths,
        reportFilePath: reportFilePath,
        badgePath: badgePath,
      );

      return result.passesThresholds(
            minCoverage: minCoverage,
            fileMinCoverage: fileMinCoverage,
            diffMinCoverage: diffMinCoverage,
          )
          ? ExitCode.success.code
          : ExitCode.fail.code;
      // Intentional: map any ArgumentError from validation to ExitCode.usage.
      // ignore: avoid_catching_errors
    } on ArgumentError catch (e) {
      return _handleError(
        e.message?.toString() ?? '',
        isJson: isJson,
        code: .usage,
      );
    } on UsageException catch (e) {
      return _handleError(e.message, isJson: isJson, code: .usage);
    } on PathNotFoundException catch (e) {
      return _handleError(
        e.osError?.message ?? e.message,
        isJson: isJson,
        code: .osFile,
      );
    } on FileSystemException catch (e) {
      return _handleError(e.message, isJson: isJson, code: .osFile);
    } on FileMustBeProvided catch (e) {
      return _handleError(e.errMsg(), isJson: isJson, code: .osFile);
    } on FormatException catch (e) {
      return _handleError(e.message, isJson: isJson, code: .usage);
    } on Object catch (e, stackTrace) {
      final isVerbose = _getFlag(verboseArgumentName) ?? false;
      final code = _handleError(
        'An unexpected error occurred: $e',
        isJson: isJson,
        code: .software,
      );
      if (isVerbose && !isJson) {
        console.writeErrorLine(stackTrace.toString().sanitize());
      }
      return code;
    }
  }

  Future<void> _writeSideOutputs(
    CoverageResult result, {
    required bool isJson,
    required double minCoverage,
    required List<String> excludePaths,
    required bool excludeGenerated,
    required bool displayFiles,
    required bool showUncovered,
    required bool failuresOnly,
    required bool changedOnly,
    required bool allowExternalPaths,
    double? fileMinCoverage,
    double? diffMinCoverage,
    String? reportFilePath,
    String? badgePath,
  }) async {
    if (reportFilePath != null && reportFilePath.isNotEmpty) {
      final resolvedReport = await _service.resolveSafePath(
        reportFilePath,
        allowExternalPaths: allowExternalPaths,
      );
      final reportFile = File(resolvedReport);
      await reportFile.parent.create(recursive: true);
      final content = isJson
          ? _buildJsonString(
              result,
              minCoverage: minCoverage,
              fileMinCoverage: fileMinCoverage,
              diffMinCoverage: diffMinCoverage,
              excludePaths: excludePaths,
              excludeGenerated: excludeGenerated,
              failuresOnly: failuresOnly,
              changedOnly: changedOnly,
            )
          : _buildMarkdownString(
              result,
              minCoverage: minCoverage,
              fileMinCoverage: fileMinCoverage,
              diffMinCoverage: diffMinCoverage,
              displayFiles: displayFiles,
              showUncovered: showUncovered,
              failuresOnly: failuresOnly,
            );
      await reportFile.writeAsString(content);
    }

    if (badgePath != null && badgePath.isNotEmpty) {
      final resolvedBadge = await _service.resolveSafePath(
        badgePath,
        allowExternalPaths: allowExternalPaths,
      );
      await _badgeService.writeBadgeFile(
        outputPath: resolvedBadge,
        coverage: result.coverage,
        minCoverage: minCoverage,
      );
    }
  }

  bool _resolveUseColor(bool? configColor) {
    final noColorEnv = _environment['NO_COLOR'];
    if (noColorEnv != null && noColorEnv.isNotEmpty) {
      return false;
    }
    final explicitCli = _getExplicitFlag(colorArgumentName);
    return explicitCli ?? configColor ?? true;
  }

  String _buildJsonString(
    CoverageResult result, {
    required double minCoverage,
    required List<String> excludePaths,
    required bool excludeGenerated,
    required bool failuresOnly,
    required bool changedOnly,
    double? fileMinCoverage,
    double? diffMinCoverage,
  }) {
    return const JsonEncoder.withIndent('  ').convert(
      result.toJson(
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        diffMinCoverage: diffMinCoverage,
        excludePaths: excludePaths,
        excludeGenerated: excludeGenerated,
        failuresOnly: failuresOnly,
        changedOnly: changedOnly,
      ),
    );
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
    required bool changedOnly,
    required bool useColor,
    double? fileMinCoverage,
    double? diffMinCoverage,
  }) {
    final currentCoverage = result.coverage;

    if (isJson) {
      console.writeLine(
        _buildJsonString(
          result,
          minCoverage: minCoverage,
          fileMinCoverage: fileMinCoverage,
          diffMinCoverage: diffMinCoverage,
          excludePaths: excludePaths,
          excludeGenerated: excludeGenerated,
          failuresOnly: failuresOnly,
          changedOnly: changedOnly,
        ),
      );
    } else if (githubAnnotations) {
      for (final record in result.files) {
        record
            .toGitHubAnnotations(minCoverage: fileMinCoverage ?? minCoverage)
            .forEach(console.writeLine);
      }
    } else if (isMarkdown) {
      console.write(
        _buildMarkdownString(
          result,
          minCoverage: minCoverage,
          fileMinCoverage: fileMinCoverage,
          diffMinCoverage: diffMinCoverage,
          displayFiles: displayFiles,
          showUncovered: showUncovered,
          failuresOnly: failuresOnly,
        ),
      );
    } else {
      _displayTerminalResult(
        result,
        currentCoverage: currentCoverage,
        minCoverage: minCoverage,
        fileMinCoverage: fileMinCoverage,
        diffMinCoverage: diffMinCoverage,
        displayFiles: displayFiles,
        showUncovered: showUncovered,
        failuresOnly: failuresOnly,
        useColor: useColor,
      );
    }
  }

  void _displayTerminalResult(
    CoverageResult result, {
    required double currentCoverage,
    required double minCoverage,
    required bool displayFiles,
    required bool showUncovered,
    required bool failuresOnly,
    required bool useColor,
    double? fileMinCoverage,
    double? diffMinCoverage,
  }) {
    final color = currentCoverage.getCoverageColorAnsi(
      minCoverage: minCoverage,
      useColor: useColor,
    );
    final reset = useColor ? '\x1B[0m' : '';
    final green = useColor ? greenColor : '';
    final yellow = useColor ? yellowColor : '';
    final red = useColor ? redColor : '';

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
            useColor: useColor,
          ),
        );
      }
      console.write(table);
    }

    console.writeLine('Minimum coverage: $green$minCoverage%$reset');
    if (useColor) console.resetColorAttributes();

    if (fileMinCoverage != null) {
      console.writeLine('Minimum file coverage: $green$fileMinCoverage%$reset');
      if (useColor) console.resetColorAttributes();
    }

    if (result.diffResult != null) {
      final diff = result.diffResult!;
      final diffColor = diff.coverage.getCoverageColorAnsi(
        minCoverage: diffMinCoverage ?? minCoverage,
        useColor: useColor,
      );
      console.writeLine(
        'Diff coverage: $diffColor${diff.coverage}%$reset '
        '(${diff.linesHit}/${diff.linesFound} lines)',
      );
    }

    if (result.baselineCoverage != null) {
      final baseline = result.baselineCoverage!;
      final delta = (currentCoverage - baseline).roundToDoubleWithPrecision(2);
      final deltaPrefix = delta >= 0 ? '+' : '';
      final deltaColor = delta >= 0 ? green : red;

      console.writeLine('Baseline coverage: $yellow$baseline%$reset');
      if (useColor) console.resetColorAttributes();
      console.writeLine(
        'Current coverage: $color$currentCoverage% '
        '($deltaColor$deltaPrefix$delta%)$reset',
      );
    } else {
      console.writeLine('Current coverage: $color$currentCoverage%$reset');
    }
  }

  String _buildMarkdownString(
    CoverageResult result, {
    required double minCoverage,
    required bool displayFiles,
    required bool showUncovered,
    required bool failuresOnly,
    double? fileMinCoverage,
    double? diffMinCoverage,
  }) {
    final currentCoverage = result.coverage;
    final emoji = currentCoverage.getCoverageEmoji(minCoverage: minCoverage);
    final progressBar = currentCoverage.getProgressBar(
      minCoverage: minCoverage,
    );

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
    if (result.diffResult != null) {
      final diff = result.diffResult!;
      buffer.writeln(
        '- **Diff Coverage:** ${diff.coverage}% '
        '(${diff.linesHit}/${diff.linesFound} lines)',
      );
      if (diffMinCoverage != null) {
        buffer.writeln('- **Minimum Diff Required:** $diffMinCoverage%');
      }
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

    return buffer.toString();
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
      ..insertColumn(header: 'Found Lines', alignment: .center)
      ..insertColumn(header: 'Hit Lines', alignment: .center)
      ..insertColumn(header: 'Coverage', alignment: .center);

    if (showUncovered) {
      table.insertColumn(header: 'Uncovered Lines', alignment: .center);
    }

    return table..borderColor = .black;
  }

  String? _getExplicitOption(String name) {
    final local = argResults;
    if (local != null && local.wasParsed(name)) {
      return local.option(name);
    }
    final global = globalResults;
    if (global != null && global.wasParsed(name)) {
      return global.option(name);
    }
    return null;
  }

  bool? _getExplicitFlag(String name) {
    final local = argResults;
    if (local != null && local.wasParsed(name)) {
      return local.flag(name);
    }
    final global = globalResults;
    if (global != null && global.wasParsed(name)) {
      return global.flag(name);
    }
    return null;
  }

  String? _resolveOption(String name, String? configDefault) {
    return _getExplicitOption(name) ?? configDefault;
  }

  bool? _resolveFlag(String name, bool? configDefault) {
    return _getExplicitFlag(name) ?? configDefault;
  }

  String? _getOption(String name) {
    return _getExplicitOption(name) ??
        globalResults?.option(name) ??
        argResults?.option(name);
  }

  bool? _getFlag(String name) {
    return _getExplicitFlag(name) ??
        ((argResults?.wasParsed(name) ?? false)
            ? argResults?.flag(name)
            : null) ??
        ((globalResults?.wasParsed(name) ?? false)
            ? globalResults?.flag(name)
            : null);
  }

  double getMinCoverageArgument({double? configDefault}) {
    final minCoverageArg = _getExplicitOption(minCoverageArgumentName);

    if (minCoverageArg == null || minCoverageArg.isEmpty) {
      return configDefault ?? defaultMinCoverage;
    }

    return _parsePercentage(minCoverageArg, minCoverageArgumentName);
  }

  String getPathArgument() {
    return _getOption(filePathArgumentName) ?? defaultFilePath;
  }

  bool getDisplayFilesArgument() {
    return _getFlag(displayFilesArgumentName) ?? defaultDisplayFiles;
  }

  List<String> getExcludePathsArgument({List<String>? configDefault}) {
    final explicit = _getExplicitOption(excludePathsArgumentName);
    if (explicit == null) {
      return configDefault ?? [];
    }
    if (explicit.isEmpty) {
      return [];
    }
    return explicit.split(',').map((e) => e.trim()).toList();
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

  double? getFileMinCoverageArgument({double? configDefault}) {
    final fileMinCoverageArg = _getExplicitOption(fileMinCoverageArgumentName);

    if (fileMinCoverageArg == null || fileMinCoverageArg.isEmpty) {
      return configDefault;
    }

    return _parsePercentage(fileMinCoverageArg, fileMinCoverageArgumentName);
  }

  double? getDiffMinCoverageArgument({double? configDefault}) {
    final diffMinCoverageArg = _getExplicitOption(diffMinCoverageArgumentName);

    if (diffMinCoverageArg == null || diffMinCoverageArg.isEmpty) {
      return configDefault;
    }

    return _parsePercentage(diffMinCoverageArg, diffMinCoverageArgumentName);
  }

  double _parsePercentage(String rawValue, String flagName) {
    final value = double.tryParse(rawValue);
    if (value == null || value.isNaN || value < 0 || value > 100) {
      throw UsageException(
        'Invalid value for --$flagName. '
            'Expected a number between 0 and 100.',
        '--$flagName $rawValue',
      );
    }
    return value;
  }
}
