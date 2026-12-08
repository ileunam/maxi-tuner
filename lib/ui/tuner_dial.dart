import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'in_tune_tracker.dart';
import 'needle_math.dart';
import 'tuner_style.dart';

const Key dialPaintKey = Key('tuner-dial-paint');

class TunerDial extends StatefulWidget {
  const TunerDial({
    super.key,
    required this.cents,
    required this.inTune,
    this.dimmed = false,
  });

  /// Null moves the needle to its rest position.
  final double? cents;
  final bool inTune;
  final bool dimmed;

  @override
  State<TunerDial> createState() => _TunerDialState();
}

class _TunerDialState extends State<TunerDial> with TickerProviderStateMixin {
  /// Keeps the needle smooth after dropped frames or a long pause.
  static const Duration _maxStep = Duration(milliseconds: 50);

  final ValueNotifier<double> _position = ValueNotifier(restPosition);
  late final Ticker _ticker = createTicker(_onTick);
  late final AnimationController _zoneController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: widget.inTune ? 1 : 0,
  );
  late final Animation<Color?> _zoneColor = ColorTween(
    begin: TunerColors.zone,
    end: TunerColors.zoneInTune,
  ).animate(_zoneController);

  Duration _lastElapsed = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(TunerDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final target = needleTarget(widget.cents);
    final zoneTarget = widget.inTune ? 1.0 : 0.0;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _ticker.stop();
      _position.value = target;
      _zoneController.value = zoneTarget;
      return;
    }
    if (_position.value != target && !_ticker.isActive) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
    _zoneController.animateTo(zoneTarget);
  }

  void _onTick(Duration elapsed) {
    final step = elapsed - _lastElapsed;
    _lastElapsed = elapsed;
    final target = needleTarget(widget.cents);
    _position.value = advanceNeedle(
      _position.value,
      target,
      step > _maxStep ? _maxStep : step,
    );
    if (_position.value == target) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _zoneController.dispose();
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Always in the tree, so dimming does not reset the needle.
    return Opacity(
      opacity: widget.dimmed ? 0.3 : 1,
      child: RepaintBoundary(
        child: CustomPaint(
          key: dialPaintKey,
          size: Size.infinite,
          painter: TunerDialPainter(
            position: _position,
            zoneColor: _zoneColor,
            resting: widget.cents == null,
          ),
        ),
      ),
    );
  }
}

class TunerDialPainter extends CustomPainter {
  TunerDialPainter({
    required this.position,
    required this.zoneColor,
    required this.resting,
  }) : super(repaint: Listenable.merge([position, zoneColor]));

  final ValueListenable<double> position;
  final Animation<Color?> zoneColor;
  final bool resting;

  static const Size _canvasSize = Size(360, 560);
  static const double _scaleRadius = 276;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(
      size.width / _canvasSize.width,
      size.height / _canvasSize.height,
    );
    final offset =
        size.center(Offset.zero) - _canvasSize.center(Offset.zero) * scale;
    canvas
      ..save()
      ..translate(offset.dx, offset.dy)
      ..scale(scale);
    _paintZone(canvas);
    _paintScale(canvas);
    _paintNeedle(canvas);
    canvas
      ..drawCircle(dialPivot, 17, Paint()..color = TunerColors.ink)
      ..restore();
  }

  void _paintZone(Canvas canvas) {
    final start = needleAngle(inTuneEnterCents);
    final end = needleAngle(-inTuneEnterCents);
    final zone = Path()
      ..moveTo(dialPivot.dx, dialPivot.dy)
      ..arcTo(
        Rect.fromCircle(center: dialPivot, radius: _scaleRadius),
        start,
        end - start,
        false,
      )
      ..close();
    canvas.drawPath(zone, Paint()..color = zoneColor.value!);
  }

  void _paintScale(Canvas canvas) {
    for (var cents = -50; cents <= 50; cents += 5) {
      final (length, width) = switch (cents) {
        0 => (18.0, 5.0),
        -50 || -25 || 25 || 50 => (18.0, 3.0),
        _ => (9.0, 1.5),
      };
      canvas.drawLine(
        dialPoint(_scaleRadius, cents.toDouble()),
        dialPoint(_scaleRadius + length, cents.toDouble()),
        Paint()
          ..color = TunerColors.ink
          ..strokeWidth = width,
      );
    }
  }

  /// A bar from the pivot with a bone at the tip, drawn at 0 cents and then
  /// rotated.
  void _paintNeedle(Canvas canvas) {
    const tip = 256.0;
    final paint = Paint()
      ..color = resting
          ? TunerColors.needle.withValues(alpha: 0.5)
          : TunerColors.needle;
    canvas
      ..save()
      ..translate(dialPivot.dx, dialPivot.dy)
      ..rotate(needleAngle(position.value))
      ..drawLine(
        Offset.zero,
        const Offset(tip, 0),
        Paint()
          ..color = paint.color
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(tip, 0), width: 20, height: 8),
          const Radius.circular(3),
        ),
        paint,
      );
    for (final end in const [
      Offset(-13, -5),
      Offset(-13, 5),
      Offset(8, -5),
      Offset(8, 5),
    ]) {
      canvas.drawCircle(const Offset(tip, 0) + end, 5, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TunerDialPainter oldDelegate) =>
      position != oldDelegate.position ||
      zoneColor != oldDelegate.zoneColor ||
      resting != oldDelegate.resting;
}
