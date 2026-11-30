# Maxi Tuner: base del proyecto, captura y detección de tono

- **Fecha:** 2026-11-29
- **Estado:** aprobado por el usuario el 2026-11-29
- **Alcance:** entorno, proyecto Flutter, micrófono, detección de tono, contrato con la UI, pruebas y APK.
- **Fuera de este documento:** aspecto, distribución de la pantalla y animación de la aguja. Se definen en un
  documento de UI aparte.

Marcas usadas: **[Usuario]** es una decisión del usuario. **[Propuesta]** es una decisión técnica propuesta en
este documento, que el usuario acepta al aprobarlo o puede cambiar. Salvo que se marque como [Usuario], todo el
detalle técnico es propuesta. Los valores "iniciales" se ajustan con pruebas en el teléfono sin necesidad de
aprobar otra vez el diseño.

## 1. Intención

**[Usuario]** Un afinador de guitarra simple para Android, de uso personal, que evite los afinadores existentes
llenos de anuncios. Tiene una aguja y permite afinar "en todas las tonalidades". Le molestan los afinadores con
clavijero, notas predefinidas o afinación predefinida.

Interpretación comunicada al usuario: es un afinador **cromático**. Muestra la nota más cercana de las 12 y la
desviación respecto a ella, sin elegir cuerda ni afinación.

## 2. Objetivos y límites

### Objetivos

- Reconocer cualquier nota cromática dentro del rango de detección (sección 6).
- Dar lecturas estables y con poca demora en un teléfono Android real.
- Funcionar sin conexión. El audio se procesa en memoria y no se guarda ni se envía.
- Poder llevar la app a iOS más adelante reutilizando casi todo el código Dart.

### Fuera de la v1 [Propuesta]

- Compilar o probar en iOS.
- Tonos de referencia y ajuste de A4. A4 queda fijo en 440 Hz.
- Historial, ajustes guardados, cuentas y publicación en una tienda.
- Detectar varias cuerdas a la vez. Se toca una nota cada vez.

### Lo que haría fracasar el proyecto

- **[Usuario]** Anuncios, clavijero, o notas o afinaciones predefinidas.
- **[Propuesta]** Analítica, rastreo o permiso de internet en la versión release.
- **[Propuesta]** Una nota o una aguja que salte tanto que no sirva para afinar.

## 3. Enfoques considerados

| Enfoque | A favor | En contra |
|---|---|---|
| **A. Flutter + `record` + detección en Dart (elegido)** | PCM en vivo en Android e iOS; casi todo el código es compartido | Depende de un paquete de captura |
| B. Flutter + captura propia en Kotlin | Control directo de `AudioRecord` | Dos lenguajes; iOS necesita otra captura en Swift |
| C. Kotlin + Compose | Un lenguaje, acceso directo al audio y menos herramientas | Para iOS hay que rehacer la UI y la captura, y la detección si no se usa Kotlin Multiplatform |

**[Usuario] Eligió A.** Se recomendó porque permite portar a iOS con menos código nuevo. Además, si la captura
falla, se puede reemplazar solo esa pieza (B) sin cambiar el detector ni la UI.

React Native es viable, pero se descartó porque el audio crudo también requiere un módulo nativo y no aporta
ventajas sobre Flutter en este caso. `flutter_audio_capture` se descartó porque lleva 11 meses sin actualizarse y
solo permite ajustar el búfer en iOS. `mic_stream`, porque lleva 21 meses sin actualizarse y usa GPL-3.0.

## 4. Entorno y restricciones

- El equipo usa Windows 11. El 2026-11-29 no se encontraron Flutter, Dart, Android Studio, Android SDK, `adb` ni
  un JDK en el PATH o en las rutas habituales. No se revisó todo el disco. Había unos 38 GB libres.
- Se necesita:
  - **Flutter estable 3.44 o posterior** (Dart 3.12 o posterior), por requisito de `record` desde la versión 7.0.0.
    La ruta de instalación no debe tener espacios.
  - **Android Studio**, con su JDK y los componentes del Android SDK que pida `flutter doctor`.
  - Un teléfono Android con depuración USB. No se instala el emulador.
