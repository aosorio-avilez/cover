import 'dart:io';

import 'package:lcov_parser/lcov_parser.dart';

class LcovExportService {
  const LcovExportService();

  String formatRecords(List<Record> records) {
    final buffer = StringBuffer();

    for (final record in records) {
      final file = record.file;
      if (file == null || file.isEmpty) continue;

      final details = record.lines?.details ?? const [];
      var hitCount = 0;
      buffer.writeln('SF:$file');
      for (final detail in details) {
        final line = detail.line;
        if (line == null) continue;
        final hit = detail.hit ?? 0;
        if (hit > 0) hitCount++;
        buffer.writeln('DA:$line,$hit');
      }
      final found = record.lines?.found ?? details.length;
      final hit = record.lines?.hit ?? hitCount;
      buffer
        ..writeln('LF:$found')
        ..writeln('LH:$hit')
        ..writeln('end_of_record');
    }

    return buffer.toString();
  }

  Future<void> writeLcovFile(String outputPath, List<Record> records) async {
    final file = File(outputPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(formatRecords(records));
  }
}
