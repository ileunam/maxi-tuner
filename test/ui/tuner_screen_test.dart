import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maxi_tuner/core/tuner/fake_tuner_controller.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';
import 'package:maxi_tuner/ui/maxi/maxi_companion.dart';
import 'package:maxi_tuner/ui/maxi/maxi_pose.dart';
import 'package:maxi_tuner/ui/note_label.dart';
import 'package:maxi_tuner/ui/notice_panel.dart';
import 'package:maxi_tuner/ui/tuner_dial.dart';
import 'package:maxi_tuner/ui/tuner_screen.dart';

import 'tuner_states.dart';

Future<void> show(
  WidgetTester tester,
  FakeTunerController c, {
  Size size = const Size(360, 760),
  double textScale = 1,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: TunerScreen(controller: c),
    ),
  );
}

TunerDial dial(WidgetTester tester) => tester.widget(find.byType(TunerDial));

MaxiMood mood(WidgetTester tester) =>
    tester.widget<MaxiCompanion>(find.byType(MaxiCompanion)).mood;

/// State, title, body, action and whether the action opens the settings.
final notices = <(TunerState, String, String, String, bool)>[
  (
    permission(openSettings: false),
    'Permite usar el micrófono',
    'El afinador lo necesita para escuchar la guitarra.',
    'Permitir micrófono',
    false,
  ),
  (
    permission(openSettings: true),
    'Activa el micrófono',
    'Permite usar el micrófono en los ajustes de la app.',
    'Abrir Ajustes',
    true,
  ),
  (
    interrupted(),
    'Micrófono en pausa',
    'Si no se reanuda solo, vuelve a intentarlo.',
    'Reintentar',
    false,
  ),
  for (final reason in TunerErrorReason.values)
    (
      error(reason),
      'No se oye el micrófono',
      'Puede que otra app lo esté usando. Ciérrala y vuelve a intentarlo.',
      'Reintentar',
      false,
    ),
];

