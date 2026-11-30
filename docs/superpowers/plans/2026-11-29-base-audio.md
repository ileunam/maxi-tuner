# Maxi Tuner: Base y audio Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Construir la base Flutter de un afinador cromático para Android: micrófono, detección de tono y un contrato listo para conectar la UI.

**Architecture:** `RecordAudioSource` entrega audio a un pipeline en Dart (ventanas, YIN y estabilización). `TunerEngine` coordina permisos, ciclo de vida y captura, y publica `TunerState`. Los plugins quedan detrás de interfaces, y el análisis es asíncrono para poder moverlo a un isolate sin cambiar el resto.

**Tech Stack:** Flutter estable 3.50.1, Dart, `record` 7.2.x, `permission_handler` 13.x, `flutter_test`, `fake_async`.

**Spec:** [`docs/superpowers/specs/2026-11-29-base-audio-design.md`](../specs/2026-11-29-base-audio-design.md). El [diseño de UI](../specs/2026-11-29-ui-design.md) define los recursos de las Tareas 1 y 6. La pantalla se construye con el [plan de UI](2026-11-29-ui.md).

**Estado:** aprobado por el usuario el 2026-11-29. Se ejecuta en esta sesión, con una revisión independiente al final.

## Global Constraints

- **Git [Usuario, 2026-11-29]:** trabajar en `feature/tuner-audio`, en esta carpeta, con commits locales: al menos uno por tarea. Agregar solo archivos de esta sesión, indicando sus rutas; nunca `git add -A` ni `git add .`. No hacer push, merge, rebase ni reset, y no modificar `master` ni `feature/tuner-ui`, sin consultar al usuario. No incluir ni borrar las copias antiguas de `2026-11-29-ui-design.md` y `2026-11-29-ui.md`; las vigentes están en `feature/tuner-ui`. El usuario decide cómo integrar esa rama antes de la Tarea 8.
- Pedir confirmación antes de instalar programas, cambiar el PATH o instalar la app en el teléfono. El usuario acepta las licencias.
- Flutter ≥ 3.44 y Dart ≥ 3.12. `minSdk = max(24, flutter.minSdkVersion)`; `compileSdk = max(37, flutter.compileSdkVersion)`; `targetSdk = flutter.targetSdkVersion`. Solo Android.
- Material se importa desde `package:material_ui/material_ui.dart`, como en la plantilla de Flutter 3.50. Conservar la dependencia `material_ui` de la plantilla.
- Dependencias de ejecución añadidas: `record: '>=7.2.0 <7.3.0'` y `permission_handler: ^13.0.2`. De desarrollo: `fake_async`, además de las de la plantilla. Si hay conflictos de versiones, parar e informar; no usar `dependency_overrides`.
- Proyecto `maxi_tuner`, nombre visible `Maxi Tuner`, ID `com.maxituner.maxi_tuner`.
- `core/pitch` y `core/music` solo importan bibliotecas de Dart y código de esas dos carpetas. De la app, solo `record_audio_source.dart` importa `record`; la excepción es `lib/diagnostics/`, que se elimina al final. Solo `permission_handler_permission.dart` importa `permission_handler`.
- Detección: 50–1400 Hz; umbral YIN 0,15; mínimo -60 dBFS RMS; A4 = 440 Hz.
- Ventana de 4096 muestras y avance de 2048 a 44,1 kHz; con otras frecuencias se conserva la duración.
- Sin guardar audio. El release no incluye `INTERNET`.
- `lib/ui/` y `design/` son de la sesión de UI: no modificarlos. Avisarle de los cambios en el contrato.
- Código e identificadores en inglés. Textos visibles en español.
- Cada tarea de código sigue TDD: escribir las pruebas, comprobar que fallan, implementar y comprobar que pasan. Termina con `flutter analyze` ("No issues found!") y `flutter test` ("All tests passed!").
- **Dos ramas:** la UI se construye en `feature/tuner-ui`, en otro worktree, e integra allí los commits de esta rama. Avisarle con la rama y el hash tras la Tarea 1, Cabin y las Tareas 2 y 3. Antes de conectar la UI y al terminar la Tarea 8, deben pasar todas las pruebas y el análisis.
- **Pruebas en el teléfono, al final [Usuario, 2026-11-29]:** no bloquean las Tareas 1–6 ni los pasos 1 y 2 de la Tarea 7. Quedan pendientes, sin darlas por aprobadas: la comprobación del teléfono en el paso 3 de la Tarea 1 y su paso 7, los datos del teléfono del paso 8, los pasos 3–8 de la Tarea 7 y toda la Tarea 8. Al retomarlas, hacer primero las de la Tarea 1 y luego las de la Tarea 7. Hasta entonces, la captura real no está validada, la fuente `unprocessed` es provisional y no se sabe si hará falta el isolate o la opción B. La compilación del APK no necesita el teléfono, pero sí el SDK de Android: si falta, anotarla como pendiente y seguir con lo que solo usa Dart y `flutter test`.
- **Prueba directa con la app real [Usuario, 2026-11-30]:** el usuario aprobó unir `feature/tuner-ui` y conectar `TunerScreen` antes de completar la Tarea 7. También aprobó revisar la pantalla en la app real, en vez de esperar la vista previa, y mantener `unprocessed` si la app funciona bien. Las 18 mediciones quedan pendientes y se harán si hay problemas. Los criterios de ±3 cents, lecturas por segundo, pausas y p95 **no están verificados**. Esto reemplaza las condiciones para empezar los pasos 1 y 2 de la Tarea 8. `lib/diagnostics/` y sus pruebas se conservan hasta que el usuario confirme que todo funciona, y se eliminan antes de la versión release.
- **Teléfono:** coordinar su uso con la sesión de UI antes de cada instalación, porque ambas versiones usan el mismo ID de app.

### Ajustes al spec tras revisar la documentación

1. **`compileSdk` 37 como mínimo.** `permission_handler` 13 lo requiere; el spec usaba el valor de Flutter. No cambia qué teléfonos son compatibles.
2. **Permiso denegado permanentemente.** En Android, solo `request()` puede informarlo, no `status`. Si el permiso sigue denegado después de `retry()`, se usa `openSettings: true` aunque el resultado sea `denied`, para que siempre haya una salida. `openSettings: true` significa entonces "ofrecer Ajustes".
3. **Configuración efectiva.** `setOnConfigChanged` solo avisa si algo cambia, y no está documentado si lo hace antes o después de `startStream`. Por eso se empieza con los valores solicitados y se aceptan cambios en cualquier momento.
4. **Cambio de micrófono.** Se usa `AudioRouteChangeMode.follow`. Si no hay otro micrófono, `record` pausa la captura y la app muestra `TunerInterrupted`.
5. **Sin lectura.** Los 300 ms se cuentan desde la última ventana **aceptada**. Así, varias mediciones válidas pero incompatibles no mantienen una nota antigua.

## Review Focus

Cada caso tiene una prueba en la tarea indicada.

1. **Un tono por encima de 1400 Hz**, como un armónico o un silbido, no debe aparecer como una nota una o más octavas más grave. → Tarea 2
2. **Varias mediciones válidas pero incompatibles**, por ejemplo con varias cuerdas sonando, no deben dejar una nota antigua en pantalla. → Tarea 3
3. **Un análisis que termina después de `pause()`** no debe mostrar una lectura antigua ni volver a `TunerListening`. → Tarea 5
4. **Pasar a segundo plano con el diálogo de permiso abierto** y concederlo después no debe activar el micrófono hasta volver. → Tarea 5
5. **Denegar el permiso otra vez al reintentar** debe permitir abrir Ajustes, en vez de dejar un botón sin efecto. → Tarea 5

