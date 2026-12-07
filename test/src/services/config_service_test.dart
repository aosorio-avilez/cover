import 'dart:io';

import 'package:cover/src/models/cover_config.dart';
import 'package:cover/src/services/config_service.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  late ConfigService service;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cover_config_test');
    service = ConfigService(currentDirectory: tempDir);
  });

  tearDown(() async {
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('ConfigService', () {
    test(
      'returns empty config when neither cover.yaml nor pubspec cover exists',
      () async {
        final config = await service.loadConfig();
        expect(config.path, isNull);
        expect(config.minCoverage, isNull);
      },
    );

    test('loads cover.yaml with all fields', () async {
      await File(path.join(tempDir.path, 'cover.yaml')).writeAsString('''
path: coverage
min_coverage: 85.5
file_min_coverage: 70
baseline: coverage/base.info
exclude_generated: true
excluded_paths:
  - lib/gen/
  - lib/legacy.dart
show_uncovered: true
failures_only: true
display_files: false
diff: origin/main
diff_min_coverage: 90
changed_only: true
output_lcov: coverage/out.info
report_file: coverage/report.md
badge: coverage/badge.svg
color: false
verbose: true
allow_external_paths: true
''');

      final config = await service.loadConfig();
      expect(config.path, 'coverage');
      expect(config.minCoverage, 85.5);
      expect(config.fileMinCoverage, 70.0);
      expect(config.baseline, 'coverage/base.info');
      expect(config.excludeGenerated, isTrue);
      expect(config.excludedPaths, ['lib/gen/', 'lib/legacy.dart']);
      expect(config.showUncovered, isTrue);
      expect(config.failuresOnly, isTrue);
      expect(config.displayFiles, isFalse);
      expect(config.diff, 'origin/main');
      expect(config.diffMinCoverage, 90.0);
      expect(config.changedOnly, isTrue);
      expect(config.outputLcov, 'coverage/out.info');
      expect(config.reportFile, 'coverage/report.md');
      expect(config.badge, 'coverage/badge.svg');
      expect(config.color, isFalse);
      expect(config.verbose, isTrue);
      expect(config.allowExternalPaths, isTrue);
    });

    test(
      'loads cover section from pubspec.yaml when cover.yaml is absent',
      () async {
        await File(path.join(tempDir.path, 'pubspec.yaml')).writeAsString('''
name: demo
cover:
  min_coverage: 92
  excluded_paths: "lib/a.dart, lib/b.dart"
''');

        final config = await service.loadConfig();
        expect(config.minCoverage, 92.0);
        expect(config.excludedPaths, ['lib/a.dart', 'lib/b.dart']);
      },
    );

    test('returns empty config for empty cover.yaml', () async {
      await File(path.join(tempDir.path, 'cover.yaml')).writeAsString('');
      final config = await service.loadConfig();
      expect(config, same(CoverConfig.empty));
    });

    test(
      'loads explicit config path and throws PathNotFoundException if missing',
      () async {
        final customPath = path.join(tempDir.path, 'custom.yaml');
        await File(customPath).writeAsString('min_coverage: 75\n');

        final config = await service.loadConfig(configPath: 'custom.yaml');
        expect(config.minCoverage, 75.0);

        await expectLater(
          service.loadConfig(configPath: 'missing.yaml'),
          throwsA(isA<PathNotFoundException>()),
        );
      },
    );

    test('throws FormatException for invalid YAML types and ranges', () async {
      final file = File(path.join(tempDir.path, 'cover.yaml'));

      await file.writeAsString('- not_a_map\n');
      await expectLater(service.loadConfig(), throwsFormatException);

      await file.writeAsString('path: 123\n');
      await expectLater(service.loadConfig(), throwsFormatException);

      await file.writeAsString('exclude_generated: "yes"\n');
      await expectLater(service.loadConfig(), throwsFormatException);

      await file.writeAsString('min_coverage: 150\n');
      await expectLater(service.loadConfig(), throwsFormatException);

      await file.writeAsString('excluded_paths: 42\n');
      await expectLater(service.loadConfig(), throwsFormatException);

      await file.writeAsString('excluded_paths:\n  - 123\n');
      await expectLater(service.loadConfig(), throwsFormatException);

      await file.writeAsString('excluded_paths: "   "\n');
      final emptyListConfig = await service.loadConfig();
      expect(emptyListConfig.excludedPaths, isEmpty);
    });
  });
}
