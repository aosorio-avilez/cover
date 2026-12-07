import 'dart:io';

import 'package:cover/src/services/git_diff_service.dart';
import 'package:lcov_parser/lcov_parser.dart';
import 'package:lcov_parser/src/models/lines.dart';
import 'package:path/path.dart' as path;
import 'package:test/test.dart';

void main() {
  group('GitDiffService', () {
    test(
      'parses unified diff from .patch file and evaluates diff coverage',
      () async {
        final tempDir = await Directory.systemTemp.createTemp(
          'cover_diff_file',
        );
        try {
          final patchFile = File(path.join(tempDir.path, 'changes.patch'));
          await patchFile.writeAsString('''
diff --git a/lib/a.dart b/lib/a.dart
index 111..222 100644
--- a/lib/a.dart
+++ b/lib/a.dart
@@ -1,0 +2,2 @@
+final a = 1;
+final b = 2;
@@ -10,1 +10,0 @@
-removed
--- a/lib/deleted.dart
+++ /dev/null
@@ -1,2 +0,0 @@
-gone
--- a/lib/c.dart
+++ lib/c.dart
@@ -5 +5 @@
+final c = 3;
''');

          final service = GitDiffService(currentDirectory: tempDir);
          final changedLines = await service.getChangedLines('changes.patch');

          expect(changedLines['lib/a.dart'], {2, 3});
          expect(changedLines['lib/c.dart'], {5});
          expect(changedLines.containsKey('/dev/null'), isFalse);

          final records = [
            Record(
              file: 'lib/a.dart',
              lines: LcovLinesDetails(
                found: 2,
                hit: 1,
                details: [Lines(line: 2, hit: 1), Lines(line: 3, hit: 0)],
              ),
            ),
            Record(
              file: 'lib/c.dart',
              lines: LcovLinesDetails(
                found: 1,
                hit: 1,
                details: [Lines(line: 5, hit: 1)],
              ),
            ),
          ];

          final eval = service.evaluateDiffCoverage(records, changedLines);
          expect(eval.linesFound, 3);
          expect(eval.linesHit, 2);
          expect(eval.coverage, 66.67);
        } finally {
          if (tempDir.existsSync()) await tempDir.delete(recursive: true);
        }
      },
    );

    test(
      'runs git diff via injected ProcessRunner and rejects unsafe refs',
      () async {
        final service = GitDiffService(
          processRunner: (exe, args, {workingDirectory}) async {
            expect(exe, 'git');
            expect(args, [
              'diff',
              '--unified=0',
              '--no-color',
              'origin/main',
              '--',
            ]);
            return ProcessResult(
              0,
              0,
              '+++ b/lib/x.dart\n@@ -0,0 +1 @@\n+x\n',
              '',
            );
          },
        );

        final changed = await service.getChangedLines('origin/main');
        expect(changed['lib/x.dart'], {1});

        await expectLater(service.getChangedLines(''), throwsFormatException);
        await expectLater(
          service.getChangedLines('--output=/tmp/pwn'),
          throwsFormatException,
        );

        final failingService = GitDiffService(
          processRunner: (exe, args, {workingDirectory}) async {
            return ProcessResult(0, 128, '', 'fatal: bad revision');
          },
        );
        await expectLater(
          failingService.getChangedLines('bad-ref'),
          throwsFormatException,
        );
      },
    );

    test(
      'returns 100.0 when changed lines touch no executable instrumented lines',
      () {
        final service = GitDiffService();
        final eval = service.evaluateDiffCoverage(
          [Record(file: 'lib/other.dart')],
          {
            'lib/readme.md': {1, 2},
          },
        );
        expect(eval.linesFound, 0);
        expect(eval.coverage, 100.0);
      },
    );

    test(
      'parses CRLF line endings and exercises default process runner',
      () async {
        final service = GitDiffService();
        final crlfDiff = service.parseUnifiedDiff(
          '+++ b/lib/crlf.dart\r\n@@ -1,0 +5,2 @@\r\n+line5\r\n+line6\r\n',
        );
        expect(crlfDiff['lib/crlf.dart'], {5, 6});

        await expectLater(
          service.getChangedLines('nonexistent_git_ref_010'),
          throwsFormatException,
        );
      },
    );
  });
}
