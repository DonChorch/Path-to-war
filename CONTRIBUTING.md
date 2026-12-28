# Colaborar en Planetbreakers

## Preparar el equipo
1. Windows, Git y [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (versión estándar, sin .NET).
2. Clona el repositorio y define dónde está Godot:
   ```powershell
   $env:GODOT = 'C:\Tools\godot\Godot_v4.7.2-stable_win64_console.exe'
   ```
3. Comprueba que todo pasa. Si acá falla, avisa antes de cambiar nada:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts/run_tests.ps1 -Import
   ```

No hacen falta claves. Sin `eos_claves.cfg` solo deja de funcionar «Crear partida por internet»; la red local sí anda. La música va cifrada, así que el juego suena sin ella.

## Trabajar con un asistente de IA
- Claude Code lee `CLAUDE.md`; otros asistentes, `AGENTS.md`. Ambos llevan a las mismas reglas.
- Skills del proyecto, que Claude Code carga al abrir la carpeta:
  - `seguridad-desarrollo` (en `.claude/skills/`): para cambios en la red, invitaciones, claves o datos que llegan de otros. Otros asistentes pueden leer su `SKILL.md`.
  - [Ponytail](https://github.com/DietrichGebert/ponytail): el mínimo código que resuelve bien la tarea. Claude Code ofrece instalarlo al confiar en la carpeta; si no aparece: `claude plugin marketplace add DietrichGebert/ponytail` y `claude plugin install ponytail@ponytail`.
- Pídele que lea `docs/PROJECT_STATE.md` y la sección de `docs/RULEBOOK.md` que toque.
- Quien abre el pedido de cambios responde por el código, lo haya escrito una persona o una IA. Léelo antes de pedir revisión.
- La IA no gasta dinero ni créditos (sonidos, imágenes, API de pago) sin permiso del dueño del proyecto.
- Nada de material de otros juegos: ni archivos, ni sonidos, ni textos, ni código desensamblado.

## Ramas
| Rama | Para qué | Quién escribe |
|---|---|---|
| `desarrollo` | Donde se junta el trabajo de todos | Colaboradores, por pedido de cambios |
| `testing` | Lo que se está probando jugando, antes de publicar | Colaboradores, por pedido desde `desarrollo` |
| `main` | Lo publicable | Solo Jorge Gustavo Bozzarello |

El camino es siempre `desarrollo` → `testing` → `main`. En `testing` solo entran arreglos, y cada uno vuelve a `desarrollo`.

## De la idea a `desarrollo`
1. Rama corta desde `desarrollo`: `juego/…`, `red/…`, `arte/…`, `arreglo/…`.
2. Un tema por rama. Toda regla nueva lleva su prueba en `tests/`.
3. Corre la suite. Suma `-Stress` si tocaste `scripts/sim/`.
4. Actualiza lo que corresponda:

   | Si cambia… | Actualiza |
   |---|---|
   | Una regla o un número de balance | `docs/RULEBOOK.md`, con un ADR si es una decisión |
   | Un mensaje de red, `MatchConfig` o una regla que afecte a la partida en red | `Net.VERSION`, una unidad más |
   | Un campo de la simulación | Avisa en el pedido: las partidas guardadas viejas dejan de abrir |
   | La interfaz | `docs/STYLE_GUIDE.md` y una captura en el pedido |
   | Algo que el jugador nota | `config/version` en `project.godot` y `docs/NOVEDADES.md`: función nueva, segundo número; arreglo, tercero |
   | El estado general | `docs/PROJECT_STATE.md` |
5. Abre el pedido de cambios **hacia `desarrollo`**. Se une cuando *Pruebas* está en verde.

## Pipelines
| Flujo | Cuándo corre | Qué hace |
|---|---|---|
| `pruebas.yml` | En cada pedido de cambios y en las tres ramas | Importa, unitarias, humo y partida en red con 7 procesos |
| `publicar.yml` | Al subir una etiqueta `v*` | Pruebas, estrés, abre la música cifrada, exporta el `.exe`, arma y firma el `.zip` y crea un **borrador** de publicación |

## Publicar una versión
Solo el dueño. **Publicar instala la versión en la PC de todos los jugadores la próxima vez que abran el juego.**
1. Une `testing` en `main`. La versión ya viene puesta en `config/version` y explicada en `docs/NOVEDADES.md`.
2. Crea la etiqueta con ese mismo número. Si no coincide, el pipeline se detiene:
   ```powershell
   git tag v1.2.0
   ```
   ```powershell
   git push origin v1.2.0
   ```
3. En *Releases* aparece un borrador. Baja el `.zip`, pruébalo y pulsa *Publish release*. Hasta ese momento nadie se actualiza.

Si una versión sale mal, se publica otra con número mayor: el juego nunca vuelve atrás.

### Preparar GitHub, una sola vez
Todo en *Settings* del repositorio, con la cuenta del dueño:
1. *Rules > Rulesets > New ruleset > Import a ruleset*: importa los tres archivos de `.github/reglas/`. Los colaboradores se invitan con permiso *Write*, nunca *Admin*.
2. *Environments > New environment*, con el nombre `publicacion`. En *Deployment branches and tags* elige *Selected* y agrega la etiqueta `v*`.
3. En ese entorno, *Add secret* dos veces, pegando el contenido completo de cada archivo:

   | Secreto | Archivo del equipo del dueño |
   |---|---|
   | `EOS_CLAVES` | `eos_claves.cfg` |
   | `FIRMA` | `firma.clave` |

Van en el entorno y no en los secretos generales: esos los puede leer cualquier rama de un colaborador.

Las claves de Epic quedan dentro del ejecutable, como en todo juego que usa ese servicio.

## Claves
`eos_claves.cfg`, `elevenlabs_clave.cfg` y `firma.clave` están fuera de git. No las pegues en pedidos, incidencias ni conversaciones con una IA. Si una se filtra, se reemplaza en el portal del servicio: borrarla del repositorio no alcanza.

`firma.clave` prueba que una actualización es del autor. Quien la tenga puede instalar programas en la PC de los jugadores; si se pierde, las versiones repartidas dejan de actualizarse. Hay que guardar una copia fuera del equipo.