- El entorno está listo cuando `flutter doctor` no informa de problemas con Flutter ni con Android, y
  `flutter devices` muestra el teléfono. Los avisos de Chrome o Visual Studio no importan.
- El plan debe pedir confirmación antes de instalar programas o cambiar el PATH. El usuario acepta las licencias
  del Android SDK y activa la depuración USB.
- `minSdk`: el mayor entre 24 y el valor predeterminado de Flutter. `record` requiere 23, pero la fuente de audio
  `unprocessed` de Android existe desde la API 24. `compileSdk` y `targetSdk` usan los valores de Flutter.
- `record` 7 usa AGP 9.x. Se parte de la plantilla Android de la versión de Flutter instalada y se comprueba que
  compile con `record` antes de seguir. Las versiones exactas quedan fijadas en `pubspec.lock`.
- **[Usuario]** Esta parte se construye en `feature/tuner-audio`, con commits locales de sus archivos. No se hace
  push ni merge, ni se modifica `master`, sin consultar al usuario.

## 5. Proyecto y componentes

Proyecto Flutter en la raíz del repositorio, creado solo para Android:

- Nombre del proyecto Dart: `maxi_tuner`. Nombre visible: **Maxi Tuner**. [Propuesta]
- ID de Android: `com.maxituner.maxi_tuner`. [Propuesta]
- Dependencias de ejecución, además de Flutter y de `material_ui` (incluida en la plantilla de Flutter 3.50):
  `record` 7.2.x y `permission_handler`. Esta última permite saber
  si el permiso se denegó de forma permanente y abrir Ajustes. Con `record.hasPermission()` solo se obtiene un
  booleano. La versión de `permission_handler` y su compatibilidad con el proyecto se comprueban al planificar.
- No se usa una librería de gestión de estado. `TunerController` expone `ValueListenable<TunerState>`.

```text
lib/
  main.dart
  core/
    audio/   AudioSource (interfaz) y RecordAudioSource
    pitch/   ensamblado de ventanas y detector YIN
    music/   conversión de Hz a nota, octava y cents
    tuner/   contrato, estabilización, permisos y TunerController
  ui/        pantalla; corresponde al diseño de UI
test/        misma organización que lib/core
```

```text
micrófono -> RecordAudioSource -> ventanas -> YIN -> estabilización -> nota y cents
                                                                        |
                                              UI <- TunerState <- TunerController
```

- `core/pitch` y `core/music` son Dart puro: no importan Flutter ni plugins.
- Solo `RecordAudioSource` importa `record`. Entrega muestras mono normalizadas y la frecuencia de muestreo real,
  e informa de interrupciones y errores. Esta es la pieza que se reemplazaría al pasar a B.
- Los permisos también van detrás de una interfaz, para poder probar el controlador sin plugins.
- Para desarrollar la UI sin micrófono habrá un controlador falso con el mismo contrato.
- Mientras no exista la UI, una pantalla de diagnóstico mostrará nota, Hz, cents, confianza, nivel y métricas, y
  permitirá cambiar la fuente de audio. No forma parte de la app final.

## 6. Captura y detección

### Captura

Configuración inicial de `RecordConfig` para `startStream`:

| Opción | Valor inicial | Motivo |
|---|---|---|
| `encoder` | `AudioEncoder.pcm16bits` | PCM en vivo |
| `sampleRate` | 44100 | Suficiente para el rango de detección |
| `numChannels` | 1 | El valor predeterminado es 2 |
| `autoGain`, `echoCancel`, `noiseSuppress` | `false` | Pueden alterar la señal |
| `androidConfig.useLegacy` | `false` | El modo legacy no admite PCM en vivo |
| `androidConfig.manageBluetooth` | `false` | El valor predeterminado intenta usar el micrófono Bluetooth |
| `androidConfig.audioSource` | `unprocessed`, por validar | Busca evitar el procesamiento del teléfono |
| `audioInterruption` | `AudioInterruptionMode.pauseResume` | Se recupera sola tras una interrupción |
| `streamBufferSize` | Sin definir | La documentación no indica la unidad; se cambia solo si hace falta |

