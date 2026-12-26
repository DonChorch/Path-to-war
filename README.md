# Warpath Modern
Remake en Godot 4.7 de *Warpath* (1994): comercia, coloniza y combate por 64 planetas contra hasta tres capitanes.
Usa las reglas del original; el código, el arte y el sonido son propios.

## Jugar
Abre la carpeta con Godot 4.7.2 y pulsa F5. Los controles están en el menú, en «Cómo se juega».

## Probar
```powershell
powershell -ExecutionPolicy Bypass -File scripts/run_tests.ps1 -Stress
```

## Exportar a Windows
Instala las plantillas desde *Editor > Administrar plantillas de exportación*, crea la carpeta `build` y ejecuta:
```powershell
godot --headless --path . --export-release "Windows Desktop"
```

Reglas en `docs/RULEBOOK.md`; estado en `docs/PROJECT_STATE.md`.
