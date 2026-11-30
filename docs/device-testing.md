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
