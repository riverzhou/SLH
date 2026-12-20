import 'dart:io';

import 'package:slh_adapters/src/platform/win32_job.dart';
import 'package:test/test.dart';

void main() {
  test(
    'Win32Job creates a kill-on-close job, rejects bad handles and closes',
    () {
      if (!Platform.isWindows) return;
      final job = Win32Job.createKillOnClose();
      try {
        expect(() => job.assignProcess(0), throwsA(isA<Win32JobException>()));
        expect(job.terminate(), isTrue);
      } finally {
        job.close();
      }
      expect(
        () => job.assignProcess(1),
        throwsA(
          isA<Win32JobException>().having(
            (error) => error.message,
            'message',
            contains('already closed'),
          ),
        ),
      );
    },
  );
}
