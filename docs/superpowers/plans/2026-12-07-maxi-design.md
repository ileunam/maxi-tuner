# Rediseño con Maxi: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Cambiar la pantalla del afinador a la paleta crema, la letra Fredoka y la aguja con hueso, añadir a Maxi
como compañero animado junto a la nota y reemplazar el icono de Flutter por el icono G3e.

**Architecture:** Todo se dibuja con `CustomPainter`, como la aguja actual. La lógica de Maxi (ánimo, poses,
suavizado, cola y salto) es Dart puro en `lib/ui/maxi/maxi_pose.dart`; un widget con `Ticker` la anima y un painter
la dibuja. El icono usa las mismas formas, y un script ejecutado con `flutter test` genera los PNG de Android.

**Tech Stack:** Flutter 3.50.1 / Dart 3.14, `flutter_test` (matcher `paints`), sin paquetes nuevos.

**Spec:** `docs/superpowers/specs/2026-12-07-maxi-design.md`. Lo que no cambia sigue en
`docs/superpowers/specs/2026-11-29-ui-design.md`.

## Global Constraints

- Rama local `feature/maxi-design` (sale de `master` en `c99f2f1`). Commits locales; **push, merge o cambios en
  `master` solo con aprobación del usuario.** Añadir archivos con rutas explícitas, nunca `git add -A` ni `.`.
- Los commits terminan con `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Sin paquetes de ejecución nuevos. Un paquete solo de desarrollo necesita la aprobación del usuario.
- Instalar en el teléfono requiere la confirmación del usuario. No anotar el número de serie del teléfono.
- Código y nombres en inglés; textos visibles en español; nombres de las pruebas en español, como las existentes.
- Colores fijos, también con el tema oscuro: fondo `#F4ECDF`, tinta `#3B2A1F`, texto de botones `#FFFFFF`, aguja
  `#C2452D`, zona `#E3D4BE`, zona afinada `#2F8A56`, pelo de Maxi `#F7F3EC`; guitarra del icono `#D9954A` (caja) y
  `#6E4126` (mástil).
- Fredoka SemiBold (600) para nota, octava, títulos y botones; Regular (400) para el texto de los avisos. Local, con
  su licencia SIL OFL 1.1, sin `google_fonts`. Cabin se elimina.
- Afinada: entra a `|cents| ≤ 5`, sale a `> 7` (sin cambios; `in_tune_tracker.dart`).
- Flutter desde Git Bash: `/c/Users/manue/develop/flutter/bin/flutter --suppress-analytics`.
- El plan de audio (`2026-11-29-base-audio.md`) sigue pendiente en lo suyo: quitar `lib/diagnostics/`, APK release
  y revisión final. Este plan no los toca.

## Review Focus

1. Aparece un aviso mientras Maxi mueve la cola: Maxi desaparece sin errores y su `Ticker` se libera.
2. La nota deja de estar afinada o se pierde: la cola se detiene suavemente y el `Ticker` se para; no queda
   gastando batería con Maxi quieto.
3. Cambia la nota estando afinada (A2 afinada → A♯2 a +6 cents): Maxi deja de estar contento al mismo tiempo que
   el verde, porque ambos usan el mismo `inTune`.
4. Pantalla estrecha (320 × 568) con "G♯3": la nota se reduce y no toca a Maxi.
5. Animaciones reducidas activadas mientras la cola se mueve: la cola se detiene al instante y no hay salto.

Cada línea tiene su prueba en la tarea indicada (4, 4, 5, 5 y 4).

---

### Task 1: Paleta crema, Fredoka y fondo de Android

**Files:**
- Modify: `lib/ui/tuner_style.dart`, `lib/ui/note_label.dart:75`, `lib/ui/notice_panel.dart:54-73`
- Modify: `pubspec.yaml` (sección `fonts` y `assets`), `test/ui/flutter_test_config.dart`
- Modify: `android/app/src/main/res/values/colors.xml`, `docs/device-testing.md` (sección de la fuente)
- Create: `assets/fonts/Fredoka-*.ttf`, reemplazar `assets/fonts/OFL.txt`; Delete: `assets/fonts/Cabin-*.ttf`
- Test: `test/ui/tuner_style_test.dart` (nuevo)

