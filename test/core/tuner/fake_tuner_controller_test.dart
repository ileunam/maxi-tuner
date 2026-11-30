import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/core/tuner/fake_tuner_controller.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';

void main() {
  test('starts with the given state and notifies emitted states', () {
    expect(FakeTunerController().state.value, isA<TunerStarting>());

    final controller = FakeTunerController(
      const TunerPermissionRequired(openSettings: true),
    );
    expect(
      controller.state.value,
      isA<TunerPermissionRequired>().having(
        (s) => s.openSettings,
        'openSettings',
        isTrue,
      ),
    );

    final states = <TunerState>[];
    controller.state.addListener(() => states.add(controller.state.value));
    const listening = TunerListening();
    const error = TunerError(TunerErrorReason.streamFailed);
    controller.emit(listening);
    controller.emit(error);
    expect(states, [same(listening), same(error)]);
  });

  test('records every controller call in order', () async {
    final controller = FakeTunerController();
    await controller.start();
    await controller.retry();
    await controller.openSettings();
    await controller.pause();
    await controller.resume();
    await controller.dispose();
    expect(controller.calls, [
      'start',
      'retry',
      'openSettings',
      'pause',
      'resume',
      'dispose',
    ]);
  });
}