- `record` puede adaptar la configuración al dispositivo. Se registra `setOnConfigChanged` antes de iniciar, y el
  detector usa la **frecuencia de muestreo efectiva**. Si no, todas las notas podrían salir desplazadas. Si
  cambia durante la captura, se vacían las ventanas y la estabilización. Si los canales efectivos no son 1, la
  fuente convierte a mono antes de entregar las muestras.
- Los bytes se leen como PCM16 little-endian. Los bloques pueden tener cualquier tamaño: si uno termina a mitad
  de una muestra, los bytes restantes se unen al bloque siguiente.
- La documentación advierte que usar una fuente distinta de la predeterminada o `mic` puede bajar el volumen.
  Tampoco garantiza que desactivar los efectos elimine todo el procesamiento del fabricante. Por eso, al
  principio se comparan en el teléfono `unprocessed`, `voiceRecognition` y `mic`, y se usa la mejor.
- Al planificar se revisan los valores de `audioRouteChange`. Se prefiere seguir con el micrófono disponible si
  cambia el dispositivo de entrada. Si no es posible, se muestra la interrupción y se ofrece reintentar.

### Detección

- **Algoritmo:** implementación propia de YIN, con diferencia acumulada normalizada, umbral absoluto inicial de
  0,15 e interpolación parabólica. Se elige propia para poder ajustarla y probarla. `pitch_detector_dart`
  también usa YIN, pero lleva 2 años sin actualizarse.
- **Rango inicial:** de 50 a 1400 Hz. Incluye las seis cuerdas al aire en afinación estándar (aprox. 82–330 Hz),
  afinaciones graves hasta A1 (55 Hz) y las notas agudas hasta E6 (aprox. 1319 Hz). Fuera de ese rango no hay
  lectura.
- **Ventana inicial:** 4096 muestras, con un avance de 2048. A 44,1 kHz son unos 93 ms por ventana y hasta unas
  21 lecturas por segundo. Si cambia la frecuencia de muestreo efectiva, se ajustan ambos tamaños para
  conservar estas duraciones.
- Antes del análisis se elimina la componente continua. Se descartan las ventanas con un nivel inferior a
  -60 dBFS RMS (inicial) o en las que YIN no encuentre un mínimo bajo el umbral.
- **Confianza:** `1 - valor del mínimo de YIN`, limitada al rango 0–1. Es una puntuación, no una probabilidad.
- El análisis empieza en el isolate principal. Si el percentil 95 supera 4 ms por ventana en modo profile en el
  teléfono, se pasa a un isolate aparte. Si se acumula trabajo, se descarta el audio antiguo para no mostrar
  lecturas atrasadas, y se reinician las ventanas para no unir audio discontinuo.

### Nota y estabilización

- Nota MIDI más cercana: `round(69 + 12 * log2(f / 440))`. Los cents se calculan con
  `1200 * log2(f / frecuenciaDeLaNota)`; un valor negativo significa que la nota está baja.
- **Primera lectura:** se muestra tras dos ventanas válidas consecutivas a menos de 50 cents entre sí.
- **Lecturas siguientes:** se usa la mediana de hasta las 5 últimas frecuencias aceptadas. Los Hz, la nota y los
  cents que se muestran salen siempre de esa misma mediana.
- **Cambio de nota:** una lectura a más de 60 cents de la nota mostrada no entra en la mediana. Se cambia de nota
  tras tres lecturas válidas consecutivas fuera de ese margen y a menos de 50 cents entre sí. Al cambiar, la
  mediana se reinicia con esas lecturas. Así se evitan saltos breves, incluidos los de octava, y el parpadeo
  entre notas vecinas. Mientras se confirma el cambio, se mantiene la lectura anterior.
- **Sin lectura:** si pasan 300 ms sin una ventana válida, la lectura pasa a `null` y se reinicia la
  estabilización. Esto también se comprueba con un temporizador, por si dejan de llegar datos de audio.

Los valores de esta sección (márgenes, cantidades y tiempos) son iniciales.

## 7. Contrato con la UI [Propuesta]

Se acordó con la sesión de UI, como propuesta, separar el audio de la presentación. El contrato para la versión
cromática se le envió y sigue abierto a sus comentarios. Los nombres pueden cambiar al planificar, pero no el
significado.

