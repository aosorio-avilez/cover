import 'dart:io';

import 'package:cover/src/models/cover_config.dart';
import 'package:path/path.dart' as path;
import 'package:yaml/yaml.dart';

class ConfigService {
  ConfigService({Directory? currentDirectory})
    : _currentDirectory = currentDirectory ?? Directory.current;

  final Directory _currentDirectory;

  Future<CoverConfig> loadConfig({String? configPath}) async {
    if (configPath != null && configPath.isNotEmpty) {
      final resolved = path.isAbsolute(configPath)
          ? configPath
          : path.join(_currentDirectory.path, configPath);
      final file = File(resolved);
      if (!file.existsSync()) {
        throw PathNotFoundException(
          resolved,
          const OSError('Configuration file not found', 2),
        );
      }
      final content = await file.readAsString();
      return _parseYamlMap(loadYaml(content), source: configPath);
    }

    final coverYaml = File(path.join(_currentDirectory.path, 'cover.yaml'));
    if (coverYaml.existsSync()) {
      final content = await coverYaml.readAsString();
      return _parseYamlMap(loadYaml(content), source: 'cover.yaml');
    }

    final pubspecYaml = File(path.join(_currentDirectory.path, 'pubspec.yaml'));
    if (pubspecYaml.existsSync()) {
      final content = await pubspecYaml.readAsString();
      final doc = loadYaml(content);
      if (doc is YamlMap && doc.containsKey('cover')) {
        return _parseYamlMap(doc['cover'], source: 'pubspec.yaml (cover:)');
      }
    }

    return CoverConfig.empty;
  }

  CoverConfig _parseYamlMap(Object? node, {required String source}) {
    if (node == null) return CoverConfig.empty;
    if (node is! YamlMap) {
      throw FormatException(
        'Invalid configuration format in $source: expected a YAML map.',
      );
    }

    return CoverConfig(
      path: _readString(node, 'path', source),
      minCoverage: _readPercentage(node, 'min_coverage', source),
      fileMinCoverage: _readPercentage(node, 'file_min_coverage', source),
      baseline: _readString(node, 'baseline', source),
      excludeGenerated: _readBool(node, 'exclude_generated', source),
      excludedPaths: _readStringList(node, 'excluded_paths', source),
      showUncovered: _readBool(node, 'show_uncovered', source),
      failuresOnly: _readBool(node, 'failures_only', source),
      displayFiles: _readBool(node, 'display_files', source),
      diff: _readString(node, 'diff', source),
      diffMinCoverage: _readPercentage(node, 'diff_min_coverage', source),
      changedOnly: _readBool(node, 'changed_only', source),
      outputLcov: _readString(node, 'output_lcov', source),
      reportFile: _readString(node, 'report_file', source),
      badge: _readString(node, 'badge', source),
      color: _readBool(node, 'color', source),
      verbose: _readBool(node, 'verbose', source),
      allowExternalPaths: _readBool(node, 'allow_external_paths', source),
    );
  }

  String? _readString(YamlMap map, String key, String source) {
    if (!map.containsKey(key) || map[key] == null) return null;
    final value = map[key];
    if (value is! String) {
      throw FormatException('Invalid "$key" in $source: expected a string.');
    }
    return value;
  }

  bool? _readBool(YamlMap map, String key, String source) {
    if (!map.containsKey(key) || map[key] == null) return null;
    final value = map[key];
    if (value is! bool) {
      throw FormatException('Invalid "$key" in $source: expected a boolean.');
    }
    return value;
  }

  double? _readPercentage(YamlMap map, String key, String source) {
    if (!map.containsKey(key) || map[key] == null) return null;
    final value = map[key];
    if (value is! num || value.isNaN || value < 0 || value > 100) {
      throw FormatException(
        'Invalid "$key" in $source: expected a number between 0 and 100.',
      );
    }
    return value.toDouble();
  }

  List<String>? _readStringList(YamlMap map, String key, String source) {
    if (!map.containsKey(key) || map[key] == null) return null;
    final value = map[key];
    if (value is String) {
      if (value.trim().isEmpty) return [];
      return value
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is YamlList) {
      final result = <String>[];
      for (final item in value) {
        if (item is! String) {
          throw FormatException(
            'Invalid "$key" in $source: expected a list of strings.',
          );
        }
        final trimmed = item.trim();
        if (trimmed.isNotEmpty) result.add(trimmed);
      }
      return result;
    }
    throw FormatException(
      'Invalid "$key" in $source: expected a list of strings.',
    );
  }
}
