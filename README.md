<p align="center">
  <img src="resources/brand/icon.svg" width="128" alt="Icono de Path to War"><br>
  <img src="docs/logo.png" alt="Path to War">
</p>

# Path to War
Un tributo a un clásico de 1994, hecho en Godot 4.7: comercia, coloniza y combate por 64 planetas contra hasta cinco facciones, con seis razas y rutas comerciales.
Usa las reglas del original; el código, el arte y el sonido son propios.

## Jugar
Baja `PathToWar.zip` de [Releases](https://github.com/DonChorch/Path-to-war/releases), descomprímelo y abre `path_to_war.exe`. Después se actualiza solo al abrirlo.

Para abrir el proyecto, usa la carpeta con Godot 4.7.2 y pulsa F5. Los controles están en el menú, en «Cómo se juega».

## Jugar en red
Uno crea la partida en su PC y hasta cinco amigos se unen. Guía en `docs/MULTIPLAYER.md`.

## Probar
```powershell
powershell -ExecutionPolicy Bypass -File scripts/run_tests.ps1 -Stress
```

## Exportar a Windows
Instala las plantillas desde *Editor > Administrar plantillas de exportación*, crea la carpeta `build` y ejecuta:
```powershell
godot --headless --path . --export-release "Windows Desktop"
```

## Colaborar
Empieza por [CONTRIBUTING.md](CONTRIBUTING.md): preparación, trabajo con asistentes de IA, pruebas y publicación. Reglas en `docs/RULEBOOK.md`; estado en `docs/PROJECT_STATE.md`.

### Skills para asistentes de IA
| Skill | Para qué | Cómo se carga |
|---|---|---|
| [`seguridad-desarrollo`](.claude/skills/seguridad-desarrollo/SKILL.md) | Revisar cambios en la red, invitaciones, claves o datos que llegan de otros | Sola: viene en `.claude/skills/` |
| [Ponytail](https://github.com/DietrichGebert/ponytail) | Resolver bien cada tarea con el mínimo código | Claude Code ofrece instalarla al confiar en la carpeta |

Además, [`.claude/rules/`](.claude/rules) tiene reglas cortas por área y [`AGENTS.md`](AGENTS.md) sirve de entrada para otros asistentes.

## Autoría
© 2026 Jorge Gustavo Bozzarello (Argentina). Todos los derechos reservados. El juego original pertenece a sus titulares; este proyecto no está afiliado a ellos ni incluye material suyo. Detalle en [LICENSE](LICENSE).
