import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maxi_tuner/app.dart';
import 'package:maxi_tuner/core/tuner/fake_tuner_controller.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';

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
      buildHome: (controller) => PlaceholderScreen(controller: controller),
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

  group('placeholder', () {
    late FakeTunerController controller;

    Future<void> show(WidgetTester tester, TunerState state) async {
      controller = FakeTunerController();
      await tester.pumpWidget(
        MaxiTunerApp(
          key: UniqueKey(),
          createController: () => controller,
          buildHome: (c) => PlaceholderScreen(controller: c),
        ),
      );
      expect(find.text('Iniciando…'), findsOneWidget);
      controller.calls.clear();
      controller.emit(state);
      await tester.pump();
    }

    testWidgets('shows the note and cents', (tester) async {
      await show(
        tester,
        const TunerListening(
          reading: TunerReading(
            frequencyHz: 108.49,
            midiNote: 45,
            cents: -23.9,
            confidence: 0.9,
            timestamp: Duration.zero,
          ),
        ),
      );
      expect(find.text('A2'), findsOneWidget);
      expect(find.text('-24 cents'), findsOneWidget);
    });

    testWidgets('asks for a note when there is no reading', (tester) async {
      await show(tester, const TunerListening());
      expect(find.text('Toca una cuerda'), findsOneWidget);
    });

    for (final (state, label, call) in [
      (
        const TunerPermissionRequired(openSettings: false),
        'Permitir micrófono',
        'retry',
      ),
      (
        const TunerPermissionRequired(openSettings: true),
        'Abrir Ajustes',
        'openSettings',
      ),
      (const TunerInterrupted(), 'Reintentar', 'retry'),
      for (final reason in TunerErrorReason.values)
        (TunerError(reason), 'Reintentar', 'retry'),
    ]) {
      final detail = state is TunerError ? ' (${state.reason.name})' : '';
      testWidgets('${state.runtimeType}$detail offers "$label"', (
        tester,
      ) async {
        await show(tester, state);
        await tester.tap(find.text(label));
        expect(controller.calls, [call]);
      });
    }
  });
}
