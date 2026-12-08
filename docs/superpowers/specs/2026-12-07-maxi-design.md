# Maxi Tuner: rediseño con Maxi

Fecha: 2026-12-07. Modifica el aspecto definido en `2026-11-29-ui-design.md` (en adelante, "el diseño de la UI").
Todo lo que este documento no cambia sigue igual: estados, avisos y sus textos, cuándo la nota está afinada
(±5 / ±7 cents), el movimiento de la aguja, la accesibilidad y la distribución general.

Las marcas **[Usuario]** son decisiones del usuario. El resto son propuestas mías que el usuario puede corregir.

## 1. Intención

**[Usuario]** La pantalla actual es demasiado simple. La app se llama Maxi por el caniche del usuario, y quiere que
la app lo refleje con un toque animado, **sin perder seriedad**: sigue siendo una herramienta para afinar.

### Objetivos

- Maxi aparece en la pantalla como un compañero que reacciona a lo que pasa, sin tapar ni distraer de la aguja,
  la nota y el verde.
- Paleta, letra y aguja nuevas, más cálidas.
- Un icono propio en lugar del de Flutter.

### Lo que haría fracasar el rediseño

- Que Maxi compita con la aguja: que se mueva tanto que cueste leer si la nota está alta, baja o afinada.
- Que su reacción contradiga al afinador, por ejemplo, que celebre cuando la zona no está verde.
- Que el icono no se reconozca al tamaño de la pantalla de inicio.

### Fuera de este rediseño

- Otras pantallas, ajustes o la elección de temas por parte del usuario.
- Sonidos o vibración.
- Un tema oscuro: los colores son fijos, como hasta ahora.

## 2. Enfoques considerados

**Protagonismo de Maxi:** A, Maxi como personaje que reacciona; B, Maxi como sello (logo pequeño y detalles);
C, solo inspiración en colores y movimiento. Recomendé B. **[Usuario] Eligió A.**

**Variante de A** (maquetas animadas): A1, Maxi sentado junto a la nota; A2, su cabeza como eje de la aguja; A3,
Maxi que se asoma desde detrás del panel. **[Usuario] Eligió A1 · Compañero.**

**Cómo construirlo:**

| Enfoque | A favor | En contra |
|---|---|---|
| **1. Dibujar a Maxi con código, como la aguja (elegido)** | Las maquetas ya son círculos y óvalos; reproduce el movimiento visto; sin dependencias; se prueba como el resto | Un dibujo más detallado, tipo ilustración a mano, sería difícil |
| 2. Animación de un editor (Rive o Lottie) | Permite un dibujo mucho más rico | Requiere un programa aparte y una librería; demasiado para este dibujo |
| 3. SVG con piezas animadas | Término medio | Añade una librería y hay que mantener el dibujo y el código sincronizados |

**[Usuario] Eligió el 1**, que era el recomendado.

**Icono:** se mostraron L1–L4 (retrato, afinando, monograma, silueta), luego G1–G3 (con guitarra) y seis variantes
de G3. **[Usuario] Eligió G3e:** la cabeza de Maxi con una guitarra cruzada detrás y un arco de marcas de afinador
encima.

## 3. Estilo

**[Usuario]** Paleta "crema cálido", letra Fredoka, aguja con hueso y Maxi blanco.

### Colores

Fijos, también con el tema oscuro del teléfono. Reemplazan la tabla del diseño de la UI.

| Uso | Antes | Ahora |
|---|---|---|
| Fondo (pantalla, barras del sistema e inicio de Android) | `#CFE0EA` | `#F4ECDF` |
| Texto, escala, eje, botones y contorno de Maxi | `#172B52` | `#3B2A1F` |
| Texto de los botones | `#FFFFFF` | `#FFFFFF` |
| Aguja | `#B51246` | `#C2452D` |
| Zona central normal | `#9DBCCD` | `#E3D4BE` |
| Zona central afinada | `#179579` | `#2F8A56` |
| Pelo de Maxi | — | `#F7F3EC` |
| Guitarra del icono: caja / mástil | — | `#D9954A` / `#6E4126` (madera clara, supuesto: el usuario no cambió el color) |

### Letra

- **[Usuario]** Fredoka reemplaza a Cabin en toda la app: nota y octava en SemiBold (600); títulos y botones de
  los avisos en SemiBold; el resto de los avisos en Regular (400). Mismos tamaños que hoy.
- Se empaqueta como recurso local con su licencia (SIL OFL 1.1), sin `google_fonts` ni descargas, igual que Cabin.
  Antes de agregarla se lee la licencia y se anota su origen y versión en `docs/device-testing.md`.
- Cabin y su licencia se eliminan del proyecto.
- El ♯ se sigue dibujando como trazo, salvo que Fredoka lo tenga y se vea bien; quien lo construya lo decide
  comparando ambos.
- Fredoka es más ancha que Cabin. La octava se coloca justo después de la letra según su ancho real.

### Aguja

