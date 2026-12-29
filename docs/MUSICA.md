# Música

**Estado (2026-12-26):** pieza de prueba `music_explore` generada con permiso, escuchada por el dueño, que pidió cambios; **versión 2 aprobada**. Todas las piezas están en `build/musica_prueba/`, fuera de git. Costaron **1500 créditos** cada una. Los cuatro temas nuevos (9000 créditos) se generaron con permiso. **En el juego, cifradas en git:** menú, sala y partida.

## Referencia
Enlace del dueño del proyecto: un tema de 3:37 de la banda sonora de Factorio. Solo se leyeron el título y la descripción; **nadie escuchó el audio**. Los rasgos salen del conocimiento general de ese estilo:
- Ritmo lento, casi sin batería; pulsos mecánicos suaves y repetidos.
- Sintetizadores cálidos y graves, notas largas, algo de piano o cuerdas lejanas.
- Texturas de máquina: metal, zumbidos, siseos, eco amplio.
- Ánimo solitario, industrial y contemplativo. Acompaña muchas horas sin cansar.

La música es original: no se copian melodías, no se sube el audio de referencia y las indicaciones no nombran juegos, artistas ni canciones (los términos de ElevenLabs también prohíben nombrar artistas y canciones).

## Piezas
El dueño pidió más variedad y temas más largos: cuatro nuevos de 3 minutos.

| Pieza | Cuándo suena | Duración | Costo | Estado |
|---|---|---|---|---|
| `music_explore` versión 2 | Partida, en calma (`explore.mp3`) | 2:00 | 1500 | puesta en el juego |
| `music_explore` versión 1 | Sin uso | 2:00 | 1500 | reemplazada por la versión 2 |
| `music_explore_2` | Partida, en calma (`explore_2.mp3`) | 3:00 | 2250 | puesta en el juego |
| `music_explore_3` | **Menú principal** (`menu.mp3`) | 3:00 | 2250 | puesta en el juego |
| `music_explore_4` | **Multijugador: lista de salas y sala de espera** (`lobby.mp3`) | 3:00 | 2250 | puesta en el juego |
| `music_combat` | Partida, con pelea cerca (`combat.mp3`) | 3:00 | 2250 | puesta en el juego |
| **Tanda nueva** | | **12:00** | **9000** | |

En la partida se alternan los dos temas de calma, unos 5 minutos sin repetir.
Todas bajan al final aunque se pidió que no. Por eso cada tema se cruza antes de esa parte (`Music.LOOP_AT`).
Sin pieza de final: ya existen `victory` y `defeat`.

### Indicaciones
`music_explore` versión 2 (generada). Se apaga en los últimos 10 segundos: cruzarla cerca de 1:48.
> Epic industrial electronic instrumental, 95 BPM, D minor. Steady hypnotic machine-like rhythm: deep pulsing synth bass, muted metal hits, piston and conveyor-like percussion, low engine hum. Over it, wide analog synth pads and slow, majestic low brass and string swells. Vast, powerful, determined, building an empire across deep space. Groove present from the first second, steady intensity from start to finish, leaves room for sound effects. No piano, no lead melody, no drops, no aggressive drums, no intro, no ending. Instrumental only, no vocals.

`music_explore` versión 1 (generada)
> Slow ambient industrial electronic instrumental, 80 BPM, D minor. Warm analog synth pads, deep soft bass drone, sparse distant piano notes, gentle mechanical pulses and faint metallic textures, wide reverb. Lonely, contemplative, vast deep space. Steady even intensity from start to finish, understated background music for a strategy game. No big melody, no drum kit, no build-up, no intro, no ending. Instrumental only, no vocals.

`music_explore_2`
> Epic industrial electronic instrumental, 88 BPM, D minor. Heavy slow factory rhythm: huge distant metal strikes, grinding gears, deep sub bass pulse, steam hisses. Dark analog pads, solemn low brass and cello swells. Massive shipyards working in orbit, relentless and majestic. Groove present from the first second, evolving gradually with subtle variations but steady intensity, leaves room for sound effects. No piano, no lead melody, no drops, no aggressive drums, no intro, no ending. Instrumental only, no vocals.

`music_explore_3`
> Epic industrial electronic instrumental, 100 BPM, F major. Bright hypnotic analog synth arpeggios over a steady piston rhythm, warm pulsing bass, light metallic ticks, distant engine hum. Wide string pads and noble french horn swells. Expansion, discovery, pride of a growing star empire. Groove present from the first second, evolving gradually with subtle variations but steady intensity, leaves room for sound effects. No piano, no lead melody, no drops, no aggressive drums, no intro, no ending. Instrumental only, no vocals.

