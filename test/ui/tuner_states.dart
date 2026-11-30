import 'dart:async';
import 'dart:math';

import 'package:maxi_tuner/core/music/notes.dart';
import 'package:maxi_tuner/core/tuner/fake_tuner_controller.dart';
import 'package:maxi_tuner/core/tuner/tuner_contract.dart';

TunerState starting() => const TunerStarting();

TunerState permission({required bool openSettings}) =>
    TunerPermissionRequired(openSettings: openSettings);

/// Without [midi] there is no reading.
TunerState listening({int? midi, double cents = 0}) => TunerListening(
  reading: midi == null
      ? null
      : TunerReading(
          frequencyHz: midiToFrequency(midi) * pow(2, cents / 1200),
          midiNote: midi,
          cents: cents,
          confidence: 1,
          timestamp: Duration.zero,
        ),
  levelDbfs: -20,
);

TunerState interrupted() => const TunerInterrupted();

TunerState error(TunerErrorReason reason) => TunerError(reason);

/// A controller whose [retry] does not finish until [pending] completes.
class PendingRetryController extends FakeTunerController {
  PendingRetryController(super.initial);

  final Completer<void> pending = Completer<void>();

  @override
  Future<void> retry() async {
    await super.retry();
    await pending.future;
  }
}