```dart
sealed class TunerState {}

class TunerStarting extends TunerState {}

class TunerPermissionRequired extends TunerState {
  final bool openSettings; // true: solo se puede conceder desde Ajustes
}

class TunerListening extends TunerState {
  final TunerReading? reading; // null: no hay un tono fiable
  final double? levelDbfs;     // null: aún no hay datos de nivel
}

class TunerInterrupted extends TunerState {} // el sistema pausó la captura

class TunerError extends TunerState {
  final TunerErrorReason reason; // startFailed, streamFailed, streamEnded
}

class TunerReading {
  final double frequencyHz;  // valor estabilizado
  final int midiNote;        // 69 = A4; de aquí salen nombre y octava
  final double cents;        // negativo = baja, positivo = alta
  final double confidence;   // 0-1, de la última ventana aceptada
  final Duration timestamp;  // reloj monotónico, última ventana aceptada
}

abstract interface class TunerController {
  ValueListenable<TunerState> get state;
  Future<void> start();        // al abrir: pide permiso si hace falta e inicia
  Future<void> retry();        // vuelve a pedir permiso o reintenta la captura
  Future<void> openSettings();
  Future<void> pause();        // la app pasa a segundo plano
  Future<void> resume();       // la app vuelve; no pide permiso
  Future<void> dispose();
}
```

