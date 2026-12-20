/// Minimal Win32 Job Object binding for the Windows bash/check runner.
///
/// This is the only file in `slh_adapters` allowed to import `dart:ffi` /
/// `package:ffi`. The surface is intentionally tiny: create a kill-on-close
/// job, assign one process, terminate the job, and close the handle.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// A Win32 Job Object failure with the GetLastError number in the message.
final class Win32JobException implements Exception {
  const Win32JobException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// One kernel job object with `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`.
///
/// Call [close] from a `finally` block. Closing the last handle asks Windows
/// to terminate every process still assigned to the job (KILL_ON_JOB_CLOSE).
final class Win32Job {
  Win32Job._(this._handle);

  final Pointer<Void> _handle;
  bool _closed = false;

  static Win32Job createKillOnClose() {
    final bindings = _bindingsFor();
    final handle = bindings.createJobObject(nullptr, nullptr);
    if (handle == nullptr) {
      throw Win32JobException(
        'CreateJobObject failed (error ${bindings.lastError()}).',
      );
    }
    try {
      final info = calloc<JobObjectExtendedLimitInformation>();
      try {
        final size = sizeOf<JobObjectExtendedLimitInformation>();
        if (size != 144) {
          throw Win32JobException(
            'Unsupported JOBOBJECT layout: size $size (expected 144 on '
            '64-bit Windows).',
          );
        }
        info.ref.basicLimitInformation.limitFlags =
            _jobObjectLimitKillOnJobClose;
        final ok = bindings.setInformationJobObject(
          handle,
          _jobObjectExtendedLimitInformation,
          info.cast<Void>(),
          size,
        );
        if (ok == 0) {
          throw Win32JobException(
            'SetInformationJobObject failed (error ${bindings.lastError()}).',
          );
        }
      } finally {
        calloc.free(info);
      }
    } on Object {
      bindings.closeHandle(handle);
      rethrow;
    }
    return Win32Job._(handle);
  }

  /// Adds [processId] to this job. The caller should start the process in a
  /// gate that spawns no children until [assignProcess] has returned.
  void assignProcess(int processId) {
    _ensureOpen();
    final bindings = _bindingsFor();
    final process = bindings.openProcess(
      _processSetQuota | _processTerminate,
      0,
      processId,
    );
    if (process == nullptr) {
      throw Win32JobException(
        'OpenProcess($processId) failed (error ${bindings.lastError()}).',
      );
    }
    try {
      final ok = bindings.assignProcessToJobObject(_handle, process);
      if (ok == 0) {
        throw Win32JobException(
          'AssignProcessToJobObject($processId) failed '
          '(error ${bindings.lastError()}).',
        );
      }
    } finally {
      bindings.closeHandle(process);
    }
  }

  /// Terminates every process currently in the job. Returns false when the
  /// call fails; callers may then fall back to killing the direct child.
  bool terminate([int exitCode = 1]) {
    if (_closed) return false;
    return _bindingsFor().terminateJobObject(_handle, exitCode) != 0;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _bindingsFor().closeHandle(_handle);
  }

  void _ensureOpen() {
    if (_closed) {
      throw const Win32JobException('Job object is already closed.');
    }
  }
}

const int _processTerminate = 0x0001;
const int _processSetQuota = 0x0100;
const int _jobObjectLimitKillOnJobClose = 0x2000;
const int _jobObjectExtendedLimitInformation = 9;

final class _Kernel32Bindings {
  _Kernel32Bindings(DynamicLibrary library)
    : createJobObject = library
          .lookupFunction<
            Pointer<Void> Function(Pointer<Void>, Pointer<Uint16>),
            Pointer<Void> Function(Pointer<Void>, Pointer<Uint16>)
          >('CreateJobObjectW'),
      setInformationJobObject = library
          .lookupFunction<
            Int32 Function(Pointer<Void>, Int32, Pointer<Void>, Uint32),
            int Function(Pointer<Void>, int, Pointer<Void>, int)
          >('SetInformationJobObject'),
      assignProcessToJobObject = library
          .lookupFunction<
            Int32 Function(Pointer<Void>, Pointer<Void>),
            int Function(Pointer<Void>, Pointer<Void>)
          >('AssignProcessToJobObject'),
      terminateJobObject = library
          .lookupFunction<
            Int32 Function(Pointer<Void>, Uint32),
            int Function(Pointer<Void>, int)
          >('TerminateJobObject'),
      openProcess = library
          .lookupFunction<
            Pointer<Void> Function(Uint32, Int32, Uint32),
            Pointer<Void> Function(int, int, int)
          >('OpenProcess'),
      closeHandle = library
          .lookupFunction<
            Int32 Function(Pointer<Void>),
            int Function(Pointer<Void>)
          >('CloseHandle'),
      getLastError = library.lookupFunction<Uint32 Function(), int Function()>(
        'GetLastError',
      );

  final Pointer<Void> Function(Pointer<Void>, Pointer<Uint16>) createJobObject;
  final int Function(Pointer<Void>, int, Pointer<Void>, int)
  setInformationJobObject;
  final int Function(Pointer<Void>, Pointer<Void>) assignProcessToJobObject;
  final int Function(Pointer<Void>, int) terminateJobObject;
  final Pointer<Void> Function(int, int, int) openProcess;
  final int Function(Pointer<Void>) closeHandle;
  final int Function() getLastError;

  int lastError() => getLastError();
}

_Kernel32Bindings? _cachedBindings;

_Kernel32Bindings _bindingsFor() {
  if (!Platform.isWindows) {
    throw const Win32JobException('Win32Job is only available on Windows.');
  }
  return _cachedBindings ??= _Kernel32Bindings(
    DynamicLibrary.open('kernel32.dll'),
  );
}

// 64-bit Windows layouts. The total size is checked in [Win32Job.createKillOnClose].
final class JobObjectBasicLimitInformation extends Struct {
  @Int64()
  external int perProcessUserTimeLimit;

  @Int64()
  external int perJobUserTimeLimit;

  @Uint32()
  external int limitFlags;

  @Uint64()
  external int minimumWorkingSetSize;

  @Uint64()
  external int maximumWorkingSetSize;

  @Uint32()
  external int activeProcessLimit;

  @Uint64()
  external int affinity;

  @Uint32()
  external int priorityClass;

  @Uint32()
  external int schedulingClass;
}

final class JobObjectIoCounters extends Struct {
  @Uint64()
  external int readOperationCount;

  @Uint64()
  external int writeOperationCount;

  @Uint64()
  external int otherOperationCount;

  @Uint64()
  external int readTransferCount;

  @Uint64()
  external int writeTransferCount;

  @Uint64()
  external int otherTransferCount;
}

final class JobObjectExtendedLimitInformation extends Struct {
  external JobObjectBasicLimitInformation basicLimitInformation;

  external JobObjectIoCounters ioInfo;

  @Uint64()
  external int processMemoryLimit;

  @Uint64()
  external int jobMemoryLimit;

  @Uint64()
  external int peakProcessMemoryUsed;

  @Uint64()
  external int peakJobMemoryUsed;
}