## Estructura de archivos

```text
lib/
  main.dart                          crea el motor y la app
  app.dart                           MaterialApp, ciclo de vida y pantalla provisional
  core/
    audio/audio_source.dart          interfaz y eventos de audio
    audio/pcm16_decoder.dart         bytes PCM16 -> muestras mono
    audio/record_audio_source.dart   adaptador de record
    music/notes.dart                 Hz, notas, octavas y cents
    pitch/window_assembler.dart      bloques -> ventanas superpuestas
    pitch/yin_pitch_detector.dart    YIN y nivel
    tuner/tuner_contract.dart        contrato con la UI
    tuner/fake_tuner_controller.dart controlador falso para la UI
    tuner/reading_stabilizer.dart    mediana, cambio de nota y pérdida de señal
    tuner/audio_queue.dart           límite de audio pendiente
    tuner/pitch_pipeline.dart        une ventanas, análisis y estabilización
    tuner/microphone_permission.dart interfaz de permisos
    tuner/permission_handler_permission.dart
    tuner/tuner_engine.dart          implementa TunerController
  diagnostics/                       solo hasta la Tarea 8
test/                                misma organización que lib/
```

---

### Task 1: Entorno y proyecto que compila en el teléfono

**Files:**
- Create: proyecto Flutter en la raíz
- Modify: `pubspec.yaml`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `MainActivity.kt`
- Create: `docs/device-testing.md`, `assets/fonts/Cabin-Regular.ttf`, `assets/fonts/Cabin-Bold.ttf`, `assets/fonts/OFL.txt`

**Interfaces:**
- Produces: proyecto `maxi_tuner` con las dependencias resueltas y la configuración Android de Global Constraints, y la familia `Cabin` con pesos 400 y 700.

- [ ] **Step 1: Comprobar qué hay instalado y el espacio libre, sin cambiar nada.** Ejecutar `Get-Command flutter,adb -ErrorAction SilentlyContinue`, `winget show -e --id Google.AndroidStudio` y `Get-PSDrive C`. Mostrar al usuario lo que falta, los tamaños de descarga que se conozcan y el espacio libre. **Esperar su confirmación.**

- [ ] **Step 2: Instalar lo que falte, si el usuario confirma.** No reinstalar lo que ya sirva.
  - Flutter: descargar `flutter_windows_3.50.1-stable.zip` desde el archivo oficial enlazado en <https://docs.flutter.dev/install/manual>. Comparar su SHA-256 con el publicado allí y extraerlo en `%USERPROFILE%\develop`.
  - Añadir `%USERPROFILE%\develop\flutter\bin` al PATH del usuario, solo si lo confirmó, sin borrar las demás entradas. Para la terminal actual: `$env:Path = "$env:USERPROFILE\develop\flutter\bin;$env:Path"`.
  - Android Studio: `winget install -e --id Google.AndroidStudio`, o el instalador oficial.
  - El usuario completa el asistente e instala SDK Platform 36 y 37, Build-Tools, Command-line Tools, Platform-Tools, CMake y NDK. Se omite Emulator. Si Windows no reconoce el teléfono, instala también su controlador USB.
  - El usuario ejecuta `flutter doctor --android-licenses`, activa la depuración USB y autoriza este equipo en el teléfono.

- [ ] **Step 3: Comprobar el entorno.** Ejecutar `flutter --version`, `flutter doctor -v` y `flutter devices`.
  Expected: Flutter 3.50.1 u otra versión estable ≥ 3.44, Dart ≥ 3.12, sin problemas en Flutter ni en Android toolchain, y el teléfono en la lista. Comprobar que tenga API 24 o superior. Ignorar los avisos de Chrome y Visual Studio.

- [ ] **Step 4: Crear el proyecto.** Comprobar antes que la raíz solo contenga `.git`, `docs` y, si existe, `design`. Si hay otros archivos, parar y consultar al usuario.

```powershell
flutter create --empty --platforms=android --org com.maxituner --project-name maxi_tuner .
flutter pub add "record:>=7.2.0 <7.3.0" "permission_handler:^13.0.2"
flutter pub add --dev fake_async
```

Expected: los tres comandos terminan sin errores, `docs/` no cambia y existe `pubspec.lock`.

- [ ] **Step 5: Configurar Android.**
  - En `build.gradle.kts`, los valores de SDK de Global Constraints con `maxOf(...)`. Comprobar que `applicationId` sea `com.maxituner.maxi_tuner` y conservar la firma de depuración de la plantilla para release.
  - En el manifiesto de `main`, `android:label="Maxi Tuner"` y solo el permiso `android.permission.RECORD_AUDIO`. No cambiar los manifiestos de debug y profile.
  - En `MainActivity.onCreate`, después de `super.onCreate`, añadir `window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)`.

- [ ] **Step 6: Comprobar que compila.** Ejecutar `flutter analyze` y `flutter build apk --debug`.
  Expected: "No issues found!" y `Built build\app\outputs\flutter-apk\app-debug.apk`. Si falla por AGP, Gradle o Kotlin, diagnosticar la causa y mantener la configuración de la plantilla siempre que sea posible. Si hay que cambiar versiones fijadas aquí, consultar al usuario.

- [ ] **Step 7: Ejecutarla en el teléfono, con confirmación del usuario.** `flutter run --debug -d <deviceId>`.
  Expected: se abre "Maxi Tuner" y la pantalla sigue encendida después del tiempo de apagado configurado.

- [ ] **Step 8: Crear `docs/device-testing.md`.** Anotar las versiones de Flutter, Dart, `record` y `permission_handler`, el modelo del teléfono y su versión de Android. No incluir el número de serie.

- [ ] **Step 9: Avisar a la sesión de UI y al usuario.** Enviar a la sesión de UI la ruta completa de `flutter\bin`, la versión de Flutter y los resultados de `flutter analyze` y `flutter test`. Si `flutter test` falla solo porque no existe `test/`, indicarlo; no hace falta crear una prueba. Antes de avisar, hacer el commit de la tarea e incluir la rama y el hash en el mensaje.

- [ ] **Step 10: Añadir Cabin** (adelantado de la Tarea 6, para no retrasar la UI).
  - Descargar `fonts/TTF/Cabin-Regular.ttf`, `fonts/TTF/Cabin-Bold.ttf` y `OFL.txt` del repositorio oficial `impallari/Cabin`. **Leer ese `OFL.txt` antes de añadir nada al proyecto.** La copia de Google Fonts indica SIL OFL 1.1, pero no reemplaza esta comprobación.
  - Si permite distribuir la fuente con la app, guardar los tres archivos en `assets/fonts/`. En `pubspec.yaml`, declarar la familia `Cabin` con pesos 400 y 700, y `assets/fonts/OFL.txt` como asset. No usar `google_fonts`. Si no lo permite, o los archivos no son estáticos, parar y coordinarlo con la sesión de UI.
  - Comprobar si los archivos incluyen U+266F. La sesión de UI informó de que no, así que ella dibuja el ♯.
  - Anotar en `docs/device-testing.md` el origen y el commit exacto del repositorio. Run: `flutter pub get` y `flutter build apk --debug`. Expected: ambos terminan sin errores, y el APK contiene las dos fuentes y `OFL.txt`. Hacer un commit y avisar a la sesión de UI con la rama y el hash.

