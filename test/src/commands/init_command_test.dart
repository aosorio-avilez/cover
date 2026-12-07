import 'dart:io';

import 'package:cover/src/cover_command_runner.dart';
import 'package:cover/src/models/exit_code.dart';
import 'package:dart_console/dart_console.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

import '../../mocks/console_mock.dart';

void main() {
  late Console console;
  late Directory tempDir;

  setUp(() async {
    console = ConsoleMock();
    tempDir = await Directory.systemTemp.createTemp('cover_init_test');
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test(
    'cover init creates cover.yaml and prevents overwrite without --force',
    () async {
      final runner = CoverCommandRunner(
        console: console,
        currentDirectory: tempDir,
      );

      final exitCode1 = await runner.run(['init']);
      expect(exitCode1, ExitCode.success.code);
      final configFile = File(path.join(tempDir.path, 'cover.yaml'));
      expect(configFile.existsSync(), isTrue);

      final exitCode2 = await runner.run(['init']);
      expect(exitCode2, ExitCode.usage.code);
      verify(
        () => console.writeErrorLine(any(that: contains('already exists'))),
      ).called(1);

      await configFile.writeAsString('custom: true\n');
      final exitCode3 = await runner.run(['init', '--force']);
      expect(exitCode3, ExitCode.success.code);
      expect(await configFile.readAsString(), contains('min_coverage: 80.0'));
    },
  );

  test('cover init handles FileSystemException gracefully', () async {
    final missingDir = Directory(path.join(tempDir.path, 'non_existent_dir'));
    final runner = CoverCommandRunner(
      console: console,
      currentDirectory: missingDir,
    );

    final exitCode = await runner.run(['init']);
    expect(exitCode, ExitCode.osFile.code);
    verify(() => console.writeErrorLine(any())).called(1);
  });
}
