# Estado del proyecto

- **Fase actual:** 9 cerrada: multijugador con anfitrión en su PC, 2 a 6 personas (2026-12-26).
- **Hitos cerrados:** fases 0 a 9.
- **Bugs abiertos:** ninguno conocido.
- **Salas (1.8.0, 2026-12-26):** código corto, lista pública y permiso para entrar. Diseño en `LOBBYS.md`. Probado con Epic real entre dos procesos de este equipo.
- **Metas ajustables (1.9.0, 2026-12-26):** el anfitrión cambia lo que pide cada misión, con márgenes (RULEBOOK §7b).
- **Mejoras de 5 niveles (1.10.0, 2026-12-26):** costo creciente, festejo al subir y una marca por mejora sobre el planeta (RULEBOOK §5 y ADR-43).
- **Música (1.12.0, 2026-12-26):** cinco temas, cifrados en git (`musica.cifrada`, ver `MUSICA.md`).
- **Rutas, población, neutrales y recompensa (1.13.0, 2026-12-26):** ver RULEBOOK §7, §8, §8c, §8e y ADR-44.
- **Defensa de naves por los planetas (1.13.0, 2026-12-27):** ver RULEBOOK §8d, ADR-45 y ADR-47 (descanso según las naves perdidas).
- **Planetas muy poblados (1.14.0, 2026-12-27):** cada impacto mata más gente cuanto más lleno está, y la plaga mata una parte de la población. RULEBOOK §6 y ADR-48.
- **Arte nuevo (1.13.0, 2026-12-27):** naves, estaciones, minas, planetas, plaga, escudo planetario, atraque y misiles en enjambre. Ver `NAVES.md`, `STYLE_GUIDE.md` y ADR-46.
- **HUD nuevo (1.14.0, 2026-12-27):** panel de abajo con la nave completa, dinero arriba a la derecha, peligro junto a la nave, menú de planeta angosto y misión secreta en cartas. Ver `STYLE_GUIDE.md`.
- **Tutoriales, recursos y niebla (1.15.0, 2026-12-27):** cuatro cursos con libreto (`Missions`, `Drill`, `Conquest`, `Envoy`), recursos de la nave en cuartos de círculo, una mira por arma y niebla de batalla optativa (`Fog`, RULEBOOK §1b y ADR-49). El menú avisa de versiones nuevas con el juego abierto.
- **Impulso, flotas y HUD (1.16.0, 2026-12-27):** tanque de impulso propio con su mejora (ADR-50), flota según la Defensa (ADR-51), dinero con ingresos por minuto abajo a la izquierda, misión siempre a la vista, avisos de carga y botón «Volver a la partida».
- **Español e inglés (1.17.0, 2026-12-28):** traducción de Godot con el español como origen y `resources/i18n/en.po`; los avisos de la simulación viajan como clave y datos (`Notices`). Los ítems tienen nombres propios en los dos idiomas. Voz y glosario en `STYLE_GUIDE.md`, decisión en ADR-52.
- **Portada e introducción (1.18.0, 2026-12-28):** ver «Interfaz» en `STYLE_GUIDE.md`. El video se rehace con `scripts/intro/`.
- **Soles y armas (1.18.0, 2026-12-28):** soles de gas que iluminan la escena 3D, efectos nuevos de láser, Lanza solar, Planetbreaker y Plaga, y naves infectadas a la vista. La infección viaja con cada nave: `Net.VERSION` 25 (ADR-53).
- **HUD más liviano (1.18.0, 2026-12-28):** puntos, planetas y recompensas se recalculan cada 0,25 s (`Hud._tally`) y no en cada cuadro: con seis capitanes, de 15 a 6,6 ms por cuadro. El radar es lo que más pesa ahora (1 ms).
- **Rivales sin personalidad (1.19.0, 2026-12-28):** todos juegan igual y los diferencia su misión secreta (`CaptainAI.PLAN` y `QUEST_PLANS`, RULEBOOK §8 y ADR-54) y se adaptan a la duración, el marcador y los avisos (ADR-55). `Net.VERSION` 26.
- **Salas para PC y móvil (1.20.0, 2026-12-29):** juego cruzado, tipo de equipo a la vista, filtro y búsqueda por nombre (`LOBBYS.md` §9). `Net.VERSION` 27.
- **Última prueba (2026-12-29):** 209 pruebas, humo de 600 fotogramas en español y en inglés, partida en red con 8 procesos (invitación vieja, anfitrión falso, expulsado, móvil sin juego cruzado, 80 ms de retraso, 3 % de pérdida, corte y regreso) y estrés de 6 partidas entre bots, todo en verde. Unos 200 fps a 1280×720 en una RTX 3090.
- **Ejecutable:** `build/planetbreakers.exe` (fuera de git, sin firma digital), exportado y arrancado el 2026-12-26.
- **Atajos (`# shortcut:`):** con niebla, la IA trata como sin explorar lo que cambió sin que lo viera (`CaptainAi._knows`); revisarlo si se la ve adivinar. `Rules.world` (lado del mapa) es compartido por el proceso; revisarlo si conviven dos partidas de distinto tamaño.

