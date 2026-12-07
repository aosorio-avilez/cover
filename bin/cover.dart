import 'dart:io';

import 'package:cover/src/cover_command_runner.dart';
import 'package:cover/src/models/exit_code.dart';

Future<void> main(List<String> args) async {
  final status = await CoverCommandRunner().run(args);
  exitCode = status ?? ExitCode.success.code;
}