`music_explore_4`
> Epic industrial electronic instrumental, 92 BPM, A minor. Syncopated machine groove: muted anvil hits, clanking chains, conveyor-like percussion, growling low synth bass. Eerie shimmering pads, radio-like textures, slow dark string and trombone swells. Mysterious unexplored sector, tension under control, vast scale. Groove present from the first second, evolving gradually with subtle variations but steady intensity, leaves room for sound effects. No piano, no lead melody, no drops, no aggressive drums, no intro, no ending. Instrumental only, no vocals.

`music_combat`
> Epic dark industrial electronic instrumental, 120 BPM, D minor. Relentless machine-like rhythm: driving distorted synth bass ostinato, heavy metal hits, fast piston percussion, deep war drums. Low brass stabs, tense string ostinato, engine roar and distant alarm-like synth tones. Urgent, dangerous, powerful space battle. Full groove from the first second, evolving with subtle variations but steady intensity, leaves room for explosions and lasers. No piano, no lead melody, no drops, no intro, no ending. Instrumental only, no vocals.

## ElevenLabs
| Tema | Resultado | Fuente |
|---|---|---|
| Duración | De 3 segundos a 10 minutos. La página de precios dice 5 minutos; no afecta a estas piezas | [Música], [Precios API] |
| Modelo | `music_v2_5`, pedido a mano: el que viene por defecto (`music_v1`) se retira el 2027-01-31 | [Música] |
| Sin voces | `force_instrumental: true` | [API] |
| Bucle | La API de música no tiene opción de bucle: lo resuelve el juego | [API] |
| Formato | MP3, WAV y Opus. Los términos no dan alta calidad (WAV o MP3 de 192) al plan Starter: usar `mp3_44100_128`, como los efectos | [API], [Términos] |
| Costo | 0,15 USD por minuto; Starter trae 40 minutos con 30 000 créditos: **750 créditos por minuto**, comprobado con la prueba. La web cobra otra tarifa, unos 900 | [Precios API], [Precios] |
| Tope mensual | Starter: 17 minutos generados y 30 descargados, aunque sobren créditos | [Términos] |

### Permiso de uso (términos del 2026-10-09)
- **Juego gratuito: permitido.** Starter permite uso comercial salvo cine, televisión, radio y «Studio Games», que son juegos que ganan dinero. Uno gratuito no lo es.
- Si algún día cobra o lleva publicidad, sigue permitido como «Indie Game»: menos de 500 000 USD el juego y menos de 1 000 000 USD al año quien lo publica.
- Starter es solo para uso individual, no de empresas. No exige mencionar a ElevenLabs.
- **Prohibido con Starter:** subir la música a plataformas como Spotify y ofrecerla a terceros como biblioteca para usar en sus obras.

### Repositorio público
Los términos no lo nombran, pero prohíben al plan Starter ofrecer los temas para que otros los descarguen (4.2, «Music Library»), y sueltos en un repositorio público podrían contar como eso. Dentro del juego no hay cláusula que lo impida. Los de efectos (`sound-effects-terms`, 2026-12-18, anexo 4) sí prohíben ofrecerlos como archivos sueltos. Por eso en git van cifrados los dos; los efectos, desde el 2026-12-28. Consulta enviada a ElevenLabs el 2026-12-26, sin respuesta todavía.

## En el juego
- `scripts/view/music.gd` reproduce `resources/music/*.mp3`. Cruza 8 segundos entre temas y del final al comienzo, y 4 para entrar en combate o callar al final. En el medio los dos quedan bajos, para que no choquen los ritmos. Sigue sonando al cambiar de pantalla.
- Los menús hacen clic (`Sfx.tick`, desde `Ui`) con el efecto que ya existía. Los botones del HUD no: sus órdenes ya suenan.
- Ajustes tiene un control «Música», dentro del volumen general.
- `resources/music/` y `resources/sfx/` están fuera de git. Los sonidos viajan en `musica.cifrada`, que solo abre `firma.clave`; `publicar.yml` los pone al armar la versión y se detiene si no puede. Tras cambiar uno: `-s scripts/music_pack.gd -- guardar`. Sin los archivos, el juego funciona en silencio.
- Combate empieza cuando dañan tu nave o a otra a menos de 3.000 unidades, y termina tras 15 segundos sin golpes. Después sigue el otro tema de calma.
- Al terminar la partida se apaga y queda `victory` o `defeat`.
- **Por escuchar:** si tapa los efectos o se pisa con `ambience`.
- Peso: cerca de 1 MB por minuto. Los cinco temas suman unos 14 MB.

[Música]: https://elevenlabs.io/docs/overview/capabilities/music
[API]: https://elevenlabs.io/docs/api-reference/music/compose
[Precios]: https://elevenlabs.io/pricing
[Precios API]: https://elevenlabs.io/pricing/api
[Términos]: https://elevenlabs.io/music-terms
