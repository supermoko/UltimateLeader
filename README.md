# UltimateLeader

Herramientas de líder de banda para **World of Warcraft 5.4.8** (Mists of Pandaria, `Interface 50400`).
Reúne en una ventana flotante las marcas de banda, los colores de suelo, la cuenta atrás de pull, el descanso, el botín maestro y los asistentes. También envía alertas por grupos con traducción integrada al inglés y al ruso.

**Autor:** warrinton — Discord: @warrinton
**Idiomas:** español (esES / esMX) e inglés. No necesita otros addons.

![UltimateLeader en WoW 5.4.8](docs/captura-juego.png)

*Ventana flotante (arriba a la derecha) y configuración en la pestaña Alertas, con un texto traducido al inglés y mensajes guardados.*

## Descargas
- **UltimateLeader 1.0.3.3:** [descargar zip](https://github.com/supermoko/UltimateLeader/archive/refs/heads/main.zip) · [cómo instalarlo](#instalación)

## Instalación
1. Descarga el addon: **[UltimateLeader (zip)](https://github.com/supermoko/UltimateLeader/archive/refs/heads/main.zip)**.
2. Descomprime el zip. Dentro de la carpeta `UltimateLeader-main` está la carpeta `UltimateLeader`: cópiala en `World of Warcraft/Interface/AddOns/`.
3. Entra al juego y escribe `/ul` para abrir la configuración.

## Funciones

### Ventana flotante
- **Marcas de banda:** las 8 marcas sobre tu objetivo y un botón para quitarlas todas (clic derecho: solo la de tu objetivo).
- **Colores de banda (marcadores de suelo):** azul, verde, morado, rojo y amarillo, y un botón para quitarlos todos. Si un color ya está puesto, se mueve al nuevo sitio.
- **Ready** (comprobación de preparados) y **Pull**: al pulsarlo empieza la cuenta atrás; pulsándolo otra vez se cancela. Mientras corre, el botón muestra los segundos.
- **Botones de líder:** maestro despojador para ti (clic izquierdo; si ya estaba puesto, pasa a necesidad antes que codicia) o necesidad antes que codicia directamente (clic derecho), pasar el maestro despojador a otro jugador, dar o quitar asistente a todos (uno cada medio segundo).
- Acceso a la ventana de banda del juego y a la pestaña de Alertas.
- Candado para bloquear o mover la ventana.
- **Distribución configurable:** horizontal o vertical, líneas por sección, tamaño, separación, margen, escala, opacidad, borde, tipo de botones (texto, icono o ambos), ancho, tipo y tamaño de letra, y qué secciones mostrar.

### Cuenta atrás de pull
- De 0 a 300 s (25 por defecto), con aviso cada X segundos y cada segundo desde el umbral que elijas.
- Mensajes configurables: inicial, de cada aviso, al llegar a 0 y al cancelar, con vista previa.
- Canal automático (alerta de banda si eres líder o asistente; si no, chat de banda, grupo o instancia), o fijo.
- Envía también la **barra de pull de DBM / BigWigs** (opcional).

### Descanso
- Barra de descanso de DBM / BigWigs con la duración que elijas (`/ul break 5m`) y alerta de banda opcional. Se puede cancelar.

### Alertas
- Texto de alerta y, opcionalmente, una alerta por cada grupo (GP1 a GP8) con sus jugadores.
- **Traducción integrada al inglés y al ruso** con un diccionario propio de frases de banda, sin internet ni otros addons. La traducción se puede revisar y corregir antes de enviarla. Opcionalmente consulta a RuEn Translator las palabras que no conoce.
- Formato de mayúsculas: solo la primera, cada palabra, todo mayúsculas o todo minúsculas.
- **Mensajes guardados** con nombre corto: guardar, renombrar, borrar y cargar.
- Listas rápidas: **Stormlash** (chamanes) y **Skull Banner** (guerreros) en orden alfabético.

### Configuración
- Ventana propia con pestañas: General, Cuenta atrás, Alertas, Ventana, Minimapa y Ayuda, con explicaciones en cada una. Todo se aplica al instante.
- Botón del minimapa (clic: configuración; clic derecho: ventana flotante; arrastrar: mover) y acceso en Interfaz > AddOns.

## Comandos (`/ul` o `/uleader`)
| Comando | Qué hace |
|---|---|
| `/ul` | Abre la configuración |
| `/ul bar` | Muestra u oculta la ventana flotante |
| `/ul lock` | Bloquea o desbloquea la ventana |
| `/ul pull [s]` · `/ul cancel` | Cuenta atrás de pull / cancelarla |
| `/ul break 300` · `/ul break 5m` · `/ul break off` | Descanso (barra de DBM) |
| `/ul alertas` | Envía la alerta (texto y grupos) |
| `/ul stormlash` · `/ul banner` | Lista de chamanes o guerreros |
| `/ul ml` · `/ul ml <nombre>` | Maestro despojador para ti o para otro |
| `/ul assist on\|off` | Dar o quitar asistente a todos |
| `/ul clear` | Quita las marcas de banda |
| `/ul ready` | Comprobación de preparados |
| `/ul minimap on\|off\|reset` | Botón del minimapa |
| `/ul reset` | Restablece la configuración |

Historial de cambios: [CHANGELOG.md](CHANGELOG.md).

## Créditos
- **Autor:** warrinton (Discord: @warrinton).
- **Compatibilidad:** envía las barras de pull y descanso que entienden [Deadly Boss Mods](https://www.curseforge.com/wow/addons/deadly-boss-mods) y [BigWigs](https://www.curseforge.com/wow/addons/big-wigs). No incluye código de esos addons, no depende de ellos y no está afiliado con sus autores.
- **Traducción:** diccionario propio. RuEn Translator (del mismo autor) es opcional.
- **Interfaz:** mismo estilo que RuEn Translator y [UltimatePointer](https://github.com/supermoko/UltimatePointer).

World of Warcraft y Blizzard Entertainment son marcas registradas de Blizzard Entertainment, Inc. Este addon no está creado, respaldado ni patrocinado por Blizzard.

## Licencia
Pendiente de definir.