**[Usuario]** Aguja "con hueso". En el lienzo del medidor (360 × 560), con el eje en (30, 330) y la aguja a 0 cents:

- Barra: línea de (30, 330) a (286, 330), de 5 de grosor, extremos redondeados.
- Hueso en la punta, centrado en x = 286: un rectángulo de 20 × 8 con esquinas de 3, y cuatro círculos de radio 5
  en (273, 325), (273, 335), (294, 325) y (294, 335).
- Mismo color, giro, posición de reposo (-57 cents, 50 % de opacidad) y suavizado que la aguja actual. El eje
  sigue siendo un círculo de radio 17 en (30, 330).

## 4. Maxi en la pantalla

### Dibujo

Maxi está sentado en el panel inferior, a la derecha de la nota, mirando hacia la aguja (hacia la izquierda).
Se dibuja con `CustomPainter` en coordenadas propias y se refleja horizontalmente. En coordenadas del panel
(360 de ancho, multiplicadas por `s` como el resto), su origen local está en (330, 30) con `scale(-1, 1)`, así que
ocupa aproximadamente de x = 207 a 330 y de y = 49 a 184.

**Técnica del pelo:** cada grupo se dibuja dos veces: primero todas sus formas con contorno de 5 en color tinta,
y luego las mismas formas rellenas de blanco sin contorno. Así los rizos se funden en una sola silueta.

Formas, en coordenadas locales (`c` círculo x, y, r; `e` elipse x, y, rx, ry; `r` rectángulo x, y, ancho, alto,
radio de esquina):

| Grupo (orden de dibujo) | Formas | Pivote |
|---|---|---|
| Cola | línea de (26, 112) a (12, 96), grosor 5, tinta; `c` 9, 91, 10 | (26, 112) |
| Cuerpo | `e` 52, 120, 31, 22 · `c` 37, 124, 19 · `c` 80, 102, 17 · `r` 74, 108, 12, 36, 6 · `c` 81, 145, 8 · `c` 53, 146, 8 · `r` 70, 66, 20, 44, 8 | — |
| Cabeza | `c` 74, 40, 12 · `c` 87, 32, 13 · `c` 99, 41, 10 · `c` 86, 60, 20 · `r` 96, 54, 27, 14, 7 · nariz: `c` 122, 60, 4.3 en tinta | (80, 80) |
| Ojo | abierto: `c` 92, 54, 2.9 en tinta · contento: arco de (87.5, 56) a (96.5, 56) con control en (92, 50.5), grosor 2.6 | — |
| Oreja (encima de la cabeza) | `e` 73, 70, 9, 18 · `c` 73, 88, 9 | (73, 54) |

### Reacciones

Tres ánimos, derivados del estado que ya calcula la pantalla:

| Ánimo | Cuándo | Oreja | Cabeza | Ojo | Cola |
|---|---|---|---|---|---|
| Tranquilo | Sin lectura (`TunerStarting` o `TunerListening` sin lectura) | 0° | 0° | abierto | quieta |
| Atento | Con lectura, no afinada | -16° | inclinada hacia la nota: `clamp(-cents × 0.45, -14°, 14°)` | abierto | quieta |
| Contento | Con lectura y afinada (mismo criterio que la zona verde) | -30° | 0° | contento | se mueve |

- Los ángulos son locales: negativo levanta la oreja y, en la cabeza, levanta el hocico cuando la nota está alta.
- **Cola:** `amplitud × 28° × sin(2π × 2,4 Hz × t)`. La amplitud pasa de 0 a 1 al entrar en "contento" y vuelve a
  0 al salir. La cola se mueve mientras la nota siga afinada, como en la maqueta.
- **Salto:** al entrar en "contento", la cabeza sube 10 y el cuerpo 6 (unidades locales) y vuelven, con forma de
  medio seno, en 0,6 s. No se repite hasta salir y volver a entrar.
- **Suavizado:** oreja, cabeza y amplitud de la cola usan el mismo método que la aguja,
  `valor += (destino − valor) × (1 − exp(−dt / τ))`, con τ = 100 ms para la oreja, 130 ms para la cabeza y
  160 ms para la amplitud (valores iniciales equivalentes a la maqueta).
- **Ticker:** se mueve solo mientras algo no ha llegado a su destino o la cola se mueve. Con Maxi quieto, no hay
  fotogramas, como ocurre con la aguja.
- **Animaciones reducidas** (`MediaQuery.disableAnimations`): las poses cambian al instante, sin salto y con la
  cola quieta.

### Con avisos

Cuando el panel muestra un aviso (los cuatro estados de la tabla del diseño de la UI), **Maxi no se dibuja**,
porque el aviso necesita todo el ancho. Vuelve al desaparecer el aviso.

### Espacio para la nota

La nota no debe tocar a Maxi. Se reserva para la nota el ancho desde x = 26 hasta x = 200 (por `s`). Si una nota
como "G♯3" no cabe con su tamaño normal, se reduce su escala hasta caber, manteniendo la línea base.

### Accesibilidad

Maxi es decorativo: TalkBack lo ignora y las descripciones del medidor no cambian.

