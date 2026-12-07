import 'dart:io';

import 'package:cover/src/services/badge_service.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('BadgeService', () {
    test('generates color-coded SVG and escapes XML characters', () {
      const service = BadgeService();

      final greenSvg = service.generateSvg(coverage: 100);
      expect(greenSvg, contains('#2ea44f'));
      expect(greenSvg, contains('100%'));

      final yellowSvg = service.generateSvg(coverage: 85.5);
      expect(yellowSvg, contains('#dfb317'));
      expect(yellowSvg, contains('85.5%'));

      final redSvg = service.generateSvg(
        coverage: 50,
        label: '<script>&"',
      );
      expect(redSvg, contains('#e05d44'));
      expect(redSvg, contains('&lt;script&gt;&amp;&quot;'));
      expect(redSvg, isNot(contains('<script>')));
    });

    test('writes SVG badge file creating parent directories', () async {
      final tempDir = await Directory.systemTemp.createTemp('cover_badge_test');
      try {
        const service = BadgeService();
        final badgePath = path.join(tempDir.path, 'assets', 'badge.svg');
        await service.writeBadgeFile(outputPath: badgePath, coverage: 95);
        expect(File(badgePath).existsSync(), isTrue);
        expect(await File(badgePath).readAsString(), contains('<svg'));
      } finally {
        if (tempDir.existsSync()) await tempDir.delete(recursive: true);
      }
    });
  });
}
