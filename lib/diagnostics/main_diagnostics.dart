// Temporary screen for the phone tests. The final app does not use it. Run:
// flutter run --profile -t lib/diagnostics/main_diagnostics.dart
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:record/record.dart' show AndroidAudioSource;

import '../app.dart';
import '../core/audio/audio_source.dart';
import '../core/audio/record_audio_source.dart';
import '../core/music/notes.dart';
import '../core/pitch/window_assembler.dart';
import '../core/pitch/yin_pitch_detector.dart';
import '../core/tuner/permission_handler_permission.dart';
import '../core/tuner/pitch_pipeline.dart';
import '../core/tuner/tuner_contract.dart';
import '../core/tuner/tuner_engine.dart';
import 'diagnostics_metrics.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _DiagnosticsApp());
}

/// One engine with its measurements. Replaced when the audio source changes.
class _DiagnosticsSession {
  _DiagnosticsSession(this.androidSource)
    : recordSource = RecordAudioSource(androidSource: androidSource);

  final AndroidAudioSource androidSource;
  final RecordAudioSource recordSource;
  final DiagnosticsMetrics metrics = DiagnosticsMetrics();
  final Stopwatch _clock = Stopwatch()..start();
  PitchAnalysis? lastAnalysis;

  late final TunerEngine engine = TunerEngine(
    source: _MeasuredSource(recordSource, metrics, () => _clock.elapsed),
    permission: PermissionHandlerPermission(),
    pipeline: PitchPipeline(analyzer: _analyze),
    clock: () => _clock.elapsed,
  );

  Future<PitchAnalysis> _analyze(AudioWindow window) async {
    final stopwatch = Stopwatch()..start();
    final analysis = const YinPitchDetector().analyze(window);
    metrics.recordAnalysis(stopwatch.elapsed);
    return lastAnalysis = analysis;
  }
}

/// Measures when audio blocks arrive without changing them.
class _MeasuredSource implements AudioSource {
  _MeasuredSource(this._source, this._metrics, this._clock);

  final AudioSource _source;
  final DiagnosticsMetrics _metrics;
  final Duration Function() _clock;

  @override
  Future<Stream<AudioEvent>> start() async {
    final events = await _source.start();
    // Time without capture is not a gap between blocks.
    _metrics.reset();
    return events.map((event) {
      if (event is AudioData) _metrics.recordBlock(_clock());
      if (event is AudioResumed) _metrics.reset();
      return event;
    });
  }

  @override
  Future<void> stop() => _source.stop();

  @override
  Future<void> dispose() => _source.dispose();
}

class _DiagnosticsApp extends StatefulWidget {
  const _DiagnosticsApp();

  @override
  State<_DiagnosticsApp> createState() => _DiagnosticsAppState();
}

class _DiagnosticsAppState extends State<_DiagnosticsApp> {
  /// Null while the previous engine releases the microphone.
  _DiagnosticsSession? _session = _DiagnosticsSession(
    AndroidAudioSource.unprocessed,
  );

  Future<void> _changeSource(AndroidAudioSource source) async {
    final old = _session;
    if (old == null || old.androidSource == source) return;
    setState(() => _session = null);
    await old.engine.dispose();
    if (mounted) setState(() => _session = _DiagnosticsSession(source));
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) return const SizedBox();
    return MaxiTunerApp(
      key: ObjectKey(session),
      createController: () => session.engine,
      buildHome: (controller) => _DiagnosticsScreen(
        session: session,
        onSourceChanged: _changeSource,
      ),
    );
  }
}

class _DiagnosticsScreen extends StatefulWidget {
  const _DiagnosticsScreen({
    required this.session,
    required this.onSourceChanged,
  });

  final _DiagnosticsSession session;
  final ValueChanged<AndroidAudioSource> onSourceChanged;

