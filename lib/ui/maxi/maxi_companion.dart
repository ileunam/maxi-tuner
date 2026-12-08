import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'maxi_painter.dart';
import 'maxi_pose.dart';

const Key maxiPaintKey = Key('maxi-paint');

/// Maxi sitting next to the note. He only animates while something moves:
/// with Maxi still, no frames are drawn.
class MaxiCompanion extends StatefulWidget {
  const MaxiCompanion({
    super.key,
    required this.mood,
    this.cents,
    required this.scale,
  });

  final MaxiMood mood;

  /// The reading's cents. Only used while [mood] is attentive.
  final double? cents;

  /// The panel's scale, `s` in the design.
  final double scale;

  @override
  State<MaxiCompanion> createState() => _MaxiCompanionState();
}

class _MaxiCompanionState extends State<MaxiCompanion>
    with SingleTickerProviderStateMixin {
  /// Keeps the motion smooth after dropped frames or a long pause.
  static const Duration _maxStep = Duration(milliseconds: 50);

  late final Ticker _ticker = createTicker(_onTick);
  final ValueNotifier<MaxiFrame> _frame = ValueNotifier(MaxiFrame.calm);

  MaxiPose _pose = MaxiPose.calm;
  MaxiMood? _mood;

  /// Animation time, without the time the ticker was stopped.
  Duration _time = Duration.zero;
  Duration _lastElapsed = Duration.zero;

  /// When the current hop started, or null if there is none.
  Duration? _hopStart;

  MaxiPose get _target => targetPose(widget.mood, cents: widget.cents);

  bool get _hopping => _hopStart != null && _time - _hopStart! < hopDuration;

  bool get _moving => _pose != _target || _pose.tailAmplitude > 0 || _hopping;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MaxiCompanion oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final becameHappy =
        _mood != null &&
        _mood != MaxiMood.happy &&
        widget.mood == MaxiMood.happy;
    _mood = widget.mood;

    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _ticker.stop();
      _hopStart = null;
      final target = _target;
      _pose = MaxiPose(
        earDegrees: target.earDegrees,
        headDegrees: target.headDegrees,
        tailAmplitude: 0,
      );
      _publish();
      return;
    }

    if (becameHappy) _hopStart = _time;
    _publish();
    if (_moving && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final step = elapsed - _lastElapsed;
    _lastElapsed = elapsed;
    final dt = step > _maxStep ? _maxStep : step;
    _time += dt;
    _pose = advancePose(_pose, _target, dt);
    if (!_hopping) _hopStart = null;
    _publish();
    if (!_moving) _ticker.stop();
  }

  void _publish() {
    _frame.value = MaxiFrame(
      pose: _pose,
      tailDegrees: tailDegrees(_pose.tailAmplitude, _time),
      hop: _hopStart == null ? 0 : hopHeight(_time - _hopStart!),
      happyEyes: widget.mood == MaxiMood.happy,
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          key: maxiPaintKey,
          size: Size.infinite,
          painter: MaxiPainter(frame: _frame, scale: widget.scale),
        ),
      ),
    );
  }
}