## Sin comprobar
- Juego cruzado entre un PC y un teléfono de verdad: el móvil se simuló en este equipo.
- Soles, luz y efectos de armas de la 1.18.0 en un equipo modesto. El anillo del Planetbreaker es mucho más grande que su daño: ver si confunde.
- Portada e introducción en un equipo modesto: el video es de 2048×864 a 60 cuadros por segundo y lo decodifica el procesador.
- El inglés leído por una persona de habla inglesa.
- Una sala por internet con un jugador en español y otro en inglés: solo se probó en red en este equipo.
- Nombres nuevos de los ítems con una persona jugando: si se entiende qué hace cada uno. «Blindaje» suma vida y podría confundirse con el escudo.
- 1.16.0 con una persona jugando: esquivar y disparar a la vez, lo débil que queda una colonia nueva, y el ritmo de los avisos de carga.
- «Volver a la partida» entre dos casas: la vuelta se prueba en red en este equipo, el botón solo en captura.
- Niebla de batalla con personas y por internet: solo pruebas automáticas, capturas y red en este equipo.
- «Práctica de armas», «Conquista» y «Diplomacia» con alguien que nunca jugó.
- HUD de la 1.14.0 con una persona jugando: se probó con capturas, clics simulados y un invitado en red en este equipo.
- El corazón de la afinidad y de la confianza se parece al de la vida: ver si alguien los confunde.
- Máximos de las metas de las misiones: salen de partidas entre bots, y a 40 minutos hubo pocas.
- 1.13.0 con una persona jugando: presión de los rivales sobre el líder, ingreso con más de 5 rutas (los bots abren 5 como mucho) y Rey de las rutas con ellas.
- Flotas que defienden naves: si pelear cerca de una base rival se siente demasiado duro para una persona.
- Arte nuevo en un equipo modesto: usa unos 175 MB más de memoria de video, y con 30 salvas de misiles a la vez el dibujo pide unos 8 ms de procesador en el equipo de desarrollo.
- Ingreso por minuto de las rutas ahora que los cargueros atracan en la estación.
- Misiles: el sonido sigue siendo el del torpedo.
- Mejoras de 5 niveles: ritmo y sonido del festejo con una persona jugando.
- Salas públicas entre dos casas: demora con el relé de Epic. Conviene antes de publicar la 1.8.0.
- Volver a una partida pública tras cerrar el juego: usa la invitación guardada y el relé solo lo fuerza el anfitrión.
- Red entre equipos distintos, por internet, y la apertura del puerto por UPnP: solo se probó en `127.0.0.1`.
- Equilibrio de razas y rutas con una persona jugando. Entre bots, la facción del jugador ganó 3 de 30.
- Rendimiento en equipos modestos, sobre todo con varios Planetbreakers juntos.
- Efectos de la 1.5.0 vistos por una persona jugando: se miraron en capturas, sin escuchar los sonidos.
- Rivales adaptables de la 1.19.0 con una persona jugando: solo partidas entre bots. A 40 min hubo 12: terminaron a los 21 min de promedio, 10 por eliminación, y nadie avanzó con Almirante. Sin límite no se midió. Tampoco si las metas nuevas de Imperio y Dominio se sienten justas para una persona.
- Equilibrio de la diplomacia y de la recompensa del líder con una persona jugando: solo se miraron partidas entre bots.
- «Primer vuelo» con alguien que nunca jugó: las misiones se completan en pruebas automáticas, no se midió si se entienden.
- Dureza de las estaciones y precio del Rompevelos con una persona jugando.
- Ritmo de las naves mineras con una persona jugando.
- Misiones y esfera con una persona jugando: ritmo, dureza de la constructora y si se entienden. Entre bots, Azote y Némesis salen rápido y Dominio casi nunca (`VICTORIA.md` §4).

## Próxima sesión
Probar una partida entre dos PC y anotar cortes o saltos. Después: jugar con varias razas y ajustar `resources/races/*.tres`, las constantes `TRADE_*` de `rules.gd` o `CaptainAI.PLAN`.