---

### Task 2: Notas, ventanas y YIN

**Files:**
- Create: `lib/core/music/notes.dart`, `lib/core/pitch/window_assembler.dart`, `lib/core/pitch/yin_pitch_detector.dart`
- Test: `test/core/music/notes_test.dart`, `test/core/pitch/window_assembler_test.dart`, `test/core/pitch/yin_pitch_detector_test.dart`
- Create: `test/support/signals.dart`

**Interfaces:**
- Produces:

```dart
// notes.dart
double midiToFrequency(int midi);
int nearestMidi(double frequencyHz);
double centsBetween(double frequencyHz, double referenceHz); // 1200 * log2(f / ref)
String noteName(int midi); // C, C#, D, D#, E, F, F#, G, G#, A, A#, B
int noteOctave(int midi);  // A4 = 69

// window_assembler.dart
class AudioWindow { final Float64List samples; final int sampleRate; }
class WindowAssembler {
  List<AudioWindow> add(Float64List samples, int sampleRate); // si cambia la frecuencia, se vacía antes
  void reset();
}

// yin_pitch_detector.dart
class PitchEstimate { final double frequencyHz; final double confidence; }
class PitchAnalysis { final double levelDbfs; final PitchEstimate? estimate; }
typedef WindowAnalyzer = Future<PitchAnalysis> Function(AudioWindow window);
class YinPitchDetector { // valores por defecto de Global Constraints
  const YinPitchDetector();
  PitchAnalysis analyze(AudioWindow window);
}

// test/support/signals.dart
Float64List tone(double hz, int sampleRate, int length,
    {List<double> amps = const [1], double peak = 0.5, double phase = 0});
Float64List whiteNoise(int seed, int length, {double peak = 0.3});
```

Las clases de datos tienen constructores `const` con parámetros con nombre y obligatorios. En `tone`, el armónico `h` (desde 1) tiene amplitud `peak * amps[h-1] / sum(amps)` y fase `h * phase`.

- [ ] **Step 1: Escribir las pruebas de notas y ventanas.**

```dart
test('maps notes, octaves and cents', () {
  expect(midiToFrequency(69), closeTo(440, 1e-9));
  expect(nearestMidi(108.5), 45);
  expect(centsBetween(108.5, midiToFrequency(45)), closeTo(-23.77, 0.01));
  expect(centsBetween(midiToFrequency(70), 440), closeTo(100, 1e-9));
  expect('${noteName(59)}${noteOctave(59)}', 'B3');
  expect('${noteName(60)}${noteOctave(60)}', 'C4');
  expect(noteName(70), 'A#');
  expect(nearestMidi(440 * pow(2, 49 / 1200)), 69);
  expect(nearestMidi(440 * pow(2, 51 / 1200)), 70);
});

test('overlaps windows regardless of block size', () {
  final input = Float64List.fromList(List.generate(8192, (i) => i.toDouble()));
  for (final block in [1, 777, 2048, 8192]) {
    final assembler = WindowAssembler();
    final windows = <AudioWindow>[];
    for (var i = 0; i < input.length; i += block) {
      windows.addAll(assembler.add(
          Float64List.sublistView(input, i, min(i + block, input.length)), 44100));
    }
    expect(windows.map((w) => w.samples.first), [0, 2048, 4096], reason: '$block');
    expect(windows.map((w) => w.samples.length), everyElement(4096));
    expect(windows.first.samples.last, 4095); // las ventanas anteriores no se sobrescriben
  }
});

test('keeps window duration and never mixes sample rates', () {
  final assembler = WindowAssembler();
  expect(assembler.add(Float64List(4000), 44100), isEmpty);
  expect(assembler.add(Float64List(4457), 48000), isEmpty);
  final windows = assembler.add(Float64List(1), 48000);
  expect(windows.single.samples.length, 4458); // round(4096 * 48000 / 44100)
  expect(windows.single.sampleRate, 48000);
  assembler.reset();
  expect(assembler.add(Float64List(4457), 48000), isEmpty);
});
```

- [ ] **Step 2: Comprobar que fallan.** Run: `flutter test test/core/music test/core/pitch/window_assembler_test.dart`. Expected: FAIL porque faltan las funciones y clases.

- [ ] **Step 3: Implementar `notes.dart` y `window_assembler.dart`.** Los tamaños de ventana y avance son `round(4096 * rate / 44100)` y `round(2048 * rate / 44100)`.

- [ ] **Step 4: Comprobar que pasan** con el comando del paso 2.

- [ ] **Step 5: Crear `signals.dart` y las pruebas de YIN.**

```dart
PitchAnalysis run(Float64List samples, int rate) => const YinPitchDetector()
    .analyze(AudioWindow(samples: samples, sampleRate: rate));
int windowLength(int rate) => (4096 * rate / 44100).round();

const spectra = {
  'pure': [1.0],
  'harmonic': [1.0, 0.6, 0.4, 0.25],
  'weak fundamental': [0.1, 1.0, 0.8, 0.5],
};

for (final rate in [44100, 48000]) {
  for (final MapEntry(key: name, value: amps) in spectra.entries) {
    test('meets accuracy: $name at $rate Hz', () {
      for (var hz = 50.0; hz <= 1400; hz *= pow(2, 37 / 1200)) {
        for (final phase in [0.0, 0.7, 1.9]) {
          final result =
              run(tone(hz, rate, windowLength(rate), amps: amps, phase: phase), rate).estimate;
          expect(result, isNotNull, reason: '$hz Hz, phase $phase');
          expect(centsBetween(result!.frequencyHz, hz).abs(),
              lessThanOrEqualTo(hz <= 700 ? 1 : 3), reason: '$hz Hz, phase $phase');
          expect(result.confidence, inInclusiveRange(0.85, 1));
        }
      }
    });
  }

  test('rejects out-of-range tones at $rate Hz', () {
    for (final hz in [30.0, 40.0, 48.0, 1500.0, 2000.0, 3000.0, 5000.0]) {
      expect(run(tone(hz, rate, windowLength(rate)), rate).estimate, isNull, reason: '$hz Hz');
    }
  });
}

test('accepts both range limits', () {
  for (final hz in [50.0, 1400.0]) {
    expect(run(tone(hz, 44100, 4096), 44100).estimate, isNotNull, reason: '$hz Hz');
  }
});

test('rejects silence, DC, quiet input and noise', () {
  expect(run(Float64List(4096), 44100).estimate, isNull);
  expect(run(Float64List(4096)..fillRange(0, 4096, 0.5), 44100).estimate, isNull);
  expect(run(tone(110, 44100, 4096, peak: 0.0001), 44100).estimate, isNull);
  for (var seed = 1; seed <= 100; seed++) {
    expect(run(whiteNoise(seed, 4096), 44100).estimate, isNull, reason: 'seed $seed');
  }
});

test('ignores a DC offset and reports RMS level', () {
  final samples = tone(110, 44100, 4096);
  for (var i = 0; i < samples.length; i++) {
    samples[i] += 0.3;
  }
  final result = run(samples, 44100);
  expect(centsBetween(result.estimate!.frequencyHz, 110).abs(), lessThan(1));
  expect(result.levelDbfs, closeTo(-9.03, 0.1));
});
```

- [ ] **Step 6: Comprobar que fallan.** Run: `flutter test test/core/pitch/yin_pitch_detector_test.dart`. Expected: FAIL porque falta `YinPitchDetector`.