void main() {
  testWidgets('sin lectura, la aguja queda en reposo y no hay textos', (
    tester,
  ) async {
    for (final state in [starting(), listening()]) {
      await show(tester, FakeTunerController(state));
      expect(
        (dial(tester).cents, dial(tester).inTune, dial(tester).dimmed),
        (null, false, false),
      );
      expect(find.byType(NoteLabel), findsNothing);
      expect(find.byType(RichText), findsNothing);
      expect(find.bySemanticsLabel('Sin lectura'), findsOneWidget);
    }
  });

  testWidgets('con lectura, solo muestra la nota y la octava', (tester) async {
    final c = FakeTunerController(listening(midi: 45, cents: 0));
    await show(tester, c);
    expect(dial(tester).inTune, isTrue);
    expect(find.byType(RichText), findsNothing);
    final note = find.bySemanticsLabel('A2, afinada');
    expect(note, findsOneWidget);
    expect(tester.getSemantics(note).flagsCollection.isLiveRegion, isFalse);
    c.emit(listening(midi: 56, cents: 24));
    await tester.pump();
    expect((dial(tester).cents, dial(tester).inTune), (24, false));
    final label = tester.widget<NoteLabel>(find.byType(NoteLabel));
    expect((label.name[0], label.name.length, label.octave), ('G', 2, 3));
    expect(find.bySemanticsLabel('G sostenido 3, nota alta'), findsOneWidget);
  });

  testWidgets('"afinada" se reinicia al cambiar de nota, lectura o estado', (
    tester,
  ) async {
    final c = FakeTunerController();
    await show(tester, c);
    Future<bool> after(List<TunerState> states) async {
      for (final s in states) {
        c.emit(s);
        await tester.pump();
      }
      return dial(tester).inTune;
    }

    final tuned = listening(midi: 45, cents: 0);
    final six = listening(midi: 45, cents: 6);
    expect(await after([tuned, six]), isTrue);
    expect(await after([tuned, listening(midi: 46, cents: 6)]), isFalse);
    expect(await after([tuned, listening(), six]), isFalse);
    expect(await after([tuned, interrupted(), six]), isFalse);
  });

  testWidgets('muestra cada aviso desde el inicio y llama a su acción', (
    tester,
  ) async {
    for (final (state, title, body, action, settings) in notices) {
      final c = FakeTunerController(state);
      await show(tester, c);
      for (final text in [title, body, action]) {
        expect(find.text(text), findsOneWidget);
      }
      expect((dial(tester).cents, dial(tester).dimmed), (null, true));
      expect(find.bySemanticsLabel('Sin lectura'), findsNothing);
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();
      expect(c.calls, [settings ? 'openSettings' : 'retry']);
      c.emit(listening());
      await tester.pump();
      expect(find.byType(NoticePanel), findsNothing);
    }
  });

  testWidgets('un aviso nuevo no hereda la acción en curso', (tester) async {
    final c = PendingRetryController(permission(openSettings: false));
    await show(tester, c);
    await tester.tap(find.text('Permitir micrófono'));
    await tester.pump();
    c.emit(permission(openSettings: true));
    await tester.pump();
    await tester.tap(find.text('Abrir Ajustes'));
    await tester.pump();
    expect(c.calls, ['retry', 'openSettings']);
    c.pending.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('el medidor no se mueve al aparecer el aviso de permiso', (
    tester,
  ) async {
    final c = FakeTunerController(listening(midi: 45));
    await show(tester, c);
    final before = tester.getRect(find.byType(TunerDial));
    final stateBefore = tester.state(find.byType(TunerDial));
    expect(tester.getSize(find.byKey(bottomPanelKey)).height, 200);
    c.emit(permission(openSettings: false));
    await tester.pump();
    expect(tester.getRect(find.byType(TunerDial)), before);
    expect(tester.state(find.byType(TunerDial)), same(stateBefore));
  });

  testWidgets('al cambiar de controlador, deja de escuchar el anterior', (
    tester,
  ) async {
    final first = FakeTunerController(listening(midi: 45));
    final second = FakeTunerController(listening(midi: 45, cents: 6));
    await show(tester, first);
    await show(tester, second);
    expect((dial(tester).cents, dial(tester).inTune), (6, false));
    first.emit(interrupted());
    await tester.pump();
    expect(find.byType(NoticePanel), findsNothing);
    await tester.pumpWidget(const SizedBox());
    second.emit(interrupted());
    expect(tester.takeException(), isNull);
    expect([...first.calls, ...second.calls], isEmpty);
  });

  for (final size in const [
    Size(320, 568),
    Size(360, 760),
    Size(412, 915),
    Size(640, 300),
  ]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets('sin desbordes en $size con texto x$textScale', (
        tester,
      ) async {
        final states = [listening(midi: 56), for (final n in notices) n.$1];
        for (final state in states) {
          final c = FakeTunerController(state);
          await show(tester, c, size: size, textScale: textScale);
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(find.byKey(bottomPanelKey)).height,
            lessThanOrEqualTo(size.height * 0.6 + 0.01),
          );
          final button = find.byType(FilledButton);
          if (button.evaluate().isEmpty) continue;
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          await tester.tap(button);
          await tester.pumpAndSettle();
          expect(c.calls, hasLength(1));
        }
      });
    }
  }

  testWidgets('Maxi aparece sin aviso y desaparece con cada aviso', (
    tester,
  ) async {
    for (final state in [starting(), listening(), listening(midi: 45)]) {
      await show(tester, FakeTunerController(state));
      expect(find.byType(MaxiCompanion), findsOneWidget, reason: '$state');
    }
    for (final n in notices) {
      await show(tester, FakeTunerController(n.$1));
      expect(find.byType(MaxiCompanion), findsNothing, reason: '${n.$1}');
    }
  });

  testWidgets('Maxi y el verde cambian juntos', (tester) async {
    final c = FakeTunerController(listening());
    await show(tester, c);
    expect(mood(tester), MaxiMood.calm);

    c.emit(listening(midi: 45, cents: 0));
    await tester.pump();
    expect((dial(tester).inTune, mood(tester)), (true, MaxiMood.happy));

    c.emit(listening(midi: 45, cents: 6));
    await tester.pump();
    expect((dial(tester).inTune, mood(tester)), (true, MaxiMood.happy));

    c.emit(listening(midi: 46, cents: 6));
    await tester.pump();
    expect((dial(tester).inTune, mood(tester)), (false, MaxiMood.attentive));
  });

  for (final size in const [Size(320, 568), Size(360, 760), Size(412, 915)]) {
    for (final textScale in [1.0, 2.0]) {
      testWidgets('la nota no toca a Maxi en $size con texto x$textScale', (
        tester,
      ) async {
        for (final midi in [45, 56]) {
          await show(
            tester,
            FakeTunerController(listening(midi: midi)),
            size: size,
            textScale: textScale,
          );
          expect(tester.takeException(), isNull);
          final note =
              tester.widget<CustomPaint>(find.byKey(notePaintKey)).painter!
                  as NoteLabelPainter;
          expect(
            26 * note.scale + note.contentWidth,
            lessThan(207 * note.scale),
            reason: 'midi $midi',
          );
        }
      });
    }
  }

  testWidgets('no redibuja si solo cambia el nivel de sonido', (tester) async {
    final c = FakeTunerController(listening());
    await show(tester, c);
    await tester.pump(const Duration(seconds: 1));
    for (final level in [-50.0, -40.0, -45.0]) {
      c.emit(TunerListening(levelDbfs: level));
      expect(tester.binding.hasScheduledFrame, isFalse, reason: '$level');
    }

    // Out of tune, so Maxi does not wag and the screen can settle.
    final note = listening(midi: 45, cents: 20) as TunerListening;
    c.emit(note);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    c.emit(TunerListening(reading: note.reading, levelDbfs: -30));
    expect(tester.binding.hasScheduledFrame, isFalse);

    c.emit(permission(openSettings: false));
    expect(tester.binding.hasScheduledFrame, isTrue);
  });
}
