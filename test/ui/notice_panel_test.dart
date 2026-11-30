import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:maxi_tuner/ui/notice_panel.dart';

Future<void> show(WidgetTester tester, Future<void> Function() onAction) =>
    tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NoticePanel(
            title: 'Micrófono en pausa',
            body: 'Si no se reanuda solo, vuelve a intentarlo.',
            actionLabel: 'Reintentar',
            onAction: onAction,
            scale: 1,
          ),
        ),
      ),
    );

bool enabled(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton)).onPressed != null;

void main() {
  testWidgets('ignora toques repetidos y se reactiva al terminar', (
    tester,
  ) async {
    var calls = 0;
    final done = Completer<void>();
    await show(tester, () {
      calls++;
      return done.future;
    });
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(52),
    );
    await tester.tap(find.text('Reintentar'));
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(calls, 1);
    expect(enabled(tester), isFalse);
    done.complete();
    await tester.pumpAndSettle();
    expect(enabled(tester), isTrue);
  });

  for (final (label, action) in <(String, Future<void> Function())>[
    ('asíncrono', () async => throw StateError('falló')),
    ('síncrono', () => throw StateError('falló')),
  ]) {
    testWidgets('captura un fallo $label y reactiva el botón', (tester) async {
      await show(tester, action);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(enabled(tester), isTrue);
      expect(find.text('Micrófono en pausa'), findsOneWidget);
    });
  }

  testWidgets('la acción puede terminar después de cerrar el aviso', (
    tester,
  ) async {
    final done = Completer<void>();
    await show(tester, () => done.future);
    await tester.tap(find.text('Reintentar'));
    await tester.pumpWidget(const SizedBox());
    done.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
