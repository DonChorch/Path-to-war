<p align="center">
  <img src="docs/logo.png" alt="Planetbreakers">
</p>

# Planetbreakers
Estrategia y combate espacial, hecho en Godot 4.7: comercia, coloniza y combate por 64 planetas contra hasta cinco facciones, con seis razas y rutas comerciales.
El código, el arte y el sonido son propios.

## Jugar
Baja `Planetbreakers.zip` de [Releases](https://github.com/DonChorch/Path-to-war/releases), descomprímelo y abre `planetbreakers.exe`. Después se actualiza solo al abrirlo.

Para abrir el proyecto, usa la carpeta con Godot 4.7.2 y pulsa F5. Los controles están en el menú, en «Cómo se juega».

### Requisitos del sistema
| | Mínimos | Recomendados |
|---|---|---|
| **Sistema operativo** | Windows 10 de 64 bits | Windows 10 u 11 de 64 bits |
| **Procesador** | Intel Core i5-4590 o AMD Ryzen 3 1200, con SSE4.2 | Intel Core i5-10400 o AMD Ryzen 5 3600 |
| **Memoria** | 4 GB de RAM | 8 GB de RAM |
| **Gráficos** | GeForce GTX 750 Ti o Radeon R7 260X, con 1 GB y OpenGL 3.3 | GeForce GTX 1060 o Radeon RX 580 |
| **Red** | Internet, solo para jugar con otros y actualizar | Banda ancha |
| **Almacenamiento** | 500 MB | 500 MB |

Los modelos de procesador y de placa son estimados: falta probarlos en esos equipos.

Si al abrir sale «A CPU with SSE4.2 instruction set support is required», el procesador es demasiado viejo y no tiene arreglo en ese equipo. Suele pasar con Intel anteriores a 2009 y AMD anteriores a 2011.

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
© 2026 Jorge Gustavo Bozzarello (Argentina). Todos los derechos reservados. Detalle en [LICENSE](LICENSE).
