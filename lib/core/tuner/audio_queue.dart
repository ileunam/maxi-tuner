import 'dart:collection';

import '../audio/audio_source.dart';

/// Audio waiting for analysis, limited to 250 ms.
///
/// Drops the oldest blocks when analysis falls behind, so readings stay
/// current. Always keeps the newest block, even if it exceeds the limit.
class AudioQueue {
  static const int _maxMicroseconds = 250000;

  final Queue<({AudioData data, Duration arrivedAt})> _blocks = Queue();
  bool _dropped = false;

  void add(AudioData data, Duration arrivedAt) {
    _blocks.add((data: data, arrivedAt: arrivedAt));
    while (_blocks.length > 1 && _queuedMicroseconds > _maxMicroseconds) {
      _blocks.removeFirst();
      _dropped = true;
    }
  }

  /// Returns the oldest block, or null when the queue is empty.
  ///
  /// `discontinuity` is true when audio was dropped just before the block.
  ({AudioData data, Duration arrivedAt, bool discontinuity})? take() {
    if (_blocks.isEmpty) return null;
    final block = _blocks.removeFirst();
    final discontinuity = _dropped;
    _dropped = false;
    return (
      data: block.data,
      arrivedAt: block.arrivedAt,
      discontinuity: discontinuity,
    );
  }

  void clear() {
    _blocks.clear();
    _dropped = false;
  }

  int get _queuedMicroseconds => _blocks.fold(
    0,
    (total, block) =>
        total +
        block.data.samples.length * 1000000 ~/ block.data.sampleRate,
  );
}
