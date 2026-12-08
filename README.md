# Maxi Tuner

Afinador cromático de guitarra para Android, sin anuncios ni conexión a internet.

Escucha el micrófono, reconoce la nota más cercana entre las 12 notas de la escala y muestra con una aguja cuántos
cents le faltan o le sobran. No usa afinaciones ni cuerdas predefinidas: sirve para cualquier afinación.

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

## Estructura

| Carpeta | Contenido |
|---|---|
| `lib/core/audio/` | Captura del micrófono (paquete `record`, PCM de 16 bits) |
| `lib/core/pitch/` | Ventanas de audio y detector YIN |
| `lib/core/music/` | Conversión entre frecuencias, notas y cents |
| `lib/core/tuner/` | Motor del afinador: permisos, estados y estabilización de la lectura |
| `lib/ui/` | Pantalla de la aguja |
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
- Fuente [Cabin](https://github.com/impallari/Cabin), bajo la licencia SIL Open Font License 1.1
  (`assets/fonts/OFL.txt`).
