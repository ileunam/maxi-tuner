/// Shows every screen state without using the microphone.
///
/// Run with `flutter run --profile -t lib/ui/preview_main.dart`. Tap the top
/// 30% of the screen to show the next case. The app does not import this file.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/music/notes.dart';
import '../core/tuner/fake_tuner_controller.dart';
import '../core/tuner/tuner_contract.dart';
import 'tuner_screen.dart';

void main() => runApp(const PreviewApp());

const int _a2 = 45;
const int _gSharp3 = 56;

TunerState _note(int midi, double cents) => TunerListening(
  reading: TunerReading(
    frequencyHz: midiToFrequency(midi) * math.pow(2, cents / 1200),
    midiNote: midi,
    cents: cents,
    confidence: 1,
    timestamp: Duration.zero,
  ),
  levelDbfs: -20,
);

/// Each case is a sequence of states, shown one every 50 ms.
final List<List<TunerState>> _cases = [
  [const TunerStarting()],
  [const TunerListening()],
  [_note(_a2, -32)],
  [_note(_a2, 0)],
  [_note(_gSharp3, 24)],
  [
    for (var cents = -50; cents <= 10; cents++) _note(_a2, cents.toDouble()),
    for (var cents = 9; cents >= 0; cents--) _note(_a2, cents.toDouble()),
  ],
  [const TunerPermissionRequired(openSettings: false)],
  [const TunerPermissionRequired(openSettings: true)],
  [const TunerInterrupted()],
  [const TunerError(TunerErrorReason.startFailed)],
];

class PreviewApp extends StatefulWidget {
  const PreviewApp({super.key});

  @override
  State<PreviewApp> createState() => _PreviewAppState();
}

class _PreviewAppState extends State<PreviewApp> {
  final FakeTunerController _controller = FakeTunerController(
    _cases.first.first,
  );
  int _case = 0;
  Timer? _timer;

  void _showNext() {
    _timer?.cancel();
    _case = (_case + 1) % _cases.length;
    final states = _cases[_case];
    _controller.emit(states.first);
    if (states.length == 1) return;
    var next = 1;
    _timer = Timer.periodic(const Duration(milliseconds: 50), (timer) {
      _controller.emit(states[next++]);
      if (next == states.length) timer.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Stack(
        children: [
          TunerScreen(controller: _controller),
          Align(
            alignment: Alignment.topCenter,
            child: FractionallySizedBox(
              widthFactor: 1,
              heightFactor: 0.3,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _showNext,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
