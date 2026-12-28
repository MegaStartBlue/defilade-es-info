# Cómo se prueba el mod

Cada cambio pasa por tres filtros antes de publicarse.
Los dos primeros son automáticos; el tercero lo hace una persona en el juego.

## 1. Comprobaciones automáticas

`node tools/install.js` y `node tools/build-package.js` las ejecutan siempre, y no instalan ni empaquetan nada si alguna falla.

| Comprobación | Qué detecta |
|---|---|
| `tools/check.js` | Textos con marcadores (`%d`, `%s`) que no coinciden con el original y reglas de traducción mal escritas. |
| `tools/check-scripts.js` | Errores de sintaxis y de tipos en los scripts `.gd`, analizados con Godot 4.7.1, la misma versión del juego. |
| `tools/check-features.js` | Fallos del historial, la cámara, la munición, la identificación de unidades, las teclas y los ajustes (`tests/*_test.gd`). |

`check-scripts.js` necesita Godot 4.7.1 en `.tools/godot/` (fuera de git).
Se descarga de https://github.com/godotengine/godot/releases/tag/4.7.1-stable (`Godot_v4.7.1-stable_win64.exe.zip`) y se verifica con su `SHA512-SUMS.txt`.

`node tools/compare-translator.js` se ejecuta a mano cuando cambia `translator.gd`: compara sus traducciones con las de la versión guardada en git.

## 2. Instalación de prueba

```
node tools/install.js --wait
```

Espera a que se cierre Defilade, instala, guarda una copia de lo anterior en `backups/` y comprueba que los archivos instalados son idénticos a `mod/`.
Si el juego se vuelve a abrir antes de tiempo, no instala nada y lo dice.

Para volver atrás, se copia la carpeta de `backups/` que corresponda sobre la carpeta del juego.

## 3. Prueba en el juego

Se hace una sola vez por tanda de cambios, no por cada cambio.
Con F2 activado, se recorren estas pantallas y se manda una captura de cada una:

| # | Dónde | Qué debe pasar |
|---|---|---|
| 1 | Menú principal | Textos en español y la versión del mod abajo. |
| 2 | Partida, F2 sin señalar nada | La chuleta "Qué gana a qué" sale a la izquierda, sin tapar la barra de arriba. |
| 3 | Mover el ratón por el mapa | Sigue la chuleta; no aparece ninguna ficha de unidad. |
| 4 | Construcción: I+D | Solo se ve la ayuda del juego; el panel no sale vacío. |
| 5 | Construcción: tanque | Panel compacto a la izquierda de la pantalla, sin tocar la ayuda del juego. |
| 6 | Ejército: tanque | Panel completo a la izquierda de la columna de tarjetas, sin taparlas. |
| 7 | Menú de pausa con F2 activado | El panel desaparece mientras el ratón está sobre el menú. |
| 8 | Fin de partida | El informe de batalla en español. |
| 9 | Menú principal, pulsar F2 | No sale nada. Si el panel estaba abierto al salir de la partida, se cierra solo. |
| 10 | Volver al menú tras una partida | Arriba a la derecha sale la tarjeta de la última partida, sin tapar nada; "Ver historial" abre la lista y Escape la cierra. |

Al cerrar el juego se revisan dos registros:

- `%APPDATA%\Godot\app_userdata\Defilade\logs\godot.log`: no debe haber `SCRIPT ERROR`. Solo aparecen los fallos al cargar: la versión de Steam del juego calla los errores de un script en marcha, así que un registro limpio no prueba que todo funcione.
- `%APPDATA%\Godot\app_userdata\Defilade\defilade_zh\registro.txt`: resumen de cada batalla, con las líneas `RARO` y `FALLO`. Solo lo escribe la copia instalada desde el proyecto; `node tools/patch-status.js` enseña el final.
- `%APPDATA%\Godot\app_userdata\Defilade\defilade_zh\ficha_registro.txt`: una línea por cada tarjeta que mostró el panel, con su modo (corto, completo u oculto) y su posición. Sirve para revisar la colocación sin capturas.

## 4. Publicación

Solo cuando las ocho pruebas salen bien y el registro está limpio.
Los arreglos se juntan en tandas: no se publica una versión por cada cambio pequeño.

## Cámara libre y menú del mod

Se comprueban en una batalla real, porque las pruebas automáticas usan una cámara simulada:

- Mantener Q y E en los dos modos, también en pausa, al seguir una unidad y con la tecla cambiada en los atajos del juego.
- Mayús con el botón central: gira e inclina sin mover el sitio.
- F5 después de desactivar y activar el módulo en plena partida.
- Rueda con el ratón en una esquina, también en pausa: el punto señalado no se mueve. Al seguir una unidad, sigue centrada.
- Barras de munición: solo en unidades propias, y ninguna al desactivar el módulo.
- Identificación: marco en las propias, barra en las aliadas y marco rojo con esquina en las enemigas, con zoom y sin él.
  El número de grupo y el punto de aviso se ven enteros, también al seleccionar, y no queda nada al desactivar el módulo.
- Informar de un fallo: el informe se lee entero, Escape cierra el menú, y no contiene rutas ni el nombre de usuario.
- Escribir una nota (L): ninguna tecla del mod responde.
- Menú del mod abierto: ninguna tecla llega a la batalla y Escape solo cierra el menú.
- "Todo el mod" en plena batalla: el juego queda en inglés y sin nada del mod, también las tarjetas de construcción, y vuelve entero al encenderlo.
- Arrancar con la traducción apagada: el juego sale en inglés y el resto del mod funciona. Al encenderla, el menú pide reiniciar.
- Arrancar con todo apagado: el juego sale como sin el mod, salvo el enlace al menú al pie del menú principal.