**Interfaces:**
- Produces: `TunerColors.background/ink/onInk/needle/zone/zoneInTune/fur` con los valores de Global Constraints;
  `TextStyle fredoka(double size, {bool bold = false, Color color = TunerColors.ink})` (bold = 600) en lugar de
  `cabin(...)`.

- [ ] **Step 1: Prueba que falla** — `test/ui/tuner_style_test.dart`:
  `'usa la paleta crema'` compara cada color de `TunerColors` con los siete valores de Global Constraints;
  `'Fredoka en SemiBold y Regular'` comprueba `fredoka(20).fontFamily == 'Fredoka'`, `fredoka(20).fontWeight ==
  FontWeight.w400` y `fredoka(20, bold: true).fontWeight == FontWeight.w600`.
- [ ] **Step 2:** `flutter test test/ui/tuner_style_test.dart` → FAIL (colores distintos, `fredoka` no existe).
- [ ] **Step 3: Fuente.** Descargar Fredoka de `google/fonts`, carpeta `ofl/fredoka`, fijando un commit concreto.
  Leer la licencia antes de agregarla. Si solo hay fuente variable, guardarla como un archivo y declarar en
  `fredoka()` `fontVariations: [FontVariation.weight(400 o 600)]` además de `fontWeight`; si hay estáticas, usar
  Regular y SemiBold. Guardar archivos en `assets/fonts/`, la licencia como `assets/fonts/OFL.txt`, y anotar en
  `docs/device-testing.md` origen, commit y SHA-256, reemplazando la sección de Cabin.
- [ ] **Step 4: Código.** Nuevos colores en `TunerColors` (+ `fur`), `fredoka()` en lugar de `cabin()` en los tres
  usos, `pubspec.yaml` y `flutter_test_config.dart` cargan Fredoka; `colors.xml`: `app_background` = `#F4ECDF`.
  Actualizar el comentario de `tuner_style.dart` sobre el ♯.
- [ ] **Step 5: ♯.** En una prueba temporal, comparar el ancho y aspecto del ♯ de Fredoka con el trazo actual. Si
  Fredoka no tiene el glifo o se ve peor, mantener el trazo. Anotar la decisión en el registro como `Ruling:`.
- [ ] **Step 6:** `flutter test` y `flutter analyze` → todo pasa, "No issues found!". Las pruebas existentes que
  comparan colores antiguos se actualizan a los nuevos, sin cambiar lo que comprueban.
- [ ] **Step 7: Commit** — `feat(ui): paleta crema y letra Fredoka`.

### Task 2: Aguja con hueso

**Files:**
- Modify: `lib/ui/tuner_dial.dart` (`_paintNeedle`)
- Test: `test/ui/tuner_dial_test.dart`

**Interfaces:**
- Consumes: `TunerColors.needle`, `dialPivot`, `needleAngle()`.

- [ ] **Step 1: Prueba que falla.** Cambiar `'dibuja zona, marcas, aguja y eje en orden'` para que la aguja sea,
  en coordenadas ya giradas desde el eje: `..line(p1: Offset.zero, p2: Offset(256, 0), strokeWidth: 5, color:
  TunerColors.needle)`, `..rrect(rrect: RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(256, 0), width: 20,
  height: 8), Radius.circular(3)))` y cuatro `..circle(radius: 5)` en (243, ∓5) y (264, ∓5), antes del
  `..circle(x: 30, y: 330, radius: 17)`. `paintsExactlyCountTimes(#drawLine, 22)`. Añadir
  `'la aguja en reposo es el hueso al 50 %'`: con `cents: null`, la línea usa `TunerColors.needle.withValues(alpha:
  0.5)`.
- [ ] **Step 2:** `flutter test test/ui/tuner_dial_test.dart` → FAIL.
- [ ] **Step 3:** En `_paintNeedle`, dentro del mismo `translate`/`rotate`, dibujar la barra de (0,0) a (256,0) con
  grosor 5 y extremos redondeados, el rectángulo y los cuatro círculos (spec §3: hueso centrado en x = 286 del
  lienzo, es decir 256 desde el eje). Mismo color y opacidad de reposo.
