# Colaborar en Path to War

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

No hacen falta claves. Sin `eos_claves.cfg` solo deja de funcionar «Crear partida por internet»; la red local sí anda.

## Trabajar con un asistente de IA
- Claude Code lee `CLAUDE.md`; otros asistentes, `AGENTS.md`. Ambos llevan a las mismas reglas.
- Skills del proyecto, que Claude Code carga al abrir la carpeta:
  - `seguridad-desarrollo` (en `.claude/skills/`): para cambios en la red, invitaciones, claves o datos que llegan de otros. Otros asistentes pueden leer su `SKILL.md`.
  - [Ponytail](https://github.com/DietrichGebert/ponytail): el mínimo código que resuelve bien la tarea. Claude Code ofrece instalarlo al confiar en la carpeta; si no aparece: `claude plugin marketplace add DietrichGebert/ponytail` y `claude plugin install ponytail@ponytail`.
- Pídele que lea `docs/PROJECT_STATE.md` y la sección de `docs/RULEBOOK.md` que toque.
- Quien abre el pedido de cambios responde por el código, lo haya escrito una persona o una IA. Léelo antes de pedir revisión.
- La IA no gasta dinero ni créditos (sonidos, imágenes, API de pago) sin permiso del dueño del proyecto.
- Nada de material del juego de 1994: ni archivos, ni sonidos, ni textos, ni código desensamblado.

## De la idea a `main`
1. Rama corta desde `main`: `juego/…`, `red/…`, `arte/…`, `arreglo/…`.
2. Un tema por rama. Toda regla nueva lleva su prueba en `tests/`.
3. Corre la suite. Suma `-Stress` si tocaste `scripts/sim/`.
4. Actualiza lo que corresponda:

   | Si cambia… | Actualiza |
   |---|---|
   | Una regla o un número de balance | `docs/RULEBOOK.md`, con un ADR si es una decisión |
   | Un mensaje de red, `MatchConfig` o una regla que afecte a la partida en red | `Net.VERSION`, una unidad más |
   | Un campo de la simulación | Avisa en el pedido: las partidas guardadas viejas dejan de abrir |
   | La interfaz | `docs/STYLE_GUIDE.md` y una captura en el pedido |
   | El estado general | `docs/PROJECT_STATE.md` |
5. Abre el pedido de cambios. Se une cuando *Pruebas* está en verde y el dueño lo aprueba.

## Pipelines
| Flujo | Cuándo corre | Qué hace |
|---|---|---|
| `pruebas.yml` | En cada pedido de cambios y en `main` | Importa, unitarias, humo y partida en red con 7 procesos |
| `publicar.yml` | Al subir una etiqueta `v*` | Pruebas, estrés, exporta el `.exe`, arma el `.zip` y crea un **borrador** de publicación |

## Publicar una versión
Solo el dueño del proyecto:
```powershell
git tag v1.1.0
```
```powershell
git push origin v1.1.0
```
Después se revisa el borrador en *Releases*, se prueba el `.zip` y recién ahí se publica. Todos los jugadores necesitan la misma `Net.VERSION`.

Para que ese `.exe` juegue por internet, el dueño carga el contenido de `eos_claves.cfg` en *Settings > Secrets and variables > Actions* con el nombre `EOS_CLAVES`. Las claves quedan dentro del ejecutable, como en todo juego que usa Epic.

## Claves
`eos_claves.cfg` y `elevenlabs_clave.cfg` están fuera de git. No las pegues en pedidos, incidencias ni conversaciones con una IA. Si una se filtra, se reemplaza en el portal del servicio: borrarla del repositorio no alcanza.
