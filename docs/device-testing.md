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

Pendiente: modelo y versión de Android. No se anota el número de serie.

## Comprobaciones pendientes

El usuario decidió dejar las pruebas en el teléfono para el final. **Nada de esta lista se ha probado todavía.**

### Requieren el SDK de Android

- [ ] Completar el asistente de Android Studio, sin el emulador, e instalar los componentes del plan.
- [ ] Aceptar las licencias con `flutter doctor --android-licenses` (lo hace el usuario).
- [ ] Comprobar que `flutter doctor` no informe de problemas en "Android toolchain".
- [ ] Generar el APK de depuración.

### Requieren el teléfono

- [ ] Comprobar que `flutter devices` lo muestre y que tenga Android 7 (API 24) o posterior.
- [ ] Abrir la app y comprobar que la pantalla no se apague (Tarea 1).
- [ ] Comparar las fuentes de audio con la guitarra y medir el rendimiento (Tarea 7).
- [ ] Conectar la UI, probar la versión final y revisar los permisos del APK (Tarea 8).

## Fuente Cabin

- **Origen:** [`impallari/Cabin`](https://github.com/impallari/Cabin/tree/70efa8c3179359cc50b01ca184fec8a694156140),
  commit `70efa8c3179359cc50b01ca184fec8a694156140`. Son los archivos de `fonts/TTF/` y el `OFL.txt` de la raíz,
  sin modificar.
- **Licencia:** SIL Open Font License 1.1, leída el 2026-11-29. Permite distribuir la fuente con la app si se
  incluyen el aviso de copyright y la licencia. Por eso `OFL.txt` también se incluye en la app.
- **Comprobaciones:** Regular (peso 400) y Bold (peso 700) son archivos estáticos. Incluyen A–G, los números y los
  caracteres `áéíóúñÁÉÍÓÚÑ¿¡`. Ninguno incluye `♯` (U+266F), así que lo dibuja la UI.

| Archivo | SHA-256 |
|---|---|
| `Cabin-Regular.ttf` | `000cb4e6208ed687cc7f8a2ed6cdda5f9e2dcb84ac3eeba4818e1b985516fe6f` |
| `Cabin-Bold.ttf` | `6a88be627ca9fd44fa011aada32f5207c3149f026fcaef04bf3ebce2e9798fd9` |

- [ ] Comprobar que el APK incluya las dos fuentes y `OFL.txt` (requiere el SDK de Android).
