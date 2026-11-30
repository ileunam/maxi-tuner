/// A note becomes in tune at this distance or closer. Also sets the width of
/// the dial's center zone.
const double inTuneEnterCents = 5;

/// A note stops being in tune beyond this distance, to avoid flicker.
const double inTuneExitCents = 7;

class InTuneTracker {
  int? _midiNote;
  bool _inTune = false;

  bool update({required int midiNote, required double cents}) {
    final wasInTune = _inTune && midiNote == _midiNote;
    _midiNote = midiNote;
    return _inTune =
        cents.abs() <= (wasInTune ? inTuneExitCents : inTuneEnterCents);
  }

  /// Call when the reading is lost or the tuner stops listening.
  void reset() {
    _midiNote = null;
    _inTune = false;
  }
}