- [ ] **Step 4:** `flutter test` → todo pasa.
- [ ] **Step 5: Commit** — `feat(ui): aguja con hueso`.

### Task 3: Ánimo y poses de Maxi

**Files:**
- Create: `lib/ui/maxi/maxi_pose.dart`
- Test: `test/ui/maxi/maxi_pose_test.dart`

**Interfaces:**
- Produces:
  ```dart
  enum MaxiMood { calm, attentive, happy }
  MaxiMood maxiMood({required bool hasReading, required bool inTune});
  @immutable class MaxiPose {           // == y hashCode por valor
    const MaxiPose({required this.earDegrees, required this.headDegrees, required this.tailAmplitude});
    static const MaxiPose calm = MaxiPose(earDegrees: 0, headDegrees: 0, tailAmplitude: 0);
  }
  MaxiPose targetPose(MaxiMood mood, {double? cents});
  MaxiPose advancePose(MaxiPose current, MaxiPose target, Duration dt);
  double tailDegrees(double amplitude, Duration elapsed);
  double hopHeight(Duration sinceHappy);   // cabeza; el cuerpo usa 0.6 ×
  ```

- [ ] **Step 1: Pruebas que fallan:**
  - `'el ánimo sigue a la lectura y al verde'`: sin lectura → `calm` (también con `inTune: true`); con lectura →
    `attentive`; con lectura y afinada → `happy`.
  - `'poses objetivo'`: `calm` → (0, 0, 0); `happy` → (-30, 0, 1); `attentive` con `cents: 10` → (-16, -4.5, 0);
    `cents: 40` → cabeza -14; `cents: -40` → cabeza 14; `cents: null` → cabeza 0.
  - `'el suavizado no depende de los fotogramas'`: de `calm` a la pose `happy`, 30 pasos de 1/60 s y 60 pasos de
    1/120 s dan el mismo resultado (±1e-9 en cada campo); tras 100 ms la oreja recorrió `1 − e^(−1)` del camino
    (τ 100 ms), la cabeza usa τ 130 ms y la amplitud τ 160 ms.
  - `'llega exactamente al destino'`: tras 3 s, `advancePose(...) == target`.
  - `'cola y salto'`: `tailDegrees(1, Duration(microseconds: 104167))` ≈ 28 (±0.01); `tailDegrees(0, cualquiera)
    == 0`; `hopHeight(300 ms)` ≈ 10; `hopHeight(0)` = 0; `hopHeight(600 ms)` = 0; `hopHeight(2 s)` = 0.
- [ ] **Step 2:** `flutter test test/ui/maxi/maxi_pose_test.dart` → FAIL (archivo no existe).
- [ ] **Step 3:** Implementar. Suavizado por campo: `v += (t − v) × (1 − exp(−dt/τ))`, y se ajusta al destino a
  menos de 0,05° (ángulos) o 0,005 (amplitud). Cola: `amplitude × 28 × sin(2π × 2.4 × t)`. Salto:
  `10 × sin(π × t / 0.6 s)` para `0 ≤ t < 0.6 s`, si no 0. Cabeza en `attentive`: `(−cents × 0.45).clamp(−14, 14)`.
- [ ] **Step 4:** `flutter test test/ui/maxi/maxi_pose_test.dart` → PASS.
- [ ] **Step 5: Commit** — `feat(ui): ánimo y poses de Maxi`.

### Task 4: Dibujo y animación de Maxi

**Files:**
- Create: `lib/ui/maxi/maxi_shapes.dart`, `lib/ui/maxi/maxi_painter.dart`, `lib/ui/maxi/maxi_companion.dart`
- Test: `test/ui/maxi/maxi_painter_test.dart`, `test/ui/maxi/maxi_companion_test.dart`

