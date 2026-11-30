import 'dart:math';

const double _a4Frequency = 440;
const int _a4Midi = 69;

const List<String> _noteNames = [
  'C',
  'C#',
  'D',
  'D#',
  'E',
  'F',
  'F#',
  'G',
  'G#',
  'A',
  'A#',
  'B',
];

double midiToFrequency(int midi) =>
    _a4Frequency * pow(2, (midi - _a4Midi) / 12);

int nearestMidi(double frequencyHz) =>
    (_a4Midi + centsBetween(frequencyHz, _a4Frequency) / 100).round();

/// Positive when [frequencyHz] is sharper than [referenceHz].
double centsBetween(double frequencyHz, double referenceHz) =>
    1200 * log(frequencyHz / referenceHz) / ln2;

String noteName(int midi) => _noteNames[midi % 12];

/// Scientific pitch notation: MIDI 69 is A4 and MIDI 60 is C4.
int noteOctave(int midi) => (midi / 12).floor() - 1;
