# Cómo se prueba el mod

Cada cambio pasa por tres filtros antes de publicarse.
Los dos primeros son automáticos; el tercero lo hace una persona en el juego.

## 1. Comprobaciones automáticas

`node tools/install.js` y `node tools/build-package.js` las ejecutan siempre, y no instalan ni empaquetan nada si alguna falla.

| Comprobación | Qué detecta |
|---|---|
| `tools/check.js` | Textos con marcadores (`%d`, `%s`) que no coinciden con el original y reglas de traducción mal escritas. |
| `tools/check-scripts.js` | Errores de sintaxis y de tipos en los scripts `.gd`, analizados con Godot 4.7.1, la misma versión del juego. |

`check-scripts.js` necesita Godot 4.7.1 en `.tools/godot/` (fuera de git).
Se descarga de https://github.com/godotengine/godot/releases/tag/4.7.1-stable (`Godot_v4.7.1-stable_win64.exe.zip`) y se verifica con su `SHA512-SUMS.txt`.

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
| 2 | Partida, F2 sin señalar nada | El aviso sale a la izquierda, sin coste y sin tapar la barra de arriba. |
| 3 | Mover el ratón por el mapa | No aparece ninguna ficha de tarjeta. |
| 4 | Construcción: base avanzada | Solo se ve la ayuda del juego; el panel no sale. |
| 5 | Construcción: minas | Nuestro panel no sale: sus datos y consejos aparecen dentro de la ayuda del juego, debajo de su descripción. |
| 6 | Ejército: tanque | Panel completo a la izquierda de la columna de tarjetas, sin taparlas. |
| 7 | Una unidad del mapa | Panel completo con sus datos. |
| 8 | Fin de partida | El informe de batalla en español. |

Al cerrar el juego se revisan dos registros:

- `%APPDATA%\Godot\app_userdata\Defilade\logs\godot.log`: no debe haber `SCRIPT ERROR`.
- `%APPDATA%\Godot\app_userdata\Defilade\defilade_zh\ficha_registro.txt`: una línea por cada tarjeta que mostró el panel, con su modo (corto, completo u oculto) y su posición. Sirve para revisar la colocación sin capturas.

## 4. Publicación

Solo cuando las ocho pruebas salen bien y el registro está limpio.
Los arreglos se juntan en tandas: no se publica una versión por cada cambio pequeño.
