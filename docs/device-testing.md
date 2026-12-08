# Entorno y pruebas en el teléfono

## Versiones (2026-11-29)

| Herramienta o paquete | Versión |
|---|---|
| Flutter | 3.50.1 (estable) |
| Dart | 3.14.0 |
| Android Studio | 2026.2.2 Patch 3 (2026.2.2.11) |
| `record` / `record_android` | 7.2.0 / 2.3.0 |
| `permission_handler` / `permission_handler_android` | 13.0.2 / 14.1.1 |
| `material_ui` (incluido en la plantilla de Flutter) | 1.11.1 |

Configuración de Android: `minSdk` 24, `compileSdk` 37 y `targetSdk` 36. Los valores predeterminados de Flutter
3.50.1 son 24, 36 y 36.

## Teléfono

Redmi Note 13 Pro+ 5G (23090RA98G), Android 16 (API 36), arm64-v8a. No se anota el número de serie.

## Comprobaciones

El usuario decidió dejar las pruebas en el teléfono para el final. Se retomaron el 2026-11-30. Solo está comprobado
lo que aparece marcado.

### Requieren el SDK de Android

- [x] Completar el asistente de Android Studio e instalar los componentes del plan: plataformas 36 y 37.0,
      Build-Tools 36.0.0, Platform-Tools, Command-line Tools 22.0, NDK 28.2.13676358 y CMake 4.1.2. El asistente
      también instaló el emulador y una imagen de Android, que no se usan.
- [ ] Aceptar las licencias con `flutter doctor --android-licenses` (lo hace el usuario).
- [ ] Comprobar que `flutter doctor` no informe de problemas en "Android toolchain".
- [x] Generar el APK de depuración (2026-11-30, 6,6 minutos la primera vez).
- [x] Confirmar que el APK compile con la orientación vertical y los temas de inicio (Tarea 6). En el APK,
      `screenOrientation` es `portrait` y `app_background` es `#CFE0EA`. Falta verlo en el teléfono.

### Requieren el teléfono

- [x] Comprobar que `flutter devices` lo muestre y que tenga Android 7 (API 24) o posterior.
- [ ] Abrir la app y comprobar que la pantalla no se apague (Tarea 1).
- [ ] Comprobar que la app quede en vertical y que el fondo de inicio sea `#CFE0EA` con los temas claro y oscuro.
- [ ] Comparar las fuentes de audio con la guitarra y medir el rendimiento (Tarea 7).
- [ ] Conectar la UI, probar la versión final y revisar los permisos del APK (Tarea 8).

### Qué revisar al probar la captura

Estos datos salen del código de `record` 7.2.0 y `record_android` 2.3.0. **No se han probado en el teléfono.**

- **Tamaño de los bloques:** en Android, `streamBufferSize` se mide en bytes. Si no se define, cada bloque ocupa
  el doble del búfer mínimo de `AudioRecord` y solo se entrega cuando está lleno. En algunos teléfonos, esto
  podría dar menos de 15 lecturas por segundo. En ese caso, probar con 4096 bytes: unos 46 ms de audio mono a
  44,1 kHz, igual que el avance entre ventanas.
- **Música de otras apps:** con `pauseResume`, la app pide el foco de audio. Otras apps podrían pausar su música
  mientras el afinador escucha.
- **Fuente de audio:** `record` no incluye los ajustes de Android al avisar de un cambio de configuración. La app
  conserva los que pidió, así que la fuente del diagnóstico es la solicitada, no una confirmación de Android.

## Fuente Fredoka

Reemplaza a Cabin desde el rediseño con Maxi (2026-12-07).

- **Origen:** [`google/fonts`](https://github.com/google/fonts/tree/9fafeffb0e3eb30a65af162335a04498692279f8/ofl/fredoka),
  commit `9fafeffb0e3eb30a65af162335a04498692279f8`, carpeta `ofl/fredoka`. `Fredoka[wdth,wght].ttf` se guarda sin
  modificar como `assets/fonts/Fredoka-Variable.ttf`, junto con su `OFL.txt`. Según `METADATA.pb`, viene de
  `googlefonts/Fredoka-One`, commit `35c584ff23450c9bcdf8819706e12fcdeefe1712`.
- **Licencia:** SIL Open Font License 1.1, leída el 2026-12-07. No declara nombres reservados. Permite distribuir
  la fuente con la app si se incluyen el aviso de copyright y la licencia, por eso `OFL.txt` va en la app.
- **Comprobaciones:** es una fuente variable (ancho 75–125, peso 300–700); la app elige el peso con
  `FontVariation`: 400 y 600. Incluye A–G, los números y `áéíóúñÁÉÍÓÚÑ¿¡`. No incluye `♯` (U+266F), así que lo
  sigue dibujando la UI.

| Archivo | SHA-256 |
|---|---|
| `Fredoka-Variable.ttf` | `2ba02e68b152868aef9ba28e24b3648c7d457fe6f25c761f2c2c53fb61a73fc8` |
| `OFL.txt` | `5c9e7eee5c6b25f4b05b8d53b2e470ea4962f9ced742d044a98f7d95d1375bab` |

- [x] Comprobar que el APK incluya Fredoka y `OFL.txt` (APK profile del rediseño, 2026-12-07).

## APK de depuración (2026-11-30)

- **Versiones de Android:** `minSdk` 24, `compileSdk` 37 y `targetSdk` 36. Nombre e ID correctos: `Maxi Tuner` y
  `com.maxituner.maxi_tuner`.
- **Permisos:** `RECORD_AUDIO`, `INTERNET` y el permiso interno `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`. En esta
  versión, `INTERNET` viene de la plantilla de Flutter para depuración. **La versión release no debe incluirlo**;
  se comprueba en la Tarea 8.
- **Licencias del SDK:** para instalar los componentes y compilar bastó `android-sdk-license`, aceptada en el
  asistente. En la última comprobación, `flutter doctor` todavía indicaba que faltaban otras por aceptar.

## Rediseño con Maxi (2026-12-07)

- **APK:** profile, arm64, 26,9 MB, de la rama `feature/maxi-design`. Con `aapt2`: `app_background` e
  `ic_launcher_background` son `#F4ECDF`; incluye `mipmap-anydpi-v26/ic_launcher.xml`, los PNG del icono para
  Android 7 y del primer plano adaptable, `Fredoka-Variable.ttf` y `OFL.txt`.
- **Instalación:** por depuración inalámbrica, con la confirmación del usuario. Arranque en frío de 1,6 s, permiso
  del micrófono conservado y sin errores en el registro.
- **Prueba del usuario con la guitarra:** "está bien". Pidió que Maxi siguiera moviendo la cola un rato al apagarse
  la nota afinada; se propuso mantenerlo unos 2 s y el usuario decidió dejarlo como está.
- **No comprobado en el teléfono:** los avisos del micrófono, TalkBack, las animaciones reducidas, el texto grande
  y la fluidez medida en modo profile. Las pruebas automáticas cubren esos casos.
