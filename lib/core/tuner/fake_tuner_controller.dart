import 'package:flutter/foundation.dart';

import 'tuner_contract.dart';

/// Controller without a microphone, for UI previews and tests.
///
/// Calls are only recorded. Use [emit] to change the state.
class FakeTunerController implements TunerController {
  FakeTunerController([TunerState initial = const TunerStarting()])
    : _state = ValueNotifier(initial);

  final ValueNotifier<TunerState> _state;

  /// Method names in call order, such as `['start', 'retry']`.
  final List<String> calls = [];

  void emit(TunerState state) => _state.value = state;

  @override
  ValueListenable<TunerState> get state => _state;

  @override
  Future<void> start() async => calls.add('start');

  @override
  Future<void> retry() async => calls.add('retry');

  @override
  Future<void> openSettings() async => calls.add('openSettings');

  @override
  Future<void> pause() async => calls.add('pause');

  @override
  Future<void> resume() async => calls.add('resume');

  @override
  Future<void> dispose() async => calls.add('dispose');
}