## 5. Icono

**[Usuario] G3e:** sobre fondo crema, un arco de marcas de afinador encima, la guitarra cruzada detrás y la cabeza
de Maxi contento (ojos contentos, oreja levantada -28°) delante.

- En un lienzo de 108 × 108 (el de los iconos adaptables de Android):
  - Arco: centro (54, 64), radio 44, marcas cada 10° de 30° a 150°; largas (7) cada 30°, cortas (4) el resto,
    grosor 1,6 en tinta; la marca de 90° en rojo de la aguja y grosor 3.
  - Guitarra: caja con centro inferior en (76, 86), girada -38°, escala 0,46. Caja = círculos (0, 0, r 21) y
    (0, -27, r 16) en madera clara, con contorno; mástil `r` -4, -92, 8, 62; pala `r` -6,5, -108, 13, 19; boca
    `c` (0, -13, r 6) y puente en tinta; tres cuerdas finas en crema.
  - Cabeza: las formas de la cabeza y la oreja de la sección 4, con `translate(22, 26) scale(0.6)
    translate(-50, -10)`.
- Todo dentro del área segura del icono adaptable (círculo de radio 33 centrado), salvo el arco, que puede
  acercarse al borde.
- **Generación:** el icono se dibuja con el mismo código Dart que Maxi. Un script del proyecto genera las imágenes
  que Android necesita: el icono adaptable (Android 8 o posterior, fondo crema y primer plano) y los PNG para
  Android 7 y 7.1. Los archivos generados se guardan en el repositorio. No se instalan programas ni paquetes de
  ejecución; un paquete solo de desarrollo necesita la aprobación del usuario.
- La pantalla de inicio de Android usa el fondo `#F4ECDF`, sin icono, igual que hoy con el celeste.

## 6. Construcción y coordinación

- **[Usuario]** Lo construye esta sesión (`maxi-tuner-ae`), aunque toca `lib/ui/`, que hizo la otra sesión. La otra
  sesión no debe tocar `lib/ui/` mientras tanto; el usuario se lo indica si la usa.
- Propuesta: rama local `feature/maxi-design` desde `master` (`c99f2f1`), con commits locales. Unir a `master` y
  hacer push solo con la aprobación del usuario.
- Maxi va en su propio widget y painter dentro de `lib/ui/`. El cálculo de ánimo, poses y suavizado se separa de
  los widgets para probarlo por su cuenta, como la aguja.
- Al animarse Maxi solo se vuelve a dibujar Maxi (`repaint` y `RepaintBoundary`), no la aguja ni la pantalla.
- Se actualiza `android/app/src/main/res/values/colors.xml` al nuevo fondo, en todos los temas.
- La vista previa (`lib/ui/preview_main.dart`) se mantiene y debe mostrar los tres ánimos de Maxi.

## 7. Validación

### Pruebas automáticas

- **Ánimo:** sin lectura → tranquilo; con lectura → atento; afinada → contento; vuelta atrás en cada caso; usa el
  mismo criterio ±5/±7 que la zona, incluido el cambio de nota.
- **Poses:** inclinación de la cabeza limitada a ±14° y con el signo correcto para nota alta y baja; salto una sola
  vez por entrada en "contento".
- **Movimiento:** suavizado equivalente a 60 y 120 Hz; el Ticker se detiene con Maxi quieto y la cola parada, no
  salta al reactivarse y se libera al cerrar la pantalla; animaciones reducidas.
- **Pantalla:** Maxi presente sin aviso y ausente con cada aviso; Maxi fuera de las descripciones de TalkBack;
  "A2" y "G♯3" sin tocar a Maxi en 320 × 568, 360 × 760 y 412 × 915, con texto normal y al 200 %.
- **Aguja:** el hueso gira con la aguja y respeta la posición de reposo.
- **Icono:** el script genera todos los tamaños esperados.
- `flutter analyze` y `flutter test` sin errores.

### Pruebas en el teléfono

Instalar requiere la confirmación del usuario.

1. Con la vista previa, el usuario revisa los colores, Fredoka, la aguja, los tres ánimos de Maxi y los avisos.
2. Con la guitarra: Maxi no distrae de la aguja; su reacción coincide siempre con el verde; la cola no molesta si
   la nota queda afinada mucho tiempo. Según el resultado, se ajustan amplitudes y τ.
3. El icono en la pantalla de inicio del teléfono y la pantalla de inicio de la app.
4. En modo profile, que el movimiento sea fluido y que el Ticker se detenga con Maxi quieto.

## 8. Decisiones que quedan para quien lo construya

- Nombres internos y división en archivos dentro de `lib/ui/`.
- La forma exacta de generar los PNG del icono, dentro de lo indicado en la sección 5.
- Usar el ♯ de Fredoka o el trazo dibujado.
- Pequeños ajustes de posición de Maxi si al escalar a 320 de ancho choca con algo.

Los cambios visibles de colores, letra, dibujo, reacciones o icono los decide el usuario.
