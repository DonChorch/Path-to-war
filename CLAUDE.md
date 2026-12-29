# Planetbreakers
Juego en Godot 4.7 (GDScript tipado): conquista espacial en tiempo real contra hasta cinco facciones rivales, solo o en red.
Código, arte y sonido propios.
La carpeta `../` es de solo lectura y solo existe en el equipo del autor.
Flujo de ramas, pedidos de cambios y publicación: `CONTRIBUTING.md`.

## Reglas duras
- `../` es de solo lectura: no modificar, mover, renombrar ni crear archivos ahí.
- No ejecutar los binarios antiguos sin confirmación explícita de un entorno aislado.
- No analizar ni tocar registro, activación, licencias ni límites shareware.
- No copiar sprites, sonidos, música, textos ni código desensamblado de otros juegos.
- El repositorio es público: ni claves, ni datos personales, ni direcciones de red en archivos o mensajes de commit.
- Subir `Net.VERSION` si cambia un mensaje, `MatchConfig` o una regla de la partida en red.
- Todo cambio que note el jugador sube `config/version` en `project.godot` y se anota en `docs/NOVEDADES.md`, antes de repartir un zip o subir a `desarrollo`: función nueva, segundo número; arreglo, tercero.
- Trabajar en `desarrollo` o en una rama que salga de ahí. A `main` y a las etiquetas `v*` solo escribe el dueño: publicar instala la versión en todos los jugadores.
- No gastar dinero real (servicios, recursos, API de pago) sin permiso explícito.

## Comandos
Godot no está en el PATH. Por defecto se usa `C:\Tools\godot\Godot_v4.7.2-stable_win64_console.exe`; se cambia con la variable `GODOT`.

```powershell
$g = 'C:\Tools\godot\Godot_v4.7.2-stable_win64_console.exe'
& $g --headless --path . --import               # importar (tras crear un class_name)
& $g --path .                                   # jugar
powershell -ExecutionPolicy Bypass -File scripts/run_tests.ps1          # suite + humo en los dos idiomas + red (8 procesos)
powershell -ExecutionPolicy Bypass -File scripts/run_tests.ps1 -Stress  # suma el estrés
& $g --headless --path . --fixed-fps 60 --quit-after 600                # humo de la escena principal
```

La suite sale con 0 solo si no hay fallos, `SCRIPT ERROR`, `Parse Error` ni `ERROR:`.

## Arquitectura
- `scripts/sim/`: simulación pura (`RefCounted`), sin nodos, en **unidades del mundo**. Corre igual en pantalla y headless.
- `scripts/sim/fleet_ai.gd`: vuelo y combate de las flotas; se lanzan con `attack_planet` y `raid_routes`. `miner_ai.gd`: naves mineras de los planetas.
- `scripts/sim/diplomacy.gd`: pactos, confianza y decisiones de la IA. Para saber si alguien es enemigo, `sim.at_war` o `sim.stance`, nunca comparar bandos.
- `scripts/view/`: nodos que leen la simulación y dibujan. Nunca deciden reglas.
- `scripts/net/`: `Net` (conexión, sala y mensajes) y `NetSync` (empaquetar y aplicar estado). El anfitrión decide; lo que llega de otros se valida siempre.
- `scripts/net/epic.gd`: sesión anónima en Epic para jugar por internet, código corto y lista de salas (`docs/LOBBYS.md`). Las claves van en `eos_claves.cfg` (fuera de git; no mostrar sus valores). `run_tests.ps1 -Epic` lo prueba de verdad.
- `scripts/core/`: paleta, ajustes, controles, partidas guardadas y `Updater` (se actualiza desde las publicaciones de GitHub; solo instala lo firmado con `firma.clave`).
- `resources/`: tema, ítems y armas en `.tres`; efectos en `sfx/`. Los crea `scripts/make_sounds.py` con ElevenLabs: **gasta créditos**, pedir permiso antes. No están en git: viajan en `musica.cifrada` (ver `docs/MUSICA.md`); tras cambiar uno, `-s scripts/music_pack.gd -- guardar`. El volumen de cada uno se ajusta en `Sfx.GAIN`.
- Órdenes de personas por `sim.order(capitán, nombre, datos)`; el capitán local es `sim.me`, nunca 0 fijo.
- Órdenes hacia abajo (`sim.fire(...)`), señales hacia arriba (`sim.exploded`).

## Convenciones GDScript
- Tipado estático en variables, parámetros y retornos, también en bucles.
- `class_name` en lo reutilizable; `snake_case` en archivos y métodos; `PascalCase` en nodos y clases.
- Tabuladores; dos líneas en blanco entre funciones.
- Números de balance solo en `scripts/sim/rules.gd` y `resources/**/*.tres`.
- Todo texto visible se escribe en español y lleva su inglés en `resources/i18n/en.po`; cómo, en `docs/STYLE_GUIDE.md` (Voz e idiomas). La simulación emite claves de `Notices`, nunca frases.
- Colores solo por `Palette`; fuentes y tamaños solo por el tema.

## Ponytail
Primero no hacerlo; luego reutilizar; luego lo nativo de Godot; por último el mínimo código.
- Sin gestores genéricos ni capas vacías.
- No se recorta: validación de entrada, límites numéricos, manejo de errores, accesibilidad ni pruebas de lógica con riesgo.
- Atajo deliberado: `# shortcut: <motivo y cuándo revisarlo>`, y se anota en `docs/PROJECT_STATE.md`.

## Documentos
| Archivo | Para qué |
|---|---|
| `docs/PROJECT_STATE.md` | Fase actual y próximo paso. **Leer primero.** |
| `docs/RULEBOOK.md` | Reglas y fórmulas del juego. Fuente única de verdad. |
| `docs/NOVEDADES.md` | Qué trae cada versión. |
| `docs/MULTIPLAYER.md` | Guía para jugar en red. |
| `docs/STYLE_GUIDE.md` | Paleta, formas, interfaz y efectos. |
| `.claude/rules/` | Reglas cortas por área. |