- [ ] **Step 7: Implementar `YinPitchDetector.analyze` sin modificar las muestras de entrada.** Una versión temporal de este algoritmo en Node, con las mismas señales, tuvo errores máximos de 0,05 cents hasta 700 Hz y 0,27 cents por encima:
  1. Restar la media y calcular el RMS en dBFS. El nivel devuelto siempre es finito, con un mínimo de -120. Si es menor que -60, no hay estimación.
  2. `maxLag = ceil(rate / 50) + 1` y `W = length - (maxLag + 1)`. Si `W <= 0`, no hay estimación. Usar el mismo `W` para todos los desplazamientos.
  3. Calcular `d[t] = Σ(i < W) (s[i] - s[i+t])²` y `c[t] = d[t] * t / Σ(j=1..t) d[j]` para `t` de 1 a `maxLag + 1`. Si la suma es 0, `c[t] = 1`.
  4. **Buscar desde `t = 2`, no desde el límite de 1400 Hz**, el primer `t <= maxLag` con `c[t] < 0.15`. Avanzar mientras `c[t+1] < c[t]`. Si se supera `maxLag` sin encontrar un mínimo, no hay estimación. Empezar en el límite hace que 2000 Hz se detecte como 1000 Hz.
  5. Interpolar con una parábola sobre `d` (no sobre `c`), usando `t-1`, `t` y `t+1`. El ajuste es 0 si la curvatura no es positiva, y se limita a ±1. `f = rate / (t + ajuste)`.
  6. Rechazar `f` fuera de 50–1400 Hz, con una tolerancia de 1 cent abajo y 3 arriba para el error numérico. No seguir buscando otro mínimo. La confianza es `(1 - c[t])`, limitada a 0–1.

  Se pueden calcular `d` y `c` a medida que avanza la búsqueda y parar al encontrar el mínimo.

- [ ] **Step 8: Comprobar que todo pasa.** Run: `flutter test` y `flutter analyze`. Expected: "All tests passed!" y "No issues found!". Hacer un commit de los archivos de la tarea.

---

### Task 3: Contrato con la UI y estabilización

**Files:**
- Create: `lib/core/tuner/tuner_contract.dart`, `lib/core/tuner/fake_tuner_controller.dart`, `lib/core/tuner/reading_stabilizer.dart`
- Test: `test/core/tuner/fake_tuner_controller_test.dart`, `test/core/tuner/reading_stabilizer_test.dart`

**Interfaces:**
- Consumes: `PitchEstimate` y las funciones de `notes.dart`.
- Produces: todos los tipos de la sección 7 del spec, con los mismos nombres y campos, en `tuner_contract.dart`. Los estados y `TunerReading` tienen constructores `const`. `TunerPermissionRequired`, `TunerListening` y `TunerReading` usan parámetros con nombre; `TunerError` recibe `reason` como parámetro posicional. En `TunerListening`, ambos parámetros son opcionales. No se redefine `==`.

```dart
class FakeTunerController implements TunerController {
  FakeTunerController([TunerState initial = const TunerStarting()]);
  final List<String> calls; // p. ej., ['start', 'retry']
  void emit(TunerState state);
}

class ReadingStabilizer {
  TunerReading? get reading;
  void addEstimate(PitchEstimate estimate, Duration now);
  void addMiss(Duration now); // ventana sin estimación
  void tick(Duration now);    // null si now - última aceptada >= 300 ms
  void reset();
}
```

- [ ] **Step 1: Escribir las pruebas.** La del controlador falso comprueba que `emit` actualice `state` y que cada método del contrato añada su nombre a `calls`. Para el estabilizador:

```dart
late ReadingStabilizer s;
late int ms;
void feed(double hz, [double confidence = 0.9]) {
  ms += 46;
  s.addEstimate(PitchEstimate(frequencyHz: hz, confidence: confidence),
      Duration(milliseconds: ms));
}
double shifted(double hz, double cents) => hz * pow(2, cents / 1200);
setUp(() { s = ReadingStabilizer(); ms = 0; });

test('needs two consecutive compatible windows', () {
  feed(110);
  expect(s.reading, isNull);
  s.addMiss(Duration(milliseconds: ms += 46));
  feed(110);
  expect(s.reading, isNull);
  feed(220);
  expect(s.reading, isNull);
  feed(220);
  expect(s.reading!.midiNote, 57);
});

test('uses the median of five and the latest accepted metadata', () {
  for (final hz in [109.0, 110.0, 111.0, 110.5, 109.5, 110.2]) {
    feed(hz, hz == 110.2 ? 0.95 : 0.9);
  }
  expect(s.reading!.frequencyHz, closeTo(110.2, 1e-9));
  expect(s.reading!.cents, closeTo(centsBetween(110.2, 110), 1e-9));
  expect(s.reading!.confidence, 0.95);
  expect(s.reading!.timestamp, Duration(milliseconds: ms));
});

test('averages the middle pair for an even number of values', () {
  feed(109);
  feed(110);
  expect(s.reading!.frequencyHz, closeTo(109.5, 1e-9));
});

test('ignores short octave jumps but accepts a real change on the third', () {
  feed(110); feed(110);
  feed(220); feed(220);
  expect(s.reading!.midiNote, 45);
  feed(110); // interrumpe el cambio
  feed(220); feed(220);
  expect(s.reading!.midiNote, 45);
  feed(220);
  expect(s.reading!.midiNote, 57);
  expect(s.reading!.frequencyHz, closeTo(220, 1e-9));
});

test('a miss interrupts a note change', () {
  feed(110); feed(110); feed(220); feed(220);
  s.addMiss(Duration(milliseconds: ms += 46));
  feed(220);
  expect(s.reading!.midiNote, 45);
});

test('applies hysteresis near the boundary', () {
  feed(440); feed(440);
  for (var i = 0; i < 5; i++) { feed(shifted(440, 58)); }
  expect(s.reading!.midiNote, 69);
  expect(s.reading!.cents, closeTo(58, 0.01));
  for (var i = 0; i < 3; i++) { feed(shifted(440, 62)); }
  expect(s.reading!.midiNote, 70);
  expect(s.reading!.cents, closeTo(-38, 0.01));
  for (var i = 0; i < 5; i++) { feed(shifted(440, 45)); }
  expect(s.reading!.midiNote, 70);
});

test('incompatible estimates cannot keep an old reading', () {
  feed(110); feed(110); // última aceptada: 92 ms
  for (final hz in [220.0, 330.0, 500.0, 220.0, 330.0, 500.0]) { feed(hz); }
  s.tick(const Duration(milliseconds: 391));
  expect(s.reading, isNotNull);
  s.tick(const Duration(milliseconds: 392));
  expect(s.reading, isNull);
  feed(110);
  expect(s.reading, isNull); // la confirmación empieza de nuevo
});
```

- [ ] **Step 2: Comprobar que fallan.** Run: `flutter test test/core/tuner`. Expected: FAIL porque faltan los tipos.

- [ ] **Step 3: Implementar los tres archivos.** Reglas del estabilizador:
  - `addEstimate` y `addMiss` no comprueban los 300 ms; solo lo hace `tick`. `PitchPipeline` llama a `tick` antes de procesar cada ventana.
  - Las mediciones pendientes son compatibles si la diferencia entre la más baja y la más alta es menor que 50 cents. Si una nueva no es compatible, pasa a ser la única pendiente. Hacen falta 2 para la primera lectura y 3 para cambiar de nota.
  - Si la diferencia con la **nota mostrada** (no con la mediana) es de hasta 60 cents, se acepta la medición y se borran las pendientes. `addMiss` también las borra.
  - Al confirmar, las mediciones pendientes forman la nueva mediana, y la nota es la más cercana a ella. Después, la nota solo cambia con otra confirmación.