- `core/music` ofrece una función para obtener el nombre y la octava de una nota MIDI. Usa sostenidos y notación
  inglesa por defecto (C, C#, D…). La UI decide si mostrar otra notación, la octava o los Hz.
- Los cents suelen estar entre -50 y +50, pero pueden llegar a ±60 por el margen de cambio de nota. La UI limita
  el recorrido de la aguja, no el dato.
- El detector descarta las lecturas poco fiables. La UI no aplica su propio umbral de confianza.
- Objetivo: entre 15 y 30 actualizaciones por segundo mientras haya una señal válida. La UI anima la aguja entre
  lecturas.
- **La UI decide cuándo mostrar "afinada"**: al inicio, ±5 cents con histéresis. También decide cómo mostrar
  que no hay lectura.

## 8. Permisos, ciclo de vida y errores

1. **Al abrir la app**, `start()` solicita el permiso si no está concedido. Si se concede, empieza a escuchar sin
   ningún paso adicional. [Propuesta]
2. **Si se deniega**, el estado pasa a `TunerPermissionRequired`. La UI ofrece volver a pedirlo o abrir Ajustes,
   según `openSettings`. No se insiste automáticamente mientras la app siga abierta.
3. **Al pasar a segundo plano** (`AppLifecycleState.hidden` o `paused`), la captura se detiene y se libera el
   micrófono. En `inactive` no se detiene, porque ese estado también aparece con el diálogo de permisos.
4. **Al volver**, se consulta el permiso sin pedirlo. Si está concedido, se reinicia la captura con las ventanas
   y la estabilización vacías. Si no, se mantiene la indicación de permiso que hubiera, o se muestra
   `TunerPermissionRequired(openSettings: false)` si no había ninguna. `retry()` actualiza ese valor.
   El estado inicial es `TunerStarting`. `pause()` pasa a ese estado si la captura estaba activa, iniciándose,
   interrumpida o con error, para no mostrar una lectura antigua al volver; si faltaba el permiso, conserva esa
   indicación. Al reiniciar la captura se pasa por `TunerStarting` y luego por `TunerListening(null)`.
   `resume()` no hace nada si todavía no se llamó a `start()`, ni si ya hay una captura activa.
5. **Interrupciones:** si el sistema pausa la captura, por ejemplo durante una llamada, el estado pasa a
   `TunerInterrupted`. Al reanudarse, vuelve a `TunerListening(null)`. También se puede usar `retry()`.
6. **Errores:** si la captura no inicia, el stream falla o termina sin haberlo pedido, se libera el micrófono y
   se muestra `TunerError`. Solo se vuelve a intentar con `retry()` o al volver a la app, nunca en bucle.
7. **Operaciones simultáneas:** `start`, `retry`, `pause`, `resume` y `dispose` se ejecutan en orden y pueden
   repetirse sin problemas. Nunca hay más de una captura activa. Si la app pasa a segundo plano mientras se
   inicia la captura, esta no debe quedar activa.
8. **Pantalla encendida:** no se apaga mientras la app está en primer plano. En Android se usa
   `FLAG_KEEP_SCREEN_ON` en `MainActivity`, sin otra dependencia. [Propuesta]

Si el sistema entrega silencio en vez de un error, por ejemplo porque otra app usa el micrófono, el afinador
queda en `TunerListening(null)`. No se intenta distinguirlo del silencio real.

## 9. Privacidad, APK e instalación

- El único permiso que solicita la app al usuario es `RECORD_AUDIO`. El manifiesto final de la versión release,
  ya combinado con los de las dependencias, no debe incluir `INTERNET`. Las versiones debug y profile lo usan
  para las herramientas de desarrollo. Puede haber permisos internos que Android o AndroidX añadan
  automáticamente y que no se le soliciten al usuario; se revisan al generar el APK.
- El APK se genera con `flutter build apk --release` y se instala por USB con `flutter install --release` o `adb`.
- La v1 usa la firma de depuración local que trae la plantilla de Flutter para release. Si se pierde esa clave
  o se compila en otro equipo, puede hacer falta desinstalar la app antes de actualizarla. No se perderían
  datos, porque la v1 no guarda ninguno. Para distribuirla habría que crear una clave propia. [Propuesta]
- Google está incorporando la verificación de desarrolladores para instalar apps fuera de Play en dispositivos
  certificados, por regiones. Por eso se recomienda la instalación por USB. Los requisitos vigentes **no se han
  comprobado** para este documento y deben revisarse antes de compartir el APK de otra forma.

## 10. Validación

### Pruebas automáticas (sin teléfono)

- **Precisión de YIN con señales sintéticas:** error de hasta ±1 cent entre 50 y 700 Hz, y de hasta ±3 cents
  entre 700 y 1400 Hz. Se prueban tonos puros y tonos con armónicos; estos incluyen casos con una fundamental
  débil, como ocurre con las cuerdas graves en el micrófono de un teléfono. Se prueban 44,1 y 48 kHz.
- **Señales sin lectura:** silencio, ruido blanco y tonos fuera del rango no deben llegar a mostrar una lectura
  estable. La prueba de ruido usa semillas fijas.
- **PCM:** valores extremos, bloques de distinto tamaño y bloques con un número impar de bytes.
- **Notas:** A4, cambios de octava (B3/C4), cents positivos y negativos, y límites entre notas.
- **Estabilización:** primera lectura, saltos breves de octava, cambio real de nota, histéresis y pérdida de
  señal, con un reloj controlado.
- **Controlador, con audio y permisos falsos:** permiso concedido, denegado y denegado permanentemente; regreso
  desde Ajustes; interrupción; fallos del stream; cambio de frecuencia de muestreo; y paso a segundo plano
  durante el inicio.
- `flutter analyze` y `flutter test` deben terminar sin errores.

### Pruebas en el teléfono

Se hacen en modo profile, en una habitación silenciosa y con el teléfono a unos 30 cm de la guitarra. Se anotan el
modelo del teléfono, la versión de Android, la fuente de audio y la configuración efectiva.

1. **Primera prueba, antes de conectar la UI.** Con cada fuente de audio, se toca varias veces cada cuerda al
   aire. Para usar `record`, al menos una fuente debe cumplir todo esto:
   - Las seis cuerdas muestran la nota y la octava correctas, y mantienen una lectura estable durante al menos
     2 segundos después del ataque.
   - Mientras suena la cuerda, se reciben al menos 15 lecturas por segundo.
   - No hay pausas de más de 150 ms entre bloques de audio.
   - Comparada con un afinador fiable y con la cuerda ya estable, la diferencia es de hasta ±3 cents.
2. **Demora:** la primera lectura aparece en unos 300 ms desde que se toca la cuerda. Se puede medir con un video
   a cámara lenta. Es un objetivo inicial y, por sí solo, no obliga a pasar a B.
3. **Uso real:** se prueba con notas en varios trastes, una cuerda desafinada y el permiso denegado y concedido
   desde Ajustes. También se prueba al pasar a segundo plano y volver, en una llamada, con audífonos Bluetooth
   y con música en otra app. La app no debe bloquearse ni dejar el micrófono activo en segundo plano.
4. **APK release:** se instala y funciona en modo avión, y se revisan sus permisos finales.

Para comparar los cents hace falta un afinador fiable con A4 = 440 Hz. Puede ser uno físico o de software en
otro dispositivo.

### Cuándo pasar a B

Si ninguna fuente de audio pasa la primera prueba, primero hay que determinar si el problema está en la captura
o en el detector. Para eso, se analiza el PCM recibido en memoria: nivel, pausas y frecuencia de muestreo. Se
comprueba también que las pruebas sintéticas pasen.

- **Si falla el detector**, se ajusta el detector.
- **Si falla la captura**, se muestran los resultados al usuario antes de implementar
  `AudioRecord` en Kotlin detrás de `AudioSource`. La detección, el contrato y la UI no cambian.
- Si el teléfono no capta bien las notas graves con ninguna fuente, B tampoco lo resolvería. En ese caso se
  revisa el problema con el usuario en vez de pasar a B automáticamente.

## 11. Orden de trabajo y coordinación

1. Preparar el entorno y comprobarlo con `flutter doctor`.
2. Crear el proyecto Flutter, añadir las dependencias y compilarlo en el teléfono.
3. Crear y probar sin teléfono el detector, la conversión de notas y la estabilización.
4. Añadir la captura, el controlador y la pantalla de diagnóstico.
5. Hacer la primera prueba en el teléfono y elegir la fuente de audio, o revisar la captura.
6. Publicar en el código el contrato y el controlador falso para la UI. Esto puede adelantarse al paso 3 si la
   sesión de UI está lista.
7. Integrar la UI aprobada, quitar la pantalla de diagnóstico, completar las pruebas y generar el APK.

- El contrato está en `lib/core/tuner/`. La sesión de UI trabaja en `lib/ui/` y `design/`; esta sesión, en el resto.
  `lib/main.dart`, `pubspec.yaml` y `android/` son de esta sesión; la sesión de UI le pide los cambios que
  necesite ahí, incluidos los recursos gráficos y las fuentes.
- Los cambios en el contrato se coordinan entre ambas sesiones. Los que afecten al comportamiento visible los
  decide el usuario.
- La UI se construye en `feature/tuner-ui`, en otro worktree, y allí se integran los commits de
  `feature/tuner-audio`. El usuario decide cómo integrar la UI en esta rama antes de conectarla.
- La falta de un diseño de UI aprobado no bloquea los pasos 1 a 6, pero sí el paso 7.

## 12. Decisiones que quedan para quien lo construya

- Los nombres internos, la división en archivos dentro de cada carpeta y la forma de compartir los búferes.
- Los detalles de implementación de YIN, siempre que cumpla las pruebas de precisión y rendimiento.
- La versión estable concreta de Flutter, si cumple los requisitos de la sección 4, y la versión de
  `permission_handler`.
- El diseño de la pantalla de diagnóstico.
- Los ajustes de los valores iniciales según las pruebas. Deben quedar anotados con su motivo. Si alguno cambia
  el comportamiento visible o reduce los criterios de la sección 10, se consulta al usuario.

## 13. Referencias

Consultadas el 2026-11-29:

- [`record` 7.2.0](https://pub.dev/packages/record) y su [registro de cambios](https://pub.dev/packages/record/changelog)
- [`RecordConfig`](https://pub.dev/documentation/record_platform_interface/latest/record_platform_interface/RecordConfig-class.html)
- [`AndroidRecordConfig`](https://pub.dev/documentation/record_platform_interface/latest/record_platform_interface/AndroidRecordConfig-class.html)
- [`AudioRecorder`](https://pub.dev/documentation/record/latest/record/AudioRecorder-class.html)
- [README de `record_android`](https://github.com/llfbandit/record/blob/main/record_android/README.md)
- [`pitch_detector_dart` 0.0.7](https://pub.dev/packages/pitch_detector_dart)
