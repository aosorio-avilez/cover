# Cover CLI Blueprint & Developer Guide

Primary guide for AI agents and developers working on `cover`, a pure Dart CLI code coverage tool used in production pipelines.

## 1. Tech Stack & Environment

- **Language:** Dart (`^3.13.0`, adopting primary constructors, dot shorthands, and null-aware collection elements).
- **SDK Management (FVM vs CI):** Local environments use **FVM** (`fvm dart ...`) when global `dart` is not in `PATH`; CI runs standard `dart` via `setup-dart`.
- **Workspace:** Dart Workspaces (`pubspec.yaml` + `example/`) managed with `melos`.
- **CLI & Core:** `package:args` (`CommandRunner<int>`), `package:cli_completion`, `package:dart_console`, `package:lcov_parser`, `package:pubspec_parse`, `package:path`, `package:yaml`.
- **Quality & Testing:** `very_good_analysis`, `package:test`, `package:mocktail`.

## 2. Project Structure

- **`bin/cover.dart`**: Minimal entrypoint trampoline. Assigns `exitCode` cleanly instead of calling raw `exit()`.
- **`lib/cover.dart`**: Public library exports (`CoverCommandRunner`, `CoverageResult`, `CoverageService`, and additive public models).
- **`lib/src/commands/`**: Subcommands extending `Command<int>` (strictly CLI UX: option parsing, invoking services, formatting output).
- **`lib/src/services/`**: Business logic, parsing, normalization, diffing, config loading, and export formatting.
- **`lib/src/models/`**: Immutable data structures and strict `ExitCode` mappings (`0`, `1`, `64`, `69`, `70`, `72`).
- **`lib/src/extensions/`**: Type extensions (`DoubleExtension`, `RecordExtension`, `StringExtension`).
- **`lib/src/version.dart`**: Static `packageVersion` synchronized with `pubspec.yaml` for AOT/JIT reliability.

## 3. Architecture & Production Stability Contracts

### Thin Command, Fat Service
- Keep `Command.run()` under ~50 lines. Delegate all I/O, parsing, math, and transformations to `lib/src/services/`.
- Register subcommand options on the subcommand's `argParser` as well as `CoverCommandRunner.argParser`, resolving `argResults` first with fallback to `globalResults` so both `cover check -m 80` and `cover -m 80 check` work seamlessly.

### Backward Compatibility & SemVer (Production Invariant)
Multiple production apps and CI pipelines depend on `cover`. Never break existing contracts in Minor (`0.Y.0`) or Patch (`0.9.x`) releases:
1. **Flags & Abbreviations:** Never rename, remove, or change defaults of existing flags (`-p`, `-m`, `-c`, `-u`, `--exclude-generated`, `-e`, `-j`, `-k`, `-g`, `-b`, `-f`, `-d`, `-v`). Never collide with existing short flags (e.g., `-v` is `--version`).
2. **JSON Schema (`--json`):** Never rename or remove existing JSON keys on success or error payloads. New fields must be strictly additive/optional.
3. **Exit Codes:** Preserve `0` (success/help), `1` (coverage threshold failed), `64` (usage/format error), `70` (internal error), `72` (missing file / OS file error).
4. **Public API (`lib/cover.dart`):** Keep existing signatures compatible; new parameters must be optional with defaults. Reserve breaking model changes (such as replacing `lcov_parser`'s `Record`) for `v1.0.0`.
5. **SDK Floor:** Raising `environment.sdk` requires at least a Minor bump (`0.Y.0`), never a Patch (`0.x.y`).

### Security & Stream Hygiene
- **ANSI / Bidi Sanitization:** Always `.sanitize()` file paths, external tool outputs, and exception messages before printing or writing SVG/Markdown/JSON.
- **Path Traversal & Symlinks:** Confine file reads/writes to `_currentDirectory` by default (resolving symlinks across existing ancestor directories when target files do not exist yet), unless explicitly overridden by `--allow-external-paths`.
- **ReDoS Prevention:** Escape all user-supplied path filters with `RegExp.escape()` before compiling patterns.
- **Command Execution:** When invoking external tools (e.g., `git`), always pass an argument list to `Process.run` (never shell interpolation) and reject option-like refs starting with `-`.
- **Stream Separation & Error Sanitization:** Route machine-readable output (`--json`) strictly to `stdout`; route errors and diagnostics to `stderr` (`writeErrorLine`). Never leak raw Dart stack traces unless `--verbose` is explicitly enabled.

## 4. Testing Strategy (Two Layers)

1. **Command & Runner Unit Tests:** Mock `Console` (`test/mocks/console_mock.dart`) and `CoverageService` (`test/mocks/coverage_service_mock.dart`), or read immutable fixtures from `test/stubs/`. Never create persistent files in the workspace.
2. **Service, Security & Process Tests:** Use `Directory.systemTemp.createTemp(...)` with `try/finally` cleanup for filesystem, symlink, and export tests. Verify `packageVersion == pubspec.version` in `test/version_test.dart`.

## 5. Development & Quality Gate Commands

Run locally with `fvm dart` (or `dart` in CI):
- **Format Check:** `fvm dart format --output=none --set-exit-if-changed .`
- **Analyze:** `fvm dart analyze .`
- **Test & Coverage:** `fvm dart test -j 8 --test-randomize-ordering-seed random --coverage=coverage`
- **Dogfooding Check (100%):** `fvm dart bin/cover.dart check --path coverage -u --min-coverage 100`
- **AOT Verification:** `fvm dart compile exe bin/cover.dart -o /tmp/cover_aot && /tmp/cover_aot --version && rm /tmp/cover_aot`

## 6. Git, PR & Release Conventions

- **Conventional Commits:** `feat`, `fix`, `perf`, `docs`, `test`, `refactor`, `chore`.
- **Pull Requests:** Follow `.github/pull_request_template.md`, summarize user impact in plain English inside a raw `markdown` code block, maintain 100% test coverage, and update `CHANGELOG.md`.
- **Release Gate:** Update `pubspec.yaml`, `lib/src/version.dart`, `CHANGELOG.md`, and `README.md`; pass the full quality gate and `fvm dart pub publish --dry-run`.
