# Maxi Tuner

Afinador cromático de guitarra para Android, sin anuncios ni conexión a internet.

Escucha el micrófono, reconoce la nota más cercana entre las 12 notas de la escala y muestra con una aguja cuántos
cents le faltan o le sobran. No usa afinaciones ni cuerdas predefinidas: sirve para cualquier afinación.

## Descargar

[Descargar el APK de la última versión](https://github.com/ileunam/maxi-tuner/releases/latest/download/maxi-tuner.apk)
(todas las versiones en [Releases](https://github.com/ileunam/maxi-tuner/releases)).

Para instalarlo, abre el archivo en el teléfono y permite instalar apps de esa fuente cuando Android lo pida.
Requiere Android 7 o posterior.

## Requisitos

- Flutter 3.50 o posterior (Dart 3.14)
- Android SDK con la plataforma 37
- Un teléfono con Android 7 (API 24) o posterior

## Uso

```bash
flutter pub get
flutter test            # pruebas automáticas
flutter run             # ejecutar en un teléfono conectado por USB
flutter build apk --release
```

La primera vez que se abre, la app pide permiso para usar el micrófono.

## Arquitectura

La app tiene tres partes que solo se comunican a través de un contrato:

- **El núcleo** (`lib/core/`), en Dart puro: captura el audio, detecta la nota y maneja los permisos y el ciclo de
  vida. No sabe nada de la pantalla.
- **El contrato** (`lib/core/tuner/tuner_contract.dart`): la interfaz `TunerController` y los estados que publica.
- **La interfaz** (`lib/ui/`): dibuja el estado que recibe y solo puede pedir `retry()` y `openSettings()`.

### Flujo del audio

```text
Micrófono
   │  PCM de 16 bits, 44,1 kHz, mono (paquete record, fuente "unprocessed")
   ▼
RecordAudioSource ─────────── eventos: datos · interrupción · reanudación · fallo
   ▼
TunerEngine ───────────────── permisos (PermissionHandlerPermission) y ciclo de vida
   │  AudioQueue: si se acumulan más de 250 ms de audio, descarta lo más antiguo
   ▼
PitchPipeline
   │  WindowAssembler   ventanas de 4096 muestras, una nueva cada 2048
   │  YinPitchDetector  frecuencia, confianza y nivel en dBFS
   │  ReadingStabilizer mediana, cambios de nota y pérdida de la señal
   ▼
TunerController.state ─────── ValueListenable<TunerState>
   ▼
TunerScreen
   ├─ TunerDial       aguja, escala y zona verde
   ├─ NoteLabel       nota y octava
   ├─ MaxiCompanion   Maxi y sus reacciones
   └─ NoticePanel     avisos del micrófono
```

### Estados

| Estado | Qué muestra la pantalla |
|---|---|
| `TunerStarting` | La aguja en reposo y a Maxi tranquilo |
| `TunerListening` | La aguja, la nota y la reacción de Maxi, si hay lectura; si no, lo mismo que al arrancar |
| `TunerPermissionRequired` | Un aviso para permitir el micrófono, o para abrir los Ajustes si Android ya no lo pregunta |
| `TunerInterrupted` | Un aviso: otra app o una llamada tomó el micrófono |
| `TunerError` | Un aviso para reintentar |

La pantalla decide sola cuándo la nota está afinada: entra a ±5 cents y sale a más de ±7. Maxi usa el mismo
criterio que la zona verde, así que nunca celebra con la aguja fuera de ella.

### Ciclo de vida

`MaxiTunerApp` (`lib/app.dart`) crea el controlador y lo libera al cerrar. Al pasar a segundo plano llama a
`pause()`, que suelta el micrófono, y al volver llama a `resume()`. `TunerEngine` ejecuta las operaciones de una en
una y descarta los resultados de una captura que ya terminó, así que un análisis tardío no puede mostrar una nota
antigua ni volver a encender el micrófono en segundo plano.

### Decisiones de diseño

- **Sin red:** todo se procesa en el teléfono. El audio no se guarda ni se envía, y la versión release solo debe pedir el
  permiso del micrófono (se comprobará al generarla).
- **Análisis en el hilo principal:** YIN tarda unos pocos milisegundos por ventana. Si en el teléfono el p95 supera
  los 4 ms, el diseño prevé moverlo a otro isolate.
- **Dibujo propio:** la aguja, la nota con su ♯ y Maxi se dibujan con `CustomPainter`, sin paquetes de gráficos.
- **Sin fotogramas innecesarios:** la aguja y Maxi usan un `Ticker` que se detiene cuando llegan a su posición, y
  la pantalla no se redibuja si solo cambia el nivel de sonido.
- **Pruebas sin micrófono:** `FakeTunerController` implementa el contrato. Lo usan las pruebas de la interfaz y la
  vista previa (`lib/ui/preview_main.dart`).

## Estructura

| Carpeta | Contenido |
|---|---|
| `lib/main.dart`, `lib/app.dart` | Punto de entrada y ciclo de vida de la app |
| `lib/core/audio/` | Captura del micrófono (paquete `record`, PCM de 16 bits) |
| `lib/core/pitch/` | Ventanas de audio y detector YIN |
| `lib/core/music/` | Conversión entre frecuencias, notas y cents |
| `lib/core/tuner/` | Contrato con la interfaz, motor, permisos y estabilización de la lectura |
| `lib/ui/` | Pantalla: aguja, nota, avisos y accesibilidad |
| `lib/ui/maxi/` | Dibujo, reacciones y animación de Maxi, y el icono de la app |
| `lib/diagnostics/` | App de diagnóstico para medir en el teléfono; temporal, se quita antes de la versión final |
| `test/` | Pruebas, con la misma organización que `lib/` |
| `tool/` | Generador de los iconos de Android: `flutter test tool/generate_launcher_icons_test.dart` |
| `assets/fonts/` | Fredoka y su licencia |
| `docs/` | Diseños, planes y pruebas en el teléfono |

## Cómo detecta la nota: el algoritmo YIN

YIN (de Cheveigné y Kawahara, 2002) estima la frecuencia fundamental de un sonido buscando cada cuánto se repite la
onda. Una cuerda de guitarra produce una onda casi periódica: si el periodo es `τ` muestras, la frecuencia es
`frecuencia de muestreo / τ`.

La app trabaja con ventanas de 4096 muestras (unos 93 ms a 44,1 kHz) y analiza una nueva cada 2048 muestras.
Con cada ventana hace lo siguiente:

1. **Quita el desplazamiento de continua y mide el volumen.** Resta la media de las muestras y calcula el nivel RMS.
   Si queda por debajo de -60 dBFS, se considera silencio y no se busca ninguna nota.

2. **Función de diferencia.** Para cada retardo `τ` compara la señal con una copia de sí misma desplazada `τ` muestras:

   ```
   d(τ) = Σ (x[i] − x[i + τ])²
   ```

   Cuando `τ` coincide con el periodo, las dos copias casi se superponen y `d(τ)` es muy pequeña.

3. **Diferencia normalizada acumulada.** `d(τ)` también es pequeña con retardos muy cortos, porque una señal se
   parece a sí misma desplazada una muestra. YIN lo corrige dividiendo por el promedio de los valores anteriores:

   ```
   d'(0) = 1
   d'(τ) = d(τ) · τ / Σ d(j), con j de 1 a τ
   ```

   Así, `d'` empieza cerca de 1 y solo cae claramente en el periodo real y sus múltiplos.

4. **Umbral absoluto.** Recorre los retardos desde el más corto y toma el primero en que `d'` baja de 0,15. Después
   sigue bajando hasta el mínimo local de esa zona. Elegir el primero, y no el mínimo global, evita confundir la nota
   con una octava más grave, porque el doble del periodo también da un valor bajo. Si ningún retardo pasa el umbral,
   la ventana no tiene una nota fiable.

5. **Interpolación parabólica.** El periodo real casi nunca es un número entero de muestras. Una parábola que pasa por
   el mínimo y sus dos vecinos da la posición entre muestras, lo que mejora mucho la precisión en notas agudas.

6. **Resultado.** `frecuencia = frecuencia de muestreo / τ`. Se aceptan valores entre 50 y 1400 Hz. La confianza es
   `1 − d'(τ)`.

### De la frecuencia a la aguja

Con A4 = 440 Hz, la nota más cercana y la desviación se calculan así:

```
nota (MIDI) = round(69 + 12 · log2(f / 440))
cents       = 1200 · log2(f / frecuencia de esa nota)
```

Un cent es la centésima parte de un semitono. Para que la aguja no tiemble, el motor estabiliza las lecturas:

- Muestra una nota cuando dos estimaciones seguidas coinciden (menos de 50 cents de diferencia).
- Después usa la mediana de las últimas 5 estimaciones.
- Cambia de nota solo después de tres estimaciones seguidas que coinciden en otra nota.
- Borra la lectura 300 ms después de la última estimación aceptada.

La nota se considera afinada cuando la desviación es de 5 cents o menos, y deja de estarlo al pasar de 7 cents.
Esa diferencia evita que el indicador parpadee justo en el límite.

## Créditos

- Algoritmo: A. de Cheveigné y H. Kawahara, "YIN, a fundamental frequency estimator for speech and music",
  *The Journal of the Acoustical Society of America*, 111(4), 2002.
- Fuente [Fredoka](https://github.com/googlefonts/Fredoka-One), bajo la licencia SIL Open Font License 1.1
  (`assets/fonts/OFL.txt`).
