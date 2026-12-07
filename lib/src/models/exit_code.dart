enum const ExitCode({required final int code, required final String message}) {
  success(code: 0, message: 'success'),
  fail(code: 1, message: 'fail'),
  usage(code: 64, message: 'usage'),
  unavailable(code: 69, message: 'unavailable'),
  software(code: 70, message: 'software'),
  osFile(code: 72, message: 'osFile');
}