- [ ] **Step 4: Comprobar que todo pasa.** Run: `flutter test` y `flutter analyze`. Expected: "All tests passed!" y "No issues found!".

- [ ] **Step 5: Avisar a la sesión de UI** de que ya puede usar `tuner_contract.dart` y `FakeTunerController`. Explicar el ajuste 2 y que la pantalla será `TunerScreen({required TunerController controller})`, en `lib/ui/tuner_screen.dart`. Antes de avisar, hacer el commit de la tarea e incluir la rama y el hash.

---

### Task 4: Decodificación PCM y captura con `record`

**Files:**
- Create: `lib/core/audio/audio_source.dart`, `lib/core/audio/pcm16_decoder.dart`, `lib/core/audio/record_audio_source.dart`
- Test: `test/core/audio/pcm16_decoder_test.dart`, `test/core/audio/record_audio_source_test.dart`

**Interfaces:**
- Produces:

```dart
// audio_source.dart
sealed class AudioEvent {}
class AudioData extends AudioEvent { final Float64List samples; final int sampleRate; }
class AudioInterrupted extends AudioEvent {}
class AudioResumed extends AudioEvent {}
class AudioFailed extends AudioEvent { final Object error; }

abstract interface class AudioSource {
  /// Stream de una suscripción para esta captura. Guarda los eventos hasta que
  /// alguien lo escuche. Si se cierra sin llamar a stop(), la captura terminó sola.
  Future<Stream<AudioEvent>> start();
  Future<void> stop(); // se puede repetir y libera el micrófono
  Future<void> dispose();
}

// pcm16_decoder.dart
class Pcm16Decoder {
  Float64List add(Uint8List bytes, {required int channels});
  void reset();
}

// record_audio_source.dart
class RecordAudioSource implements AudioSource {
  RecordAudioSource({AudioRecorder? recorder,
      AndroidAudioSource androidSource = AndroidAudioSource.unprocessed});
  RecordConfig get effectiveConfig; // antes de iniciar, la solicitada
}
```

Los eventos tienen constructores `const` con parámetros con nombre.

- [ ] **Step 1: Escribir las pruebas del decodificador.**

```dart
test('decodes little-endian extremes', () {
  final out = Pcm16Decoder().add(
      Uint8List.fromList([0x00, 0x80, 0xff, 0x7f, 0x00, 0x00]), channels: 1);
  expect(out, [-1.0, 32767 / 32768, 0.0]);
});

test('joins samples split at any byte', () {
  final bytes = Uint8List.fromList([0x00, 0x40, 0x00, 0xc0, 0x00, 0x20]);
  for (final size in [1, 2, 3, 5]) {
    final decoder = Pcm16Decoder();
    final out = <double>[];
    for (var i = 0; i < bytes.length; i += size) {
      out.addAll(decoder.add(
          Uint8List.sublistView(bytes, i, min(i + size, bytes.length)), channels: 1));
    }
    expect(out, [0.5, -0.5, 0.25], reason: 'size $size');
  }
});

test('averages channels; reset and channel changes drop partial frames', () {
  final decoder = Pcm16Decoder();
  expect(decoder.add(Uint8List.fromList([0x00, 0x40, 0x00]), channels: 2), isEmpty);
  expect(decoder.add(Uint8List.fromList([0x00]), channels: 2), [0.25]);
  decoder.add(Uint8List.fromList([0x7f]), channels: 1);
  decoder.reset();
  expect(decoder.add(Uint8List.fromList([0x00, 0x40]), channels: 1), [0.5]);
  decoder.add(Uint8List.fromList([0x7f]), channels: 1);
  expect(decoder.add(Uint8List.fromList([0x00, 0x40, 0x00, 0x40]), channels: 2), [0.5]);
});
```

- [ ] **Step 2: Escribir las pruebas de `RecordAudioSource`.** Usar un `FakeRecorder` que implemente `AudioRecorder`, con `noSuchMethod` para lo que no se usa. Registra el orden de las llamadas y permite controlar `startStream`, los bytes, los estados, los errores y el aviso de configuración. Pruebas y resultados esperados:
  - `requests the configured raw stream`: comprueba todos los valores de la tabla de la sección 6 del spec, incluidos `streamBufferSize == null` y `audioRouteChange == AudioRouteChangeMode.follow`. `setOnConfigChanged` y la suscripción a `onStateChanged()` ocurren antes de `startStream`.
  - `uses requested config when no callback fires`: los datos salen con 44100 Hz.
  - `uses config reported before startStream resolves` y `uses config changed during capture`: con 48000 Hz y 2 canales, `AudioData` tiene `sampleRate == 48000` y las muestras son el promedio de ambos canales. Un cambio durante la captura descarta los bytes incompletos, y un aviso con `device: null` no falla.
  - `maps pause and resume`: los estados `record`, `pause`, `pause`, `record` producen solo `[AudioInterrupted, AudioResumed]`. Los bytes incompletos se descartan al pausar.
  - `maps stream errors`: un error del stream de audio o del de estados produce un único `AudioFailed` con ese error.
  - `closes when platform ends capture`: si termina el stream de audio, también termina el de eventos.
  - `cleans up a failed start`: si `startStream` falla, `start()` propaga ese error, llama a `recorder.stop()` y cancela las suscripciones. Un nuevo `start()` funciona.
  - `stop is idempotent and silences late data`: dos llamadas a `stop()` no fallan, se cancelan las suscripciones, y los datos, estados o cambios de configuración posteriores no producen eventos. Una segunda captura vuelve a la configuración solicitada.
  - `dispose releases the recorder`: llama a `stop()` si hay una captura activa, y después a `recorder.dispose()`, una sola vez.

- [ ] **Step 3: Comprobar que fallan.** Run: `flutter test test/core/audio`. Expected: FAIL porque faltan los tipos.

- [ ] **Step 4: Implementar los tres archivos.** Antes, comprobar las firmas en el código fuente de la versión de `record` fijada en `pubspec.lock`. Si alguna es distinta de la documentada, adaptar solo `RecordAudioSource`. Cada captura usa su propio `StreamController<AudioEvent>` de una suscripción. Las funciones de la captura anterior se ignoran. `stop()` cancela las suscripciones a `record`, cierra el stream de eventos sin esperar a que lo consuman y llama a `recorder.stop()`.

- [ ] **Step 5: Comprobar que todo pasa.** Run: `flutter test` y `flutter analyze`. Expected: "All tests passed!" y "No issues found!". Hacer un commit de los archivos de la tarea.

---

### Task 5: Pipeline y motor del afinador

**Files:**
- Create: `lib/core/tuner/audio_queue.dart`, `lib/core/tuner/pitch_pipeline.dart`, `lib/core/tuner/microphone_permission.dart`, `lib/core/tuner/permission_handler_permission.dart`, `lib/core/tuner/tuner_engine.dart`
- Test: `test/core/tuner/audio_queue_test.dart`, `test/core/tuner/pitch_pipeline_test.dart`, `test/core/tuner/tuner_engine_test.dart`

**Interfaces:**
- Consumes: `AudioSource`, `AudioData`, `WindowAssembler`, `WindowAnalyzer`, `YinPitchDetector`, `ReadingStabilizer` y el contrato.
- Produces:

```dart
class AudioQueue { // límite: 250 ms de audio
  void add(AudioData data);
  ({AudioData data, bool discontinuity})? take();
  void clear();
}

class PitchPipeline {
  PitchPipeline({WindowAnalyzer? analyzer}); // por defecto, YinPitchDetector
  TunerReading? get reading;
  double? get levelDbfs;
  /// true si analizó al menos una ventana y no hubo un reset() mientras tanto.
  Future<bool> process(AudioData data, Duration now, {bool discontinuity = false});
  bool tick(Duration now); // true si desaparece la lectura
  void reset();
}

enum MicrophonePermissionStatus { granted, denied, permanentlyDenied }
abstract interface class MicrophonePermission {
  Future<MicrophonePermissionStatus> check();   // sin mostrar un diálogo
  Future<MicrophonePermissionStatus> request();
  Future<void> openSettings();
}
class PermissionHandlerPermission implements MicrophonePermission {}

class TunerEngine implements TunerController {
  TunerEngine({required AudioSource source, required MicrophonePermission permission,
      PitchPipeline? pipeline, Duration Function()? clock}); // por defecto, Stopwatch
}
```

- [ ] **Step 1: Escribir las pruebas de la cola y el pipeline.**
  - `drops oldest blocks above 250 ms`: con tres bloques de 4410 muestras a 44100 Hz (100 ms cada uno), se descarta el primero. El primer `take()` devuelve el segundo bloque con `discontinuity == true`; el siguiente devuelve el tercero con `false`, y el último, `null`.
  - `keeps a single oversized block`: un único bloque de 500 ms no se descarta y `discontinuity == false`.
  - `clear forgets discontinuity`: después de `clear()`, un bloque nuevo tiene `discontinuity == false`.
  - `finds A2 from arbitrary blocks`: 1 segundo de 110 Hz en bloques de 777 muestras produce la nota 45, con menos de 1 cent de error y un nivel distinto de null.
  - `never shows a stable reading for noise or out-of-range tones`: 1 segundo de ruido (semillas 1–5) y tonos de 40, 1500 y 2000 Hz. `reading` es null después de cada bloque.
  - `a discontinuity resets windows but keeps the reading`: con una lectura, procesar 2048 muestras con `discontinuity: true` devuelve `false` y conserva la lectura.
  - `a sample-rate change resets windows and reading`: al pasar de 44100 a 48000 Hz, un bloque corto deja `reading` en null.
  - `reset discards an analysis in progress`: se controla el análisis con un `Completer`. Si se llama a `reset()` antes de que termine, `process` devuelve `false`, y `reading` y `levelDbfs` siguen en null.

- [ ] **Step 2: Comprobar que fallan.** Run: `flutter test test/core/tuner/audio_queue_test.dart test/core/tuner/pitch_pipeline_test.dart`. Expected: FAIL porque faltan los tipos.

- [ ] **Step 3: Implementar la cola y el pipeline, y comprobar que pasan** con el mismo comando. El pipeline usa el `now` recibido para todas las ventanas de un bloque, llama a `tick(now)` antes de procesar cada una y no permite llamadas simultáneas a `process`. Un contador que aumenta con `reset()` permite detectar los análisis antiguos. Un cambio de frecuencia reinicia las ventanas y la estabilización sin aumentar el contador.

- [ ] **Step 4: Escribir las pruebas del motor.** Usar un `FakeAudioSource` y un `FakePermission` cuyos métodos se puedan completar a mano. Los tiempos se controlan con `fakeAsync`, usando `clock: () => async.elapsed`. Pruebas y resultados esperados:
  - `start requests permission only when needed`: si `check()` devuelve `granted`, no llama a `request()`. Si no, lo llama una vez. Tras concederlo, pasa de `TunerStarting` a `TunerListening(null)`. Un segundo `start()` no tiene efecto.
  - `maps the first denial`: `denied` da `openSettings: false`; `permanentlyDenied` da `true`. La fuente no se inicia.
  - `a second denial offers Settings`: si `start()` y luego `retry()` reciben `denied`, el estado es `TunerPermissionRequired(openSettings: true)`.
  - `retry after granting starts listening` y `openSettings delegates once`.
  - `resume only checks permission`: nunca llama a `request()`. Si ya está concedido, empieza a escuchar; si sigue denegado, conserva el valor de `openSettings`. Si se revoca durante la pausa, muestra `openSettings: false`. Antes de `start()` o con una captura activa, no tiene efecto.
  - `publishes readings and clears stale ones`: con 1 segundo de 110 Hz, llega a la nota 45. Si dejan de llegar datos, `reading` pasa a null como máximo 400 ms después de la última ventana aceptada, sin salir de `TunerListening`.
  - `interruption clears the reading and recovers`: con una lectura activa, `AudioInterrupted` lleva a `TunerInterrupted`, y `AudioResumed`, a `TunerListening` sin lectura ni nivel. Los datos recibidos durante la interrupción se ignoran. `retry()` durante la interrupción detiene la captura e inicia otra.
  - `maps capture failures`: un error en `start()`, `AudioFailed` y el cierre inesperado del stream dan `startFailed`, `streamFailed` y `streamEnded`. En los tres casos se llama a `source.stop()`. Después de 10 segundos no hay reintentos automáticos, pero `retry()` y `pause()` seguido de `resume()` permiten volver a escuchar. Un error en `source.stop()` no bloquea las siguientes operaciones.
  - `pause stops capture and clears the reading`: termina en `TunerStarting`, y `resume()` empieza sin lectura. Si faltaba el permiso, conserva `TunerPermissionRequired`.
  - `granting permission in background does not start capture`: se llama a `pause()` mientras `request()` está pendiente y luego se concede. `source.start()` no se llama hasta `resume()`.
  - `pause during source.start leaves nothing active`: al completar `source.start()` después de `pause()`, la captura se detiene y nunca se publica `TunerListening`. Con `pause()` seguido de `resume()` antes de completarlo, queda una sola captura activa.
  - `a late analysis cannot overwrite pause`: un análisis controlado con `Completer` termina después de `pause()`. El estado sigue siendo `TunerStarting`.
  - `serializes repeated calls`: llamadas repetidas de `retry`, `pause` y `resume` sin esperar nunca producen más de una captura activa (`maxActive == 1`).
  - `dispose is safe at any time`: durante `request()`, `source.start()` o un análisis, y también si se llama dos veces, no hay excepciones, notificaciones posteriores ni capturas activas. `source.dispose()` se llama una vez. Las demás llamadas posteriores no tienen efecto.

- [ ] **Step 5: Comprobar que fallan.** Run: `flutter test test/core/tuner/tuner_engine_test.dart`. Expected: FAIL porque falta `TunerEngine`.