  @override
  State<_DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends State<_DiagnosticsScreen> {
  static const _sources = [
    AndroidAudioSource.unprocessed,
    AndroidAudioSource.voiceRecognition,
    AndroidAudioSource.mic,
  ];

  late final Timer _refresh;
  TunerReading? _firstOfNote;
  TunerReading? _lastOfNote;
  bool _noteActive = false;

  _DiagnosticsSession get _session => widget.session;

  @override
  void initState() {
    super.initState();
    _session.engine.state.addListener(_onState);
    _refresh = Timer.periodic(
      const Duration(milliseconds: 200),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _refresh.cancel();
    _session.engine.state.removeListener(_onState);
    super.dispose();
  }

  void _onState() {
    final reading = switch (_session.engine.state.value) {
      TunerListening(:final reading?) => reading,
      _ => null,
    };
    if (reading == null) {
      // Keep the last duration on screen until another note starts.
      _noteActive = false;
      return;
    }
    _session.metrics.recordReading(reading);
    if (!_noteActive || reading.midiNote != _lastOfNote?.midiNote) {
      _firstOfNote = reading;
    }
    _lastOfNote = reading;
    _noteActive = true;
  }

  void _resetMetrics() => setState(() {
    _session.metrics.reset();
    _noteActive = false;
    _firstOfNote = null;
    _lastOfNote = null;
  });

  String get _stableTime {
    final first = _firstOfNote;
    final last = _lastOfNote;
    if (first == null || last == null) return '—';
    return _seconds(last.timestamp - first.timestamp);
  }

  static String _seconds(Duration value) =>
      '${(value.inMilliseconds / 1000).toStringAsFixed(1)} s';

  static String _milliseconds(Duration value) =>
      '${(value.inMicroseconds / 1000).toStringAsFixed(1)} ms';

  static String _stateName(TunerState state) => switch (state) {
    TunerStarting() => 'Iniciando',
    TunerPermissionRequired(:final openSettings) =>
      openSettings ? 'Sin permiso (Ajustes)' : 'Sin permiso',
    TunerListening() => 'Escuchando',
    TunerInterrupted() => 'Interrumpido',
    TunerError(:final reason) => 'Error: ${reason.name}',
  };

  @override
  Widget build(BuildContext context) {
    final engine = _session.engine;
    final metrics = _session.metrics;
    final config = _session.recordSource.effectiveConfig;
    final raw = _session.lastAnalysis?.estimate;
    final state = engine.state.value;
    final listening = state is TunerListening ? state : null;
    final reading = listening?.reading;

    final values = {
      'Estado': _stateName(state),
      'Hz': reading?.frequencyHz.toStringAsFixed(2),
      'Cents': reading?.cents.toStringAsFixed(1),
      'Confianza': reading?.confidence.toStringAsFixed(3),
      'Nivel (dBFS)': listening?.levelDbfs?.toStringAsFixed(1),
      'Sin estabilizar': raw == null
          ? null
          : '${raw.frequencyHz.toStringAsFixed(2)} Hz '
                '(${raw.confidence.toStringAsFixed(3)})',
      'Nota estable durante': _stableTime,
      'Lecturas por segundo': metrics.readingsPerSecond.toStringAsFixed(1),
      'Pausa máxima entre bloques': _milliseconds(metrics.maxBlockGap),
      'Análisis (p95)': _milliseconds(metrics.analysisP95),
      'Frecuencia de muestreo': '${config.sampleRate} Hz',
      'Canales': '${config.numChannels}',
      'Fuente solicitada': config.androidConfig.audioSource.name,
      'Búfer (bytes)': '${config.streamBufferSize ?? 'predeterminado'}',
    };

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              reading == null
                  ? '—'
                  : '${noteName(reading.midiNote)}'
                        '${noteOctave(reading.midiNote)}',
              style: Theme.of(context).textTheme.displayLarge,
            ),
            for (final MapEntry(key: label, :value) in values.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(child: Text(label)),
                    Text(value ?? '—'),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              children: [
                for (final source in _sources)
                  ChoiceChip(
                    label: Text(source.name),
                    selected: source == _session.androidSource,
                    onSelected: (_) => widget.onSourceChanged(source),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _resetMetrics,
              child: const Text('Reiniciar métricas'),
            ),
            switch (state) {
              TunerPermissionRequired(openSettings: true) => FilledButton(
                onPressed: engine.openSettings,
                child: const Text('Abrir Ajustes'),
              ),
              TunerPermissionRequired() => FilledButton(
                onPressed: engine.retry,
                child: const Text('Permitir micrófono'),
              ),
              TunerInterrupted() || TunerError() => FilledButton(
                onPressed: engine.retry,
                child: const Text('Reintentar'),
              ),
              TunerStarting() || TunerListening() => const SizedBox(),
            },
          ],
        ),
      ),
    );
  }
}
