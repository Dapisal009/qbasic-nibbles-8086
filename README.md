# QBasic Nibbles — 8086 Assembly (`emu8086`)

## Características principales

* **Pantalla de inicio y Game Over:** Flujo completo con título inicial (`PRESS ENTER TO START`), pantalla de derrota con puntaje final (`FINAL SCORE`) y reinicio inmediato con `ENTER` o salida con `ESC`.
* **HUD dinámico en tiempo real:** Muestra el título (`QBASIC NIBBLES`) en la esquina superior izquierda y el contador de puntaje (`SCORE: 0000`) actualizado automáticamente en la esquina superior derecha.
* **Crecimiento y colisiones:** Generación pseudoaleatoria de comida (`0FEh`) en celdas libres, crecimiento continuo de la serpiente sin borrar la cola al comer y detección instantánea de colisiones contra los cuatro bordes de la pantalla y contra el propio cuerpo.
* **Renderizado directo en memoria de video (`0B800h`):** Escritura directa sobre el segmento de memoria del adaptador CGA en modo texto `03h` (`80x25`) con buffer circular (`snake_buf`) de complejidad $O(1)$ para un movimiento fluido y sin parpadeos.
* **Efectos de sonido duales vía BIOS (`INT 10h`):** Dos patrones acústicos distintos sin bloquear el ciclo de ejecución del juego:
  1. **Comer / Sumar punto (`sfx_eat`):** Pulso corto único.
  2. **Derrota / Game Over (`sfx_lose`):** Ráfaga de alerta de tres pitidos consecutivos.

---

## Controles del juego

| Tecla | Acción |
| :--- | :--- |
| `ENTER` | Iniciar partida / Volver a jugar en Game Over |
| `W` o `Flecha Arriba` | Mover hacia arriba |
| `S` o `Flecha Abajo` | Mover hacia abajo |
| `A` o `Flecha Izquierda` | Mover hacia la izquierda |
| `D` o `Flecha Derecha` | Mover hacia la derecha |
| `ESC` | Salir del juego y restaurar consola |

---

## Requisitos y ejecución en `emu8086`

1. Descarga o clona este repositorio y abre el archivo fuente `.asm` en **emu8086**.
2. Haz clic en **Emulate** en la barra superior.
3. En la ventana del emulador, verifica que el control deslizante **`step delay ms`** esté ajustado en **`0`** para obtener la velocidad fluida óptima.
4. Presiona **Run** y pulsa `ENTER` dentro de la pantalla negra del emulador para empezar a jugar.

---

## Arquitectura técnica y decisiones de diseño

* **Estructura de datos (`snake_buf`):** Buffer circular de 512 palabras (`DW`) gestionado mediante los punteros `head_idx` y `tail_idx` con enmascaramiento binario (`AND BX, 1022`), evitando desplazar arreglos en memoria en cada fotograma.
* **Mapeo directo a memoria de video CGA (`0B800h`):** Replica la técnica del *QBasic Nibbles* original escribiendo caracteres de bloque (`DBh` y `FEh`) y atributos de color directamente en `0B800h`, evitando el error de hardware emulado `unsupported video mode: 4h` de `emu8086` y garantizando respuesta instantánea.
* **Lectura de teclado sin latencia:** Drenado completo del buffer de teclado de BIOS (`INT 16h`, funciones `01h` y `00h`) antes de cada paso de movimiento, bloqueando giros de $180^\circ$ sobre sí misma.

## Video de Demostración
* **YouTube:** https://youtu.be/pjSjalSeqP8

  
