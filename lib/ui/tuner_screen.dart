import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/music/notes.dart';
import '../core/tuner/tuner_contract.dart';
import 'in_tune_tracker.dart';
import 'maxi/maxi_companion.dart';
import 'maxi/maxi_pose.dart';
import 'note_label.dart';
import 'notice_panel.dart';
import 'tuner_dial.dart';
import 'tuner_semantics.dart';
import 'tuner_style.dart';

const Key bottomPanelKey = Key('bottom-panel');

/// The tuner's only screen. It shows the controller's state, but the app owns
/// the controller and handles its lifecycle.
class TunerScreen extends StatefulWidget {
  const TunerScreen({super.key, required this.controller});

  final TunerController controller;

  @override
  State<TunerScreen> createState() => _TunerScreenState();
}

class _TunerScreenState extends State<TunerScreen> {
  static const SystemUiOverlayStyle _systemBars = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  final InTuneTracker _tracker = InTuneTracker();
  late TunerState _state;
  bool _inTune = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  @override
  void didUpdateWidget(TunerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller == oldWidget.controller) return;
    oldWidget.controller.state.removeListener(_onState);
    _tracker.reset();
    _attach();
  }

  @override
  void dispose() {
    widget.controller.state.removeListener(_onState);
    super.dispose();
  }

  void _attach() {
    widget.controller.state.addListener(_onState);
    _readState();
  }

  void _onState() {
    final next = widget.controller.state.value;
    // The engine publishes after every analyzed block, also when only the
    // level changed. The screen does not show the level, so skip the rebuild
    // and let the screen stay idle while nothing moves.
    if (_looksTheSame(_state, next)) {
      _state = next;
      return;
    }
    setState(_readState);
  }

  static bool _looksTheSame(TunerState a, TunerState b) => switch ((a, b)) {
    (TunerListening(reading: final r1), TunerListening(reading: final r2)) =>
      identical(r1, r2),
    (TunerStarting(), TunerStarting()) => true,
    (TunerInterrupted(), TunerInterrupted()) => true,
    (
      TunerPermissionRequired(openSettings: final s1),
      TunerPermissionRequired(openSettings: final s2),
    ) =>
      s1 == s2,
    (TunerError(reason: final e1), TunerError(reason: final e2)) => e1 == e2,
    _ => false,
  };

  void _readState() {
    _state = widget.controller.state.value;
    final reading = _reading;
    if (reading == null) {
      _tracker.reset();
      _inTune = false;
    } else {
      _inTune = _tracker.update(
        midiNote: reading.midiNote,
        cents: reading.cents,
      );
    }
  }

  TunerReading? get _reading => switch (_state) {
    TunerListening(:final reading) => reading,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemBars,
      child: Scaffold(
        backgroundColor: TunerColors.background,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              final scale = math.min(size.width / 360, size.height / 760);
              return Center(
                child: SizedBox(
                  width: 360 * scale,
                  height: size.height,
                  child: _buildContent(scale, size.height),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(double scale, double height) {
    final reading = _reading;
    final notice = _buildNotice(scale);
    final hasNotice = notice != null;
    final panelHeight = 200 * scale;

    // Keep the same structure with and without a notice, so that the needle
    // does not lose its position.
    return Semantics(
      container: true,
      excludeSemantics: !hasNotice,
      label: hasNotice ? null : _describe(reading),
      child: Column(
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: TunerDial(
                cents: reading?.cents,
                inTune: _inTune,
                dimmed: hasNotice,
              ),
            ),
          ),
          ConstrainedBox(
            key: bottomPanelKey,
            constraints: BoxConstraints(
              minWidth: double.infinity,
              minHeight: panelHeight,
              maxHeight: hasNotice ? height * 0.6 : panelHeight,
            ),
            // Maxi needs the panel's width, so a notice hides him.
            child:
                notice ??
                Stack(
                  fit: StackFit.expand,
                  children: [
                    if (reading != null)
                      NoteLabel(
                        name: noteName(reading.midiNote),
                        octave: noteOctave(reading.midiNote),
                        scale: scale,
                      ),
                    MaxiCompanion(
                      mood: maxiMood(
                        hasReading: reading != null,
                        inTune: _inTune,
                      ),
                      cents: reading?.cents,
                      scale: scale,
                    ),
                  ],
                ),
          ),
        ],
      ),
    );
  }

  String _describe(TunerReading? reading) => reading == null
      ? noReadingDescription
      : readingDescription(
          name: noteName(reading.midiNote),
          octave: noteOctave(reading.midiNote),
          cents: reading.cents,
          inTune: _inTune,
        );

  NoticePanel? _buildNotice(double scale) {
    final controller = widget.controller;

    // Different keys stop a new notice from inheriting a pending action.
    NoticePanel panel(
      String id,
      String title,
      String body,
      String actionLabel,
      Future<void> Function() onAction,
    ) => NoticePanel(
      key: ValueKey(id),
      title: title,
      body: body,
      actionLabel: actionLabel,
      onAction: onAction,
      scale: scale,
    );

    return switch (_state) {
      TunerStarting() || TunerListening() => null,
      TunerPermissionRequired(openSettings: false) => panel(
        'permission',
        'Permite usar el micrófono',
        'El afinador lo necesita para escuchar la guitarra.',
        'Permitir micrófono',
        controller.retry,
      ),
      TunerPermissionRequired(openSettings: true) => panel(
        'settings',
        'Activa el micrófono',
        'Permite usar el micrófono en los ajustes de la app.',
        'Abrir Ajustes',
        controller.openSettings,
      ),
      TunerInterrupted() => panel(
        'interrupted',
        'Micrófono en pausa',
        'Si no se reanuda solo, vuelve a intentarlo.',
        'Reintentar',
        controller.retry,
      ),
      TunerError() => panel(
        'error',
        'No se oye el micrófono',
        'Puede que otra app lo esté usando. Ciérrala y vuelve a intentarlo.',
        'Reintentar',
        controller.retry,
      ),
    };
  }
}
