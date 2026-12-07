import 'dart:convert';
import 'dart:io';

import 'package:cover/src/cover_command_runner.dart';
import 'package:cover/src/models/exit_code.dart';
import 'package:dart_console/dart_console.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

import '../../mocks/console_mock.dart';
import '../../mocks/coverage_service_mock.dart';

void main() {
  late Console console;
  late Directory tempDir;

  setUpAll(() {
    registerFallbackValue(TextAlignment.left);
  });

  setUp(() async {
    console = ConsoleMock();
    tempDir = await Directory.systemTemp.createTemp('cover_v010_features');
    await File(path.join(tempDir.path, 'lcov.info')).writeAsString('''
TN:
SF:lib/a.dart
DA:1,1
DA:2,0
LF:2
LH:1
end_of_record
TN:
SF:lib/b.dart
DA:1,1
DA:2,1
LF:2
LH:2
end_of_record
''');
    await File(path.join(tempDir.path, 'diff.patch')).writeAsString('''
--- a/lib/a.dart
+++ b/lib/a.dart
@@ -1,0 +1,2 @@
+line1
+line2
''');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('cover.yaml provides defaults and CLI flags override them', () async {
    await File(path.join(tempDir.path, 'cover.yaml')).writeAsString('''
path: lcov.info
min_coverage: 70
display_files: false
''');

    final runner = CoverCommandRunner(
      console: console,
      currentDirectory: tempDir,
    );

    final passCode = await runner.run(['check']);
    expect(passCode, ExitCode.success.code);
    verifyNever(() => console.write(any()));

    final failCode = await runner.run(['check', '--min-coverage', '90']);
    expect(failCode, ExitCode.fail.code);
  });

  test('supports --diff, --diff-min-coverage, --changed-only across JSON, Markdown, and Terminal', () async {
    final runner = CoverCommandRunner(
      console: console,
      currentDirectory: tempDir,
    );

    final jsonFail = await runner.run([
      'check',
      '--path',
      'lcov.info',
      '--min-coverage',
      '50',
      '--diff',
      'diff.patch',
      '--diff-min-coverage',
      '80',
      '--changed-only',
      '--json',
    ]);
    expect(jsonFail, ExitCode.fail.code);

    final capturedJson =
        verify(() => console.writeLine(captureAny(), any())).captured.first
            as String;
    final decoded = jsonDecode(capturedJson) as Map<String, dynamic>;
    expect(decoded['diff_coverage'], 50.0);
    expect(decoded['diff_min_coverage'], 80.0);
    expect(decoded['changed_only'], isTrue);
    expect(decoded['passed'], isFalse);
    expect(decoded['files_count'], 1);

    final mdCode = await runner.run([
      'check',
      '--path',
      'lcov.info',
      '--min-coverage',
      '50',
      '--diff',
      'diff.patch',
      '--diff-min-coverage',
      '50',
      '--markdown',
    ]);
    expect(mdCode, ExitCode.success.code);
    final capturedMd =
        verify(() => console.write(captureAny())).captured.first as String;
    expect(capturedMd, contains('**Diff Coverage:** 50.0% (1/2 lines)'));
    expect(capturedMd, contains('**Minimum Diff Required:** 50.0%'));

    final termCode = await runner.run([
      'check',
      '--path',
      'lcov.info',
      '--min-coverage',
      '50',
      '--diff',
      'diff.patch',
      '--no-display-files',
      '--no-color',
    ]);
    expect(termCode, ExitCode.success.code);
    verify(
      () => console.writeLine(
        any(that: contains('Diff coverage: 50.0% (1/2 lines)')),
      ),
    ).called(1);
  });

  test('writes --output-lcov, --report-file, --badge, respects NO_COLOR and --verbose', () async {
    final runner = CoverCommandRunner(
      console: console,
      currentDirectory: tempDir,
      environment: const {'NO_COLOR': '1'},
    );

    final exitCode = await runner.run([
      'check',
      '--path',
      'lcov.info',
      '--min-coverage',
      '50',
      '--no-display-files',
      '--output-lcov',
      'out/merged.info',
      '--report-file',
      'out/summary.md',
      '--badge',
      'out/badge.svg',
      '--verbose',
    ]);

    expect(exitCode, ExitCode.success.code);
    expect(
      File(path.join(tempDir.path, 'out/merged.info')).existsSync(),
      isTrue,
    );
    expect(
      await File(path.join(tempDir.path, 'out/summary.md')).readAsString(),
      contains('# 🟢 Coverage Report'),
    );
    expect(
      await File(path.join(tempDir.path, 'out/badge.svg')).readAsString(),
      contains('<svg'),
    );
    verifyNever(() => console.resetColorAttributes());
    verify(
      () => console.writeErrorLine(
        any(that: contains('[cover] Checking coverage')),
      ),
    ).called(1);
  });

  test('--report-file writes JSON when --json is enabled and --allow-external-paths permits outside files', () async {
    final outsideDir = await Directory.systemTemp.createTemp('cover_outside');
    try {
      final outsideFile = File(path.join(outsideDir.path, 'ext.info'));
      await outsideFile.writeAsString(
        'SF:lib/ext.dart\nDA:1,1\nLF:1\nLH:1\nend_of_record\n',
      );

      final runner = CoverCommandRunner(
        console: console,
        currentDirectory: tempDir,
      );

      final code = await runner.run([
        'check',
        '--path',
        outsideFile.path,
        '--allow-external-paths',
        '--json',
        '--report-file',
        'out/report.json',
      ]);

      expect(code, ExitCode.success.code);
      final reportJson = jsonDecode(
        await File(path.join(tempDir.path, 'out/report.json')).readAsString(),
      ) as Map<String, dynamic>;
      expect(reportJson['coverage'], 100.0);
    } finally {
      if (outsideDir.existsSync()) await outsideDir.delete(recursive: true);
    }
  });

  test('validates --diff-min-coverage range and --verbose stack trace on unexpected error', () async {
    final runner = CoverCommandRunner(
      console: console,
      currentDirectory: tempDir,
    );

    final invalidDiffMin = await runner.run([
      'check',
      '--diff-min-coverage',
      '105',
    ]);
    expect(invalidDiffMin, ExitCode.usage.code);

    final emptyExcludeExit = await runner.run([
      'check',
      '--path',
      'lcov.info',
      '--excluded-paths',
      '',
      '--min-coverage',
      '0',
      '--no-display-files',
    ]);
    expect(emptyExcludeExit, ExitCode.success.code);

    final mockService = CoverageServiceMock();
    when(
      () => mockService.checkCoverage(
        filePath: any(named: 'filePath'),
        minCoverage: any(named: 'minCoverage'),
        excludePaths: any(named: 'excludePaths'),
        excludeGenerated: any(named: 'excludeGenerated'),
        baselinePath: any(named: 'baselinePath'),
        allowExternalPaths: any(named: 'allowExternalPaths'),
      ),
    ).thenThrow(StateError('boom'));

    final crashingRunner = CoverCommandRunner(
      console: console,
      service: mockService,
      currentDirectory: tempDir,
    );
    final crashCode = await crashingRunner.run(['check', '--verbose']);
    expect(crashCode, ExitCode.software.code);
    verify(() => console.writeErrorLine(any())).called(greaterThanOrEqualTo(2));
  });
}
