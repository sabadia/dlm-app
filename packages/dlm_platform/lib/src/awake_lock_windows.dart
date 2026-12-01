import 'dart:ffi';

int Function(int)? _windowsExecutionState;

/// `ES_CONTINUOUS`. Clearing the other flags still needs this one.
const int _esContinuous = 0x80000000;

/// `ES_SYSTEM_REQUIRED`: the system stays awake. The display may sleep.
const int _esSystemRequired = 0x00000001;

/// Asks Windows to stay awake (or not) through `SetThreadExecutionState`.
void keepWindowsAwake(bool awake) {
  final set = _windowsExecutionState ??= DynamicLibrary.open('kernel32.dll')
      .lookupFunction<Uint32 Function(Uint32), int Function(int)>(
        'SetThreadExecutionState',
      );
  set(awake ? _esContinuous | _esSystemRequired : _esContinuous);
}
