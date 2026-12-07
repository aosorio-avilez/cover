import 'dart:io';

import 'package:cover/src/extensions/string_extension.dart';

class BadgeService {
  const BadgeService();

  String generateSvg({
    required double coverage,
    double minCoverage = 100.0,
    String label = 'coverage',
  }) {
    final safeLabel = _escapeXml(label.sanitize());
    final valueText =
        '${coverage.toStringAsFixed(coverage.truncateToDouble() == coverage ? 0 : 1)}%';
    final color = _pickColor(coverage, minCoverage);

    final labelWidth = (safeLabel.length * 6.5 + 14).round();
    final valueWidth = (valueText.length * 7.0 + 14).round();
    final totalWidth = labelWidth + valueWidth;
    final labelX = (labelWidth / 2).round();
    final valueX = labelWidth + (valueWidth / 2).round();

    return '''
<svg xmlns="http://www.w3.org/2000/svg" width="$totalWidth" height="20" role="img" aria-label="$safeLabel: $valueText">
  <title>$safeLabel: $valueText</title>
  <linearGradient id="s" x2="0" y2="100%">
    <stop offset="0" stop-color="#bbb" stop-opacity=".1"/>
    <stop offset="1" stop-opacity=".1"/>
  </linearGradient>
  <clipPath id="r">
    <rect width="$totalWidth" height="20" rx="3" fill="#fff"/>
  </clipPath>
  <g clip-path="url(#r)">
    <rect width="$labelWidth" height="20" fill="#555"/>
    <rect x="$labelWidth" width="$valueWidth" height="20" fill="$color"/>
    <rect width="$totalWidth" height="20" fill="url(#s)"/>
  </g>
  <g fill="#fff" text-anchor="middle" font-family="Verdana,Geneva,DejaVu Sans,sans-serif" text-rendering="geometricPrecision" font-size="11">
    <text x="$labelX" y="14">$safeLabel</text>
    <text x="$valueX" y="14">$valueText</text>
  </g>
</svg>
''';
  }

  Future<void> writeBadgeFile({
    required String outputPath,
    required double coverage,
    double minCoverage = 100.0,
  }) async {
    final file = File(outputPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      generateSvg(coverage: coverage, minCoverage: minCoverage),
    );
  }

  String _pickColor(double coverage, double minCoverage) {
    if (coverage >= minCoverage) return '#2ea44f';
    if (coverage >= minCoverage * 0.8) return '#dfb317';
    return '#e05d44';
  }

  String _escapeXml(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }
}
