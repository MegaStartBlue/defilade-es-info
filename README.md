<img src="docs/images/atalaya.svg" alt="Logo de Atalaya" width="120">

# Atalaya - Defilade en español

Mod de [Defilade](https://store.steampowered.com/app/5246700/) que pone el juego en español y te explica cada unidad antes de comprarla.

Desarrollado por EL LOBO SOFTWARE.
Hasta la versión 0.4.10 se llamaba Defilade Español + Info.

## Qué añade

- **El juego en español**: menús, partidas, unidades y avisos.
- **Panel de información con F2**: pon el ratón sobre una unidad, un edificio o un ataque y verás para qué sirve, cómo usarlo, qué evitar y sus datos.
- **Cámara libre**: pulsa Fin para activarla. Q y E giran sin saltos, Mayús con el botón central del ratón gira e inclina, y F5 vuelve a la vista original. Con Fin vuelves a la cámara normal.
- **Zoom hacia el ratón**: la rueda acerca y aleja el punto que señalas, también con la cámara normal.
- **Munición de tus unidades**: una línea dentro del icono de cada unidad, en la lista y en el mapa, naranja si queda poca y roja si casi no queda. En turquesa, las cajas que lleva para otras unidades. Los colores y el grosor se pueden cambiar.
- **Identificación de unidades**: en el mapa se ve de un vistazo qué es tuyo (marco), de un aliado (barra a la izquierda) o del enemigo (marco rojo con la esquina llena), y cada jugador conserva su color. Si ese color se parece al del enemigo, sale más claro. El diseño, los colores y el grosor se pueden cambiar.
- **Historial de partidas**: victorias, derrotas, ratios y rachas, con una tarjeta de la última partida en el menú principal.
- **Menú del mod**: con Insert enciendes o apagas cada parte, o todo a la vez para dejar el juego como sin el mod, y cambias las teclas y los ajustes del mod. Los del juego siguen en sus Opciones.
- **Informar de un fallo**: un botón del menú del mod prepara un informe corto para copiarlo o abrir un aviso en GitHub. Lo lees antes y no se envía nada solo.
- **Nombres que caben en las fichas**, sin textos cortados.
- **Manual de unidades**: una página que se abre en el navegador, con todo explicado.

## Instalar

1. Descarga el ZIP de la [última versión](https://github.com/MegaStartBlue/defilade-es-info/releases/latest).
2. Haz clic derecho en el archivo y elige **Extraer todo**.
3. Cierra Defilade y haz doble clic en **INSTALAR.bat**.

Ya está: abre el juego desde Steam y deja su idioma en **English**, porque el español lo pone el mod.

El instalador busca el juego en tus bibliotecas de Steam.
Windows puede avisar de que el archivo es desconocido, porque no lleva firma digital.
Cada versión publica el SHA-256 de su ZIP para que puedas comprobarlo.

### Actualizar o quitar

- **Actualizar**: descarga la versión nueva y repite los mismos pasos.
- **Quitar**: haz doble clic en **DESINSTALAR.bat** y el juego vuelve a estar como antes.

Desde la versión 0.2.7, el menú principal avisa cuando hay una versión nueva.
Para saberlo, el mod hace una sola consulta a GitHub al abrir el juego, sin enviar ningún dato, y nunca descarga ni instala nada por su cuenta.
Si no quieres que se conecte a internet, pon `check_update = false` en `defilade_zh/config.cfg`.

### A mano

En Steam, haz clic derecho en Defilade > **Administrar > Ver archivos locales**.
Copia ahí `hid.dll` y la carpeta `defilade_zh`, junto a `Defilade.exe`.

## Avisar de un fallo del juego

El juego permite enviar notas a RBGames con la tecla **L**.
Con el mod instalado es probable que no les lleguen, porque el mod desactiva el envío de errores del juego para no mandarles fallos que no son suyos.

- **Con el mod**: haz una captura y cuenta el fallo en el Discord de RBGames, en `#defilade-bug-reports`. Di que juegas con un mod de traducción.
- **Con la tecla L**: quita antes el mod con **DESINSTALAR.bat**, repite el fallo y envía la nota. Así también sabrás si el fallo es del juego.

Los fallos de la traducción o del panel F2 van en [Issues](https://github.com/MegaStartBlue/defilade-es-info/issues), no a RBGames.

## Estado

Hecho para la versión 0.1.287 del juego completo de Steam.
El panel F2 se ha probado con el bando azul; faltan por probar el rojo y los rebeldes.
Si una ficha no se reconoce o ves un texto en inglés, abre un aviso en [Issues](https://github.com/MegaStartBlue/defilade-es-info/issues) con una captura.

## Para desarrollar

| Carpeta | Qué contiene |
|---|---|
| `mod/` | Lo que se copia al juego |
| `manual/` | El manual, de donde salen los textos del panel F2 |
| `tools/` | Herramientas, en Node.js y sin dependencias |
| `docs/` | Decisiones del proyecto y créditos originales |

| Orden | Qué hace |
|---|---|
| `node tools/patch-status.js` | Tras un parche del juego, dice qué ha cambiado, si hay cargador nuevo y qué textos faltan |
| `node tools/set-game-version.js X.Y.Z BUILD` | Anota la versión del juego compatible en todos los documentos |
| `node tools/compare-translator.js` | Comprueba que un cambio en el traductor no estropea textos |
| `node tools/build-unit-info.js` | Pasa los textos del manual al panel F2 |
| `node tools/check.js` | Comprueba los datos del mod |
| `node tools/check-scripts.js` | Comprueba los scripts con Godot 4.7.1 |
| `node tools/install.js --wait` | Pasa las dos comprobaciones, espera a que cierres el juego, lo instala y guarda una copia de lo anterior |
| `node tools/build-package.js` | Crea el ZIP en `dist/` con la versión de `mod/defilade_zh/VERSION` |
| `node tools/build-package.js --nexus` | Crea el ZIP para Nexus Mods, sin la consulta de versiones a internet |

Cómo se prueba antes de publicar: [docs/testing.md](docs/testing.md).

## Créditos y licencias

- **EL LOBO SOFTWARE**: esta edición, la ficha F2, la cámara, el historial, la munición, la identificación de unidades, el menú del mod y el manual de unidades. Uso reservado: no se pueden copiar, modificar ni volver a publicar sin autorización por escrito.
- **[linkdeb](https://www.nexusmods.com/defilade/mods/92)**: la traducción al castellano de la que parte este mod, con mejoras de su versión 0.2.3-es5-beta14 (CC BY 4.0).
- **[Minidoracat](https://github.com/Minidoracat/Defilade_zh)**: Defilade_zh, el cargador y el código de traducción (MIT).
- **Inter**: la fuente (SIL Open Font License 1.1).

Los detalles están en [LICENSE.md](LICENSE.md).
Es un mod no oficial y no incluye archivos del juego.
Defilade y sus textos originales pertenecen a RBGames.
