import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/app.dart';
import 'package:maxi_tuner/core/tuner/fake_tuner_controller.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';
import 'package:maxi_tuner/ui/tuner_screen.dart';

void main() {
  testWidgets('creates one controller and forwards the lifecycle', (
    tester,
  ) async {
    final controllers = <FakeTunerController>[];
    Widget app() => MaxiTunerApp(
      createController: () {
        controllers.add(FakeTunerController());
        return controllers.last;
      },
      buildHome: (controller) => TunerScreen(controller: controller),
    );
    void lifecycle(List<AppLifecycleState> states) =>
        states.forEach(tester.binding.handleAppLifecycleStateChanged);

    lifecycle([AppLifecycleState.resumed]);
    await tester.pumpWidget(app());
    await tester.pumpWidget(app());
    final calls = controllers.single.calls;
    expect(calls, ['start']);

    lifecycle([AppLifecycleState.inactive]);
    expect(calls, ['start']);

    lifecycle([
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(calls.first, 'start');
    expect(calls.last, 'resume');
    final middle = calls.sublist(1, calls.length - 1);
    expect(middle, isNotEmpty);
    expect(middle, everyElement('pause'));

    calls.clear();
    await tester.pumpWidget(const SizedBox());
    expect(calls, ['dispose']);
    lifecycle([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(calls, ['dispose']);
  });

  testWidgets('the tuner screen shows every state without errors', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 760)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final controller = FakeTunerController();
    await tester.pumpWidget(
      MaxiTunerApp(
        createController: () => controller,
        buildHome: (c) => TunerScreen(controller: c),
      ),
    );

    final states = <TunerState>[
      const TunerStarting(),
      const TunerPermissionRequired(openSettings: false),
      const TunerPermissionRequired(openSettings: true),
      const TunerListening(),
      for (final cents in [-60.0, 0.0, 60.0])
        TunerListening(
          reading: TunerReading(
            frequencyHz: 110,
            midiNote: 45,
            cents: cents,
            confidence: 0.9,
            timestamp: Duration.zero,
          ),
          levelDbfs: -20,
        ),
      const TunerInterrupted(),
      for (final reason in TunerErrorReason.values) TunerError(reason),
    ];
    for (final state in states) {
      controller.emit(state);
      // Not pumpAndSettle: Maxi keeps wagging while the note is in tune.
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: '$state');
    }
  });
}