**Interfaces:**
- Consumes: Task 3 completo; `TunerColors.ink/fur`.
- Produces:
  ```dart
  // maxi_shapes.dart — formas de la spec §4 en coordenadas locales
  void paintFur(Canvas canvas, List<FurShape> shapes, {Color fill = TunerColors.fur, Color outline = TunerColors.ink});
  void paintMaxiHead(Canvas canvas, {required double earDegrees, required bool happyEyes});
  // maxi_painter.dart
  @immutable class MaxiFrame { final MaxiPose pose; final double tailDegrees; final double hop; final bool happyEyes; }
  class MaxiPainter extends CustomPainter { MaxiPainter({required ValueListenable<MaxiFrame> frame, required double scale}); }
  // maxi_companion.dart
  const Key maxiPaintKey = Key('maxi-paint');
  class MaxiCompanion extends StatefulWidget {
    const MaxiCompanion({super.key, required this.mood, this.cents, required this.scale});
  }
  ```
  `FurShape` es una clase sellada con círculo, elipse y rectángulo redondeado. `paintFur` dibuja primero todas las
  formas con contorno de 5 en `outline` y luego todas rellenas de `fill` (spec §4, "Técnica del pelo").

- [ ] **Step 1: Pruebas del dibujo que fallan** — `maxi_painter_test.dart`, con un `CustomPaint` de 360 × 200 y
  `scale: 1`:
  - `'dibuja cola, cuerpo, cabeza y oreja en orden'`: el primer círculo con contorno es el pompón de la cola
    (r 10) y el último relleno es la punta de la oreja (r 9); la nariz es un círculo r 4.3 en tinta.
  - `'ojos contentos solo cuando está contento'`: con `happyEyes: false` hay un círculo r 2.9 y ningún arco; con
    `true`, un trazo (path) y ningún círculo r 2.9.
  - `'ocupa su sitio en el panel'`: los límites dibujados quedan entre x 200 y 335 y entre y 40 y 190 (usar
    `paints..something` o un `PictureRecorder` y comprobar el `Rect` de las operaciones registradas).
- [ ] **Step 2:** `flutter test test/ui/maxi/maxi_painter_test.dart` → FAIL.
- [ ] **Step 3:** Implementar `maxi_shapes.dart` y `MaxiPainter`: `canvas.scale(scale)`, `translate(330, 30)`,
  `scale(-1, 1)`; el cuerpo y la cola suben `hop × 0.6`, la cabeza `hop`; cola girada `tailDegrees` en (26, 112),
  cabeza `pose.headDegrees` en (80, 80), oreja `pose.earDegrees` en (73, 54). Ángulos negativos = antihorario en
  pantalla dentro del sistema local. `shouldRepaint` compara `frame` y `scale`.
- [ ] **Step 4:** `flutter test test/ui/maxi/maxi_painter_test.dart` → PASS.
- [ ] **Step 5: Pruebas del widget que fallan** — `maxi_companion_test.dart`:
  - `'pasa a contento, salta una vez y mueve la cola'`: de `attentive` a `happy`; a los 300 ms el `hop` es > 9;
    a los 700 ms es 0; mientras siga `happy`, `tester.hasRunningAnimations` es `true` y la cola cambia de signo.
    Cambiar `cents` sin salir de `happy` no repite el salto.
  - `'se detiene al salir de contento'` (Review Focus 2): de `happy` a `calm`; tras 3 s,
    `tester.hasRunningAnimations` es `false` y la pose es `MaxiPose.calm` con cola 0.
  - `'no gasta fotogramas quieto'`: en `calm` desde el inicio, `hasRunningAnimations` es `false`.
  - `'animaciones reducidas'` (Review Focus 5): con `MediaQuery(disableAnimations: true)` y `happy`, la pose es la
    objetivo sin bombear tiempo, la cola es 0, no hay salto y no hay animaciones activas; activarlas a mitad de un
    movimiento de cola lo detiene al instante.
  - `'se cierra mientras mueve la cola'` (Review Focus 1): en `happy`, reemplazar el widget por `SizedBox` → sin
    excepciones (`tester.takeException()` es null).
  - `'TalkBack lo ignora'`: `tester.getSemantics(find.byType(MaxiCompanion))` no tiene etiqueta ni hijos.