- [ ] **Step 6: Implementar los permisos y `TunerEngine`.**
  - `PermissionHandlerPermission` usa `Permission.microphone.status`, `.request()` y `openAppSettings()`. `granted`, `limited` y `provisional` equivalen a `granted`; `permanentlyDenied` y `restricted`, a `permanentlyDenied`.
  - Una cadena de `Future` ejecuta las operaciones en orden y sigue funcionando si una falla. `pause()`, `resume()` y `dispose()` cambian enseguida el indicador de primer plano o de cierre, antes de entrar en la cadena. `start()` y `retry()` lo comprueban después de cada `await`. Las operaciones programadas comprueban el estado actual al ejecutarse, así que una pausa antigua no detiene la captura si la app ya volvió. `openSettings()` no entra en la cadena.
  - Los fallos de la captura también se procesan en la cadena, y se ignoran si pertenecen a una captura anterior.
  - Si se llama a `start()` en segundo plano, se recuerda la solicitud y `resume()` comprueba el permiso. `retry()` no hace nada antes de `start()`, en segundo plano o si la captura funciona.
  - Al detener la captura, en este orden: invalidar la sesión actual, vaciar la cola, reiniciar el pipeline, cancelar el temporizador y la suscripción, y llamar a `source.stop()`.
  - Un solo proceso asíncrono consume la cola. `now` es el momento en que llega el bloque. Después de cada bloque usa `await Future<void>.delayed(Duration.zero)`, para que lleguen los datos pendientes y la cola pueda descartar los atrasados. Solo publica si `process` devuelve `true` y la sesión sigue siendo la actual. Si el análisis lanza una excepción, se trata como `streamFailed`.
  - Mientras escucha, un temporizador llama a `tick` cada 100 ms y publica el cambio si devuelve `true`.

- [ ] **Step 7: Comprobar que todo pasa.** Run: `flutter test` y `flutter analyze`. Expected: "All tests passed!" y "No issues found!". Hacer un commit de los archivos de la tarea.

---

### Task 6: App, ciclo de vida y configuración visual de Android

**Files:**
- Create: `lib/app.dart`, `values-v31/styles.xml` y `values-night-v31/styles.xml` en `android/app/src/main/res/`
- Modify: `lib/main.dart`, `AndroidManifest.xml` de `main`, y los temas y `launch_background.xml` existentes en `android/app/src/main/res/`
- Test: `test/app_test.dart`

**Interfaces:**
- Consumes: `TunerController`, `TunerEngine`, `RecordAudioSource`, `PermissionHandlerPermission`, `FakeTunerController` y `notes.dart`.
- Produces:

```dart
class MaxiTunerApp extends StatefulWidget { // se encarga de cerrar el controlador
  const MaxiTunerApp({super.key, required this.createController, required this.buildHome});
  final TunerController Function() createController;
  final Widget Function(TunerController controller) buildHome;
}
class PlaceholderScreen extends StatelessWidget { // provisional, hasta la Tarea 8
  const PlaceholderScreen({super.key, required this.controller});
  final TunerController controller;
}
```

- [ ] **Step 1: Escribir las pruebas de widgets.**
  - `forwards lifecycle`: al crear la app, `calls == ['start']`. `inactive` no añade llamadas. La secuencia `inactive`, `hidden`, `paused`, `hidden`, `inactive`, `resumed` añade al menos un `pause` y termina con un único `resume`. Al quitar el widget, se añade un único `dispose`. Reconstruir la app no crea otro controlador.
  - `placeholder covers every state`: con `TunerListening` y A2 a -24 cents se ve `A2` y `-24 cents`. Sin lectura se ve `Toca una cuerda`. `TunerPermissionRequired` muestra `Permitir micrófono` (llama a `retry`) si `openSettings` es `false`, y `Abrir Ajustes` (llama a `openSettings`) si es `true`. `TunerInterrupted` y `TunerError` muestran `Reintentar` (llama a `retry`). `TunerStarting` muestra `Iniciando…`.

- [ ] **Step 2: Comprobar que fallan.** Run: `flutter test test/app_test.dart`. Expected: FAIL porque falta `MaxiTunerApp`.

- [ ] **Step 3: Implementar `app.dart` y `main.dart`.** Usar `WidgetsBindingObserver`: `hidden` y `paused` llaman a `pause()`, y `resumed`, a `resume()`. `main.dart` llama a `WidgetsFlutterBinding.ensureInitialized()` y crea `TunerEngine` con las implementaciones reales y `PlaceholderScreen`.

- [ ] **Step 4: Configurar la orientación y el fondo de inicio**, definidos en el [diseño de UI](../specs/2026-11-29-ui-design.md) aprobado. Cabin se añade en la Tarea 1.
  - **Orientación:** añadir `android:screenOrientation="portrait"` a `MainActivity` en el manifiesto.
  - **Fondo de inicio `#CFE0EA`:** usarlo en los temas `LaunchTheme` y `NormalTheme`, tanto en modo claro como oscuro, y en los archivos `launch_background.xml` que existan. Para Android 12 o posterior, definir también `android:windowSplashScreenBackground` en `values-v31` y `values-night-v31`, conservando los demás valores de los temas.

- [ ] **Step 5: Comprobar que todo pasa y compila.** Run: `flutter test`, `flutter analyze` y `flutter build apk --debug`. Expected: "All tests passed!", "No issues found!" y el APK creado. En la Tarea 7, comprobar en el teléfono que la pantalla quede en vertical y que el fondo de inicio sea el mismo con el tema claro y el oscuro. Hacer un commit de los archivos de la tarea.

---

### Task 7: Diagnóstico y primera prueba en el teléfono

**Files:**
- Create: `lib/diagnostics/main_diagnostics.dart`, `lib/diagnostics/diagnostics_metrics.dart`
- Test: `test/diagnostics/diagnostics_metrics_test.dart`
- Modify: `docs/device-testing.md` y, según los resultados, la fuente predeterminada de `record_audio_source.dart`
- Create, solo si hace falta: `lib/core/pitch/isolate_window_analyzer.dart` y su prueba

**Interfaces:**
- Consumes: `MaxiTunerApp`, `AudioSource`, `WindowAnalyzer` y `TunerState`.
- Produces: `DiagnosticsMetrics`, con `recordBlock(Duration now)`, `recordAnalysis(Duration elapsed)`, `recordReading(TunerReading reading)`, `reset()`, y los getters `Duration maxBlockGap`, `Duration analysisP95` y `double readingsPerSecond`.

- [ ] **Step 1: Escribir las pruebas de las métricas, comprobar que fallan e implementarlas.**
  Run: `flutter test test/diagnostics`.
  - Con bloques a los 0, 50 y 210 ms, `maxBlockGap` es de 160 ms.
  - Con análisis de 1 a 100 ms, `analysisP95` es de 95 ms (el elemento `ceil(0.95 * n)` de la lista ordenada, contando desde 1).
  - Con 21 lecturas de marcas distintas, cada 50 ms desde 0 hasta 1000 ms, `readingsPerSecond` es 20. Las marcas repetidas cuentan una sola vez. Con menos de dos lecturas, es 0.
  - `reset()` pone los tres valores en 0.

- [ ] **Step 2: Crear `main_diagnostics.dart`.** Usa `MaxiTunerApp` y mide desde fuera, sin cambiar el motor: un `AudioSource` que envuelve al real mide los bloques, y un `WindowAnalyzer` que envuelve a YIN mide cada análisis con `Stopwatch`. Las lecturas se toman de `state`. Muestra:
  - El estado, la nota con octava, los Hz, los cents, la confianza, el nivel, las tres métricas y la estimación sin estabilizar.
  - La configuración efectiva: frecuencia de muestreo, canales y fuente.
  - Un selector con `unprocessed`, `voiceRecognition` y `mic`. Al cambiarlo, espera a que termine `dispose()` del motor anterior, crea otro y reinicia las métricas.
  - Botones para reiniciar las métricas y los de permiso y reintento de la pantalla provisional.

  Run: `flutter analyze` y `flutter test`. Expected: "No issues found!" y "All tests passed!".

- [ ] **Step 3: Instalar el diagnóstico, con confirmación del usuario.** Run: `flutter run --profile -d <deviceId> -t lib/diagnostics/main_diagnostics.dart`. Expected: empieza a escuchar tras conceder el permiso, la pantalla queda en vertical aunque se gire el teléfono, y el fondo de inicio es `#CFE0EA` con los temas claro y oscuro.

