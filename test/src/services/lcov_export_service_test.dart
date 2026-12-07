import 'dart:io';

import 'package:cover/src/services/coverage_service.dart';
import 'package:cover/src/services/lcov_export_service.dart';
import 'package:lcov_parser/lcov_parser.dart';
import 'package:lcov_parser/src/models/lines.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  test('LcovExportService formats and writes valid LCOV round-trippable by CoverageService', () async {
    final tempDir = await Directory.systemTemp.createTemp('cover_lcov_export');
    try {
      const exportService = LcovExportService();
      final outputPath = path.join(tempDir.path, 'out', 'lcov.info');

      final records = [
        Record(
          file: 'lib/app.dart',
          lines: LcovLinesDetails(
            found: 2,
            hit: 1,
            details: [Lines(line: 1, hit: 2), Lines(line: 2, hit: 0)],
          ),
        ),
        Record(),
      ];

      await exportService.writeLcovFile(outputPath, records);
      final content = await File(outputPath).readAsString();
      expect(content, contains('SF:lib/app.dart'));
      expect(content, contains('DA:1,2'));
      expect(content, contains('LF:2'));
      expect(content, contains('LH:1'));
      expect(content, contains('end_of_record'));

      final covService = CoverageService(currentDirectory: tempDir);
      final reParsed = await covService.checkCoverage(
        filePath: 'out/lcov.info',
      );
      expect(reParsed.coverage, 50.0);
      expect(reParsed.files.single.file, 'lib/app.dart');
    } finally {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    }
  });
}