- [ ] **Step 6:** `flutter test test/ui/maxi/maxi_companion_test.dart` → FAIL.
- [ ] **Step 7:** Implementar `MaxiCompanion` con `Ticker` (como `TunerDial`: paso máximo 50 ms, `dt` sin el tiempo
  detenido). El `Ticker` corre mientras la pose no llegó al objetivo, la amplitud de la cola es > 0 o el salto no
  terminó. El reloj del salto empieza al pasar a `happy` desde otro ánimo. El dibujo va en `ExcludeSemantics` +
  `RepaintBoundary` + `CustomPaint(key: maxiPaintKey, size: Size.infinite)`.
- [ ] **Step 8:** `flutter test` → todo pasa; `flutter analyze` → "No issues found!".
- [ ] **Step 9: Commit** — `feat(ui): dibuja y anima a Maxi`.

### Task 5: Maxi en la pantalla

**Files:**
- Modify: `lib/ui/tuner_screen.dart` (`_buildContent`), `lib/ui/note_label.dart`
- Test: `test/ui/tuner_screen_test.dart`, `test/ui/note_label_test.dart`

**Interfaces:**
- Consumes: `MaxiCompanion`, `maxiMood()`; `InTuneTracker` sin cambios.
- Produces: `NoteLabel({..., double maxContentWidth = 174})`; `NoteLabelPainter.contentWidth` devuelve el ancho
  final ya reducido.

- [ ] **Step 1: Pruebas que fallan:**
  - `note_label_test.dart` → `'reduce la nota si no cabe junto a Maxi'`: "G♯3" con `scale: 320 / 360` tiene
    `contentWidth ≤ 174 × scale`; "A2" con `scale: 1` no se reduce (mismo ancho que sin límite) y conserva la línea
    base en 148.
  - `tuner_screen_test.dart`:
    - `'Maxi aparece sin aviso y desaparece con cada aviso'`: `MaxiCompanion` presente en `starting()`,
      `listening()` y `listening(midi: 45)`; ausente en los dos `permission`, `interrupted()` y cada `error`.
    - `'Maxi y el verde cambian juntos'` (Review Focus 3): A2 a 0 cents → `mood == happy`; luego A♯2 (midi 46) a +6 →
      `attentive`, igual que la zona deja de estar verde; A2 a +6 tras estar afinada → sigue `happy`.
    - `'la nota no toca a Maxi'` (Review Focus 4): en 320 × 568, 360 × 760 y 412 × 915, con texto al 100 % y 200 %,
      "A2" y "G♯3": el borde derecho de la nota (26 × s + `contentWidth`) es menor que el izquierdo de Maxi
      (207 × s); sin desbordes.
    - La prueba existente de TalkBack sigue pasando sin cambios.
- [ ] **Step 2:** `flutter test test/ui` → FAIL.
- [ ] **Step 3:** Implementar. Sin aviso, el panel es un `Stack` con la nota (si hay lectura) y `MaxiCompanion(mood:
  maxiMood(hasReading: reading != null, inTune: _inTune), cents: reading?.cents, scale: scale)` ocupando el panel.
  Con aviso, solo el aviso. En `NoteLabelPainter`, si el ancho natural supera `maxContentWidth`, escalar letra, ♯ y
  octava por `maxContentWidth / anchoNatural` alrededor del origen de la línea base (26, 148).
- [ ] **Step 4:** `flutter test` → todo pasa; `flutter analyze` → "No issues found!".
- [ ] **Step 5:** Comprobar que `lib/ui/preview_main.dart` recorre silencio, una nota que se acerca y una afinada
  (los tres ánimos). Si falta alguno, añadir el estado al guion.
- [ ] **Step 6: Commit** — `feat(ui): Maxi acompaña a la nota`.

### Task 6: Icono G3e

**Files:**
- Create: `lib/ui/maxi/maxi_icon_painter.dart`, `tool/generate_launcher_icons_test.dart`
- Create: `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`, `mipmap-*/ic_launcher_foreground.png`
- Modify: `mipmap-*/ic_launcher.png`, `android/app/src/main/res/values/colors.xml` (`ic_launcher_background`)
- Test: `test/ui/maxi/maxi_icon_painter_test.dart`

