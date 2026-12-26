# Estado del proyecto

- **Fase actual:** 8 cerrada: naves 3D, planetas-ciudad, seis facciones, seis razas y rutas comerciales (2026-12-26).
- **Hitos cerrados:** fases 0 a 8. Los 944 archivos originales conservan su hash.
- **Bugs abiertos:** ninguno conocido.
- **Última prueba (2026-12-26):** 57 pruebas, humo de 600 fotogramas y estrés de 30 partidas entre bots con 2 a 6 facciones, todo en verde. Unos 200 fps a 1280×720 en una RTX 3090.
- **Ejecutable:** `build/warpath_modern.exe` (fuera de git, sin firma digital), exportado y arrancado el 2026-12-26.
- **Atajos (`# shortcut:`):** ninguno.

## Sin comprobar
- Equilibrio de razas y rutas con una persona jugando. Entre bots, la facción del jugador ganó 3 de 30.
- Rendimiento en equipos modestos.

## Próxima sesión
Jugar con varias razas y ajustar `resources/races/*.tres`, las constantes `TRADE_*` de `rules.gd` o `CaptainAI.TRAITS`.