- [ ] **Step 4: Comparar las tres fuentes con el usuario.** Seguir las condiciones del punto 1 de "Pruebas en el teléfono" (sección 10 del spec). Reiniciar las métricas después de tocar cada cuerda, una vez que la lectura sea estable, y anotarlas a los 2 segundos, mientras siga sonando. En `docs/device-testing.md`, crear una tabla con una fila por **fuente y cuerda**: nota y octava, tiempo estable, lecturas por segundo, pausa máxima, p95, diferencia con el afinador de comparación, nivel y resultado. Anotar también la configuración efectiva de cada fuente. No marcar como aprobado nada que no se haya medido.
  Expected: al menos una fuente pasa con las seis cuerdas (nota y octava correctas, ≥ 2 s estables, ≥ 15 lecturas/s, pausas ≤ 150 ms y diferencia de hasta ±3 cents).

- [ ] **Step 5: Medir la demora** de la primera lectura con un video a cámara lenta y anotarla. El objetivo es de unos 300 ms. Si no se cumple, informar al usuario; esto por sí solo no obliga a pasar a B.

- [ ] **Step 6: Elegir la fuente.** De las que pasen, usar la de menor diferencia máxima en cents. Si la diferencia entre ellas es de hasta 1 cent, elegir la que mantenga la lectura durante más tiempo. Ponerla como predeterminada en `RecordAudioSource`, actualizar su prueba y anotar el motivo.
  - Si las pausas o la cantidad de lecturas no cumplen, comprobar en el código de `record` la unidad de `streamBufferSize`, ajustarlo y repetir las mediciones antes de descartar una fuente.
  - **Si ninguna pasa, parar.** Revisar si falla la captura o el detector, como indica "Cuándo pasar a B" en el spec, y mostrar los resultados al usuario. No escribir la captura en Kotlin sin un plan nuevo aprobado.

- [ ] **Step 7: Revisar el rendimiento.** Si el p95 es ≤ 4 ms en modo profile con la fuente elegida, anotarlo y pasar al paso siguiente. **Si es mayor**, crear:

```dart
class IsolateWindowAnalyzer {
  static Future<IsolateWindowAnalyzer> spawn();
  Future<PitchAnalysis> analyze(AudioWindow window); // compatible con WindowAnalyzer
  Future<void> dispose(); // se puede repetir; los análisis pendientes terminan con StateError
}
```

  Usar un isolate permanente, no uno por ventana. Escribir primero tres pruebas: que dé el mismo resultado que `YinPitchDetector` con 110 Hz y con silencio, que resuelva varias solicitudes en orden y que `dispose()` termine las pendientes con `StateError`. Si el isolate termina con un error, los análisis pendientes y los siguientes también deben terminar con error, para que el motor muestre `TunerError`. En `main.dart` y en el diagnóstico, crear el analizador antes de `runApp` y usarlo hasta que termine el proceso. Repetir la medición del paso 4 con la fuente elegida. El tiempo medido ahora incluye la comunicación con el isolate, así que el límite de 4 ms ya no se aplica, pero sí los demás criterios. Anotar ambos resultados.

- [ ] **Step 8: Comprobar que todo pasa.** Run: `flutter test` y `flutter analyze`. Expected: "All tests passed!" y "No issues found!". Hacer un commit y mostrar los resultados al usuario.

---

### Task 8: UI final, APK y pruebas de uso

**No empezar hasta que** la Tarea 7 haya pasado, exista `TunerScreen({required TunerController controller})` en `lib/ui/tuner_screen.dart` **y la sesión de UI avise de que el usuario aprobó la vista previa en el teléfono**. Que exista el archivo no significa que esté lista. Ejecutar antes `flutter analyze` y `flutter test`: todo debe pasar.

**Files:**
- Modify: `lib/main.dart`, `lib/app.dart`, `test/app_test.dart`, `docs/device-testing.md`
- Delete: `lib/diagnostics/`, `test/diagnostics/` (con operaciones de archivos, no con `git rm`)

**Interfaces:**
- Consumes: `TunerScreen` de la sesión de UI y `MaxiTunerApp`.

- [ ] **Step 1: Comprobar la pantalla.** Añadir a `app_test.dart` una prueba que muestre `TunerScreen` con cada estado del contrato, incluidos ambos valores de `openSettings`, los tres errores, y lecturas de -60, 0 y +60 cents. Expected: `tester.takeException()` es null en todos los casos. Los problemas de la pantalla los corrige la sesión de UI.

- [ ] **Step 2: Conectar `TunerScreen` en `main.dart`.** Eliminar `PlaceholderScreen`, sus pruebas y las carpetas de diagnóstico. Run: `flutter analyze` y `flutter test`. Expected: "No issues found!" y "All tests passed!". Buscar `diagnostics` y `PlaceholderScreen` en `lib/` y `test/`: no debe haber resultados.

- [ ] **Step 3: Generar el APK y revisar sus permisos.** Run:

```powershell
flutter build apk --release
$sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { "$env:LOCALAPPDATA\Android\Sdk" }
$aapt = Get-ChildItem "$sdk\build-tools\*\aapt2.exe" | Sort-Object { [version]($_.Directory.Name -replace '-.*') } | Select-Object -Last 1
& $aapt.FullName dump permissions build\app\outputs\flutter-apk\app-release.apk
```

  Expected: aparece `android.permission.RECORD_AUDIO` y no aparece `android.permission.INTERNET`. Anotar los permisos que aparezcan. Si hay otro que se le solicite al usuario, parar y buscar de dónde viene. Si hay otros que no se le solicitan, identificar su origen y explicárselos.

- [ ] **Step 4: Instalar la versión release, con confirmación del usuario.** Run: `flutter install --release -d <deviceId>`. Activar el modo avión y comprobar que la app abre y detecta las seis cuerdas.

- [ ] **Step 5: Hacer las pruebas de uso con el usuario en la versión release** y anotar cada resultado en `docs/device-testing.md`:
  - Varias notas en distintos trastes y una cuerda desafinada: la nota y la aguja siguen los cambios sin saltos que dificulten afinar.
  - El permiso denegado una vez, denegado otra vez al reintentar, y concedido desde Ajustes: siempre hay una forma de continuar.
  - Pasar a segundo plano y volver, también con el diálogo de permiso abierto. El indicador de micrófono de Android (Android 12 o posterior) desaparece en segundo plano. En versiones anteriores, confirmarlo con `adb shell dumpsys audio` o anotar que no se pudo comprobar.
  - Una llamada, audífonos Bluetooth conectados y desconectados, y música en otra app: la app no se bloquea y se recupera sola o con `Reintentar`. Anotar si pausa la música.
  - La pantalla permanece encendida con la app abierta, y puede apagarse al salir.

  Si algo falla, usar superpowers:systematic-debugging, añadir una prueba automática que reproduzca el problema si es posible, y repetir las comprobaciones afectadas.

- [ ] **Step 6: Comprobar todo una última vez.** Si el código cambió después del paso 3, repetir los pasos 3 y 4. Run: `flutter test` y `flutter analyze`. Expected: "All tests passed!" y "No issues found!". Entregar al usuario la ruta del APK, los resultados, lo que no se pudo probar y los commits de la rama, después de hacer el último. Recordarle que compruebe las reglas vigentes de verificación de desarrolladores de Google antes de compartir el APK de otra forma.