**Interfaces:**
- Consumes: `paintFur`, `paintMaxiHead` (Task 4).
- Produces: `class MaxiIconPainter extends CustomPainter { const MaxiIconPainter({this.background = true}); }`,
  que dibuja el lienzo de 108 × 108 escalado al tamaño recibido.

- [ ] **Step 1: Prueba que falla** — `maxi_icon_painter_test.dart`:
  - `'dibuja fondo, arco, guitarra y Maxi en orden'`: con `background: true`, primero un rect `#F4ECDF`; 13 líneas
    del arco (12 en tinta y la de 90° en `TunerColors.needle`, grosor 3); luego círculos de la guitarra en
    `#D9954A`; al final la cabeza de Maxi con ojos contentos.
  - `'sin fondo para el icono adaptable'`: con `background: false` no hay rect de fondo.
  - `'cabe en el área segura'`: salvo el arco, todo lo dibujado queda dentro del círculo de radio 33 centrado en
    (54, 54) (comprobar los límites de la guitarra y la cabeza).
- [ ] **Step 2:** `flutter test test/ui/maxi/maxi_icon_painter_test.dart` → FAIL.
- [ ] **Step 3:** Implementar con los valores de la spec §5 (arco, guitarra, cabeza con `translate(22, 26)
  scale(0.6) translate(-50, -10)`, oreja a -28°). Si algo sale del área segura, ajustar posición o escala y anotar
  `Ruling:`.
- [ ] **Step 4:** `flutter test test/ui/maxi/maxi_icon_painter_test.dart` → PASS.
- [ ] **Step 5: Generador.** `tool/generate_launcher_icons_test.dart` (fuera de `test/`, no corre con la suite)
  dibuja con `PictureRecorder` + `toImage` + `toByteData(format: png)` dentro de `tester.runAsync` y escribe:
  - `mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` de 48, 72, 96, 144 y 192 px, icono completo
    recortado en círculo con esquinas transparentes (para Android 7 y 7.1);
  - `mipmap-*/ic_launcher_foreground.png` de 108, 162, 216, 324 y 432 px, sin fondo.
  Y a mano: `mipmap-anydpi-v26/ic_launcher.xml` con `<adaptive-icon>`, fondo `@color/ic_launcher_background`
  (`#F4ECDF` en `values/colors.xml`) y primer plano `@mipmap/ic_launcher_foreground`.
- [ ] **Step 6:** `flutter test tool/generate_launcher_icons_test.dart`, y comprobar con un script de Node que lee
  la cabecera IHDR que cada PNG tiene el tamaño esperado. `flutter test` y `flutter analyze` siguen pasando.
- [ ] **Step 7: Commit** — `feat: icono de Maxi con guitarra` (código, generador, XML y PNG con rutas explícitas).

### Task 7: Prueba en el teléfono

**Files:**
- Modify: `docs/device-testing.md`

- [ ] **Step 1:** `flutter build apk --profile --target-platform android-arm64`. Con `aapt2 dump badging`, confirmar
  `application-icon` en `mipmap` y que el fondo de inicio sea `#F4ECDF`.
- [ ] **Step 2: Pedir confirmación al usuario** para instalar sobre la app actual. Instalar con `adb install -r` y
  abrir. Revisar el registro filtrado (errores de AndroidRuntime y Flutter).
- [ ] **Step 3: El usuario revisa** (spec §7, pruebas en el teléfono): colores, Fredoka, aguja, los tres ánimos de
  Maxi, el icono en la pantalla de inicio y, con la guitarra, que Maxi no distraiga y coincida con el verde. Si
  pide ajustes de amplitud o τ, se hacen con su prueba.
- [ ] **Step 4:** Anotar en `docs/device-testing.md` lo comprobado y lo no comprobado. Commit —
  `docs: prueba del rediseño en el teléfono`.
- [ ] **Step 5: Revisión final de toda la rama** desde `c99f2f1`, según el modo de ejecución elegido. Unir a
  `master` y hacer push solo si el usuario lo aprueba.
