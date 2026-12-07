import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:cli_completion/cli_completion.dart';
import 'package:cover/src/commands/check_coverage_command.dart';
import 'package:cover/src/commands/init_command.dart';
import 'package:cover/src/extensions/string_extension.dart';
import 'package:cover/src/models/exit_code.dart';
import 'package:cover/src/services/badge_service.dart';
import 'package:cover/src/services/config_service.dart';
import 'package:cover/src/services/coverage_service.dart';
import 'package:cover/src/version.dart';
import 'package:dart_console/dart_console.dart';
import 'package:lcov_parser/lcov_parser.dart';

const executableName = 'cover';
const description = 'The easy way to check code coverage';
const versionFlag = 'version';
const versionDescription = 'Print the current version.';
const jsonFlag = 'json';
const jsonDescription = 'Output the result in JSON format.';
const markdownFlag = 'markdown';
const markdownDescription = 'Output the result in Markdown format.';
const githubAnnotationsFlag = 'github-annotations';
const githubAnnotationsDescription =
    'Output the result as GitHub Actions annotations.';
const failuresOnlyArgumentName = 'failures-only';
const defaultFailuresOnly = false;
const failuresOnlyHelp =
    'Filter the report to show only files failing the coverage threshold.';
const fileMinCoverageArgumentName = 'file-min-coverage';
const fileMinCoverageHelp =
    'Enforce a minimum coverage percentage for individual files.';

class CoverCommandRunner extends CompletionCommandRunner<int> {
  CoverCommandRunner({
    Console? console,
    CoverageService? service,
    ConfigService? configService,
    BadgeService? badgeService,
    Map<String, String>? environment,
    Directory? currentDirectory,
  }) : _console = console ?? Console(),
       super(executableName, description) {
    final coverageService =
        service ?? CoverageService(currentDirectory: currentDirectory);
    final resolvedConfigService =
        configService ?? ConfigService(currentDirectory: currentDirectory);
    final resolvedBadgeService = badgeService ?? const BadgeService();

    argParser
      ..addFlag(
        versionFlag,
        abbr: 'v',
        negatable: false,
        help: versionDescription,
      )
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
        githubAnnotationsFlag,
        abbr: 'g',
        negatable: false,
        help: githubAnnotationsDescription,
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
      )
      ..addOption(
        configArgumentName,
        help: configHelp,
      )
      ..addOption(
        diffArgumentName,
        help: diffHelp,
      )
      ..addOption(
        diffMinCoverageArgumentName,
        help: diffMinCoverageHelp,
      )
      ..addFlag(
        changedOnlyArgumentName,
        negatable: false,
        help: changedOnlyHelp,
      )
      ..addOption(
        outputLcovArgumentName,
        abbr: 'l',
        help: outputLcovHelp,
      )
      ..addOption(
        reportFileArgumentName,
        abbr: 'o',
        help: reportFileHelp,
      )
      ..addOption(
        badgeArgumentName,
        help: badgeHelp,
      )
      ..addFlag(
        colorArgumentName,
        defaultsTo: true,
        help: colorHelp,
      )
      ..addFlag(
        verboseArgumentName,
        negatable: false,
        help: verboseHelp,
      )
      ..addFlag(
        allowExternalPathsArgumentName,
        negatable: false,
        help: allowExternalPathsHelp,
      );

    addCommand(
      CheckCoverageCommand(
        _console,
        service: coverageService,
        configService: resolvedConfigService,
        badgeService: resolvedBadgeService,
        environment: environment,
      ),
    );
    addCommand(InitCommand(_console, currentDirectory: currentDirectory));
  }

  final Console _console;

  @override
  Future<int?> run(Iterable<String> args) async {
    var isJson = args.contains('--$jsonFlag') || args.contains('-j');
    final isVerbose = args.contains('--$verboseArgumentName');

    try {
      final topLevelResults = parse(args);
      isJson = topLevelResults.flag(jsonFlag);
      final exitCode = await runCommand(topLevelResults);
      if (exitCode == null) {
        final isHelpOrCompletion =
            topLevelResults.wasParsed('help') ||
            topLevelResults.command?.name == 'help' ||
            topLevelResults.command?.name == 'completion' ||
            (topLevelResults.command?.wasParsed('help') ?? false);

        if (isHelpOrCompletion) {
          return ExitCode.success.code;
        }

        printError('Missing subcommand.', isJson: isJson);
        return ExitCode.usage.code;
      }
      return exitCode;
    } on UsageException catch (e) {
      printError(e.message, isJson: isJson);
      return ExitCode.usage.code;
    } on FormatException catch (e) {
      printError(e.message, isJson: isJson);
      return ExitCode.usage.code;
    } on PathNotFoundException catch (e) {
      final pathSuffix = (e.path != null && e.path!.isNotEmpty)
          ? ': ${e.path}'
          : '';
      printError(
        '${e.osError?.message ?? e.message}$pathSuffix',
        isJson: isJson,
        code: .osFile,
      );
      return ExitCode.osFile.code;
    } on FileSystemException catch (e) {
      printError(
        e.message,
        isJson: isJson,
        code: .osFile,
      );
      return ExitCode.osFile.code;
    } on FileMustBeProvided catch (e) {
      printError(
        e.errMsg(),
        isJson: isJson,
        code: .osFile,
      );
      return ExitCode.osFile.code;
    } on Object catch (e, stackTrace) {
      final message = 'An unexpected error occurred: $e';
      if (isJson) {
        _console.writeLine(_formatJsonError(message.sanitize(), .software));
      } else {
        _console.writeErrorLine(message.sanitize());
        if (isVerbose) {
          _console.writeErrorLine(stackTrace.toString().sanitize());
        }
      }
      return ExitCode.software.code;
    }
  }

  @override
  Future<int?> runCommand(ArgResults topLevelResults) async {
    if (topLevelResults.flag(versionFlag)) {
      final version = await getVersion();
      _console.writeLine(version);
      return ExitCode.success.code;
    }

    return super.runCommand(topLevelResults);
  }

  void printError(
    String message, {
    bool isJson = false,
    ExitCode code = ExitCode.usage,
  }) {
    final sanitizedMessage = message.sanitize();
    if (isJson) {
      _console.writeLine(_formatJsonError(sanitizedMessage, code));
    } else {
      _console
        ..writeErrorLine(sanitizedMessage)
        ..writeLine()
        ..writeLine(usage);
    }
  }

  String _formatJsonError(String message, ExitCode code) {
    return jsonEncode({
      'error': message,
      'exit_code': code.code,
      'status': code.name,
    });
  }

  Future<String> getVersion() async => packageVersion;
}
