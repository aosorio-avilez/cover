---
name: cli-feature-builder
description: >-
  Use this skill when adding a new CLI flag, subcommand, config option, or
  output format to cover while preserving production backward compatibility.
---

# CLI Feature Builder (`cover`)

Standard playbook for implementing backward-compatible features across `cover`.

## Steps

1. **Check Compatibility & Flag Collisions:**
   - Verify the new flag name and abbreviation do not collide with existing flags (`-h`, `-v`, `-j`, `-k`, `-g`, `-d`, `-p`, `-m`, `-e`, `-u`, `-b`, `-f`, `-c`, `-l`, `-o`).
   - Ensure the feature is opt-in so existing invocations behave identically.
2. **Design Service First (`lib/src/services/` & `lib/src/models/`):**
   - Implement core logic in a dedicated or existing service with injectable dependencies (`Directory`, `ProcessRunner`, etc.) for deterministic unit testing.
   - Add any new model fields or `toJson()` properties additively.
3. **Wire CLI Options (`CoverCommandRunner` & Subcommand):**
   - Register the option/flag in both `CoverCommandRunner.argParser` (if global-compatible) and the subcommand's `argParser`.
   - Support configuration file fallback (`CoverConfig` / `ConfigService`) with precedence: `CLI Flag (wasParsed) > Config File > Defaults`.
4. **Maintain Output Format Consistency:**
   - Ensure Terminal Table, Markdown (`--markdown`), JSON (`--json`), and GitHub Annotations (`--github-annotations`) handle the new feature cleanly and sanitize all dynamic strings with `.sanitize()`.
   - Respect `--no-color` and `NO_COLOR`.
5. **Write Tests & Verify 100% Coverage:**
   - Add unit tests in `test/src/` using `ConsoleMock`, `test/stubs/`, or `Directory.systemTemp` with `finally` cleanup.
   - Run `fvm dart analyze .`, `fvm dart test -j 8 --coverage=coverage`, and `fvm dart bin/cover.dart check --path coverage -u --min-coverage 100`.
