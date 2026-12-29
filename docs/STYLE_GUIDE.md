# Guía de estilo: neo-táctico espacial 2D

Todo el arte es propio: vectorial o procedural, salvo los retratos, las naves y las ciudades, hechos con un generador de imágenes. Los valores están en `resources/theme/main_theme.tres`, tipo `Palette`; en código, `Palette.color(&"nombre")`.

## Paleta
| Nombre | Valor | Uso |
|---|---|---|
| `space` / `nebula` / `dust` | `#070A14` / `#1C1036` / `#0E243B` | fondo |
| `nebula_hot` / `nebula_cold` | `#B03A79` / `#1F799E` | gas de la nebulosa |
| `surface` | `#0D1323` al 85 % | paneles |
| `border` | `#263554` | bordes, 1 px |
| `text` / `text_dim` | `#EAF1FF` / `#8B9BB8` | texto |
| `player` | `#2EE6FF` | jugador: rombo o chevrón |
| `neutral` | `#7C8AA5` | neutral: círculo abierto |
| `rival_a` | `#FF4D6D` | rival A: triángulo |
| `rival_b` | `#FFB703` | rival B: cuadrado |
| `rival_c` | `#B36BFF` | rival C: hexágono |
| `shield` / `energy` | `#4CC9F0` / `#A8FF60` | escudo y energía |
| `charge` | `#C58BFF` | carga de las armas |
| `alert` / `mineral` | `#FF3355` / `#FFD166` | alerta y mineral |
| `neon` | `#F5FF00` | solo los tutoriales: lo próximo con lo que hay que interactuar |

**El color nunca va solo:** cada bando tiene su forma, en el mundo y en el radar.

## Tipografía
Bahnschrift, con alternativas del sistema. No se distribuyen fuentes. Tamaños: 60 título, 21 encabezado, 15 cuerpo, 13 secundario (variaciones `LabelTitle`, `LabelHeading`, `LabelDim`).

## Interfaz
- Base 1280 × 720, `canvas_items` + `expand`; el HUD se ancla a las esquinas y admite ultrapanorámico.
- Margen exterior 16 px, separación 8 px, radio 6 px en paneles y 4 px en controles.
- HUD: arriba al centro, la hora, las caras de los capitanes y Diplomacia (Q); arriba a la derecha, la misión secreta (T) con nombre, avance y barra. El dinero va al pie de los cuartos de círculo, y cada cobro o gasto al lado durante 3,5 s. Abajo a la izquierda, cuartos de círculo: la vida (`energy`) envuelta por el escudo (`shield` transparente, un tramo por capa, cinco) y, por dentro, la carga (`charge`), sin números; cada uno se vacía hacia su ícono. El dorado queda solo para el dinero y el mineral. El cartel del dinero lista los ingresos por minuto, cada uno con su ícono. En el hueco, velocidad, reservas, colonos y mineral. Abajo al centro, armas 1–6 y aparatos. Radar abajo a la derecha, con los avisos encima.
- En peligro (enemigo cerca, golpe o vida bajo 35 %): arco de vida y escudo junto a la nave, flecha con emblema hacia cada enemigo fuera de la vista y, con poca vida, bordes en `alert`. Los avisos urgentes van arriba al centro.
- Un ícono, un sentido: corazón en contorno, vida de la nave; batería, carga; virus tachado, cura de la plaga; antena, Mapa estelar. El que tiene recompensa va enmarcado en `mineral` con la cifra debajo.
- El panel orbital va a la izquierda, mide 324 px de ancho y lo que pida la pestaña abierta, hasta 380 px, para no tapar los recursos. La tienda tiene tres filas de íconos (`OrbitPanel.SHELVES`: armamento, mejoras de nave y utilitarios); la compra del elegido se abre bajo su fila, con una punta que lo señala. Cada mejora muestra una casilla por nivel, dorada al máximo; el nivel, lo que da y el siguiente cambio van en la ayuda. Cada una tiene su color (`Fx.TINTS`), el mismo en el destello y en su marca sobre el planeta.
- Íconos: `resources/icons/*.svg`, trazo blanco de 1,9 en cuadrícula de 24, con el color puesto por `Palette`. Un ítem, arma o categoría usa el ícono de su mismo nombre. Se importan con mipmaps.
- Primero ícono y número; la explicación va al pasar el ratón. Las órdenes conservan una o dos palabras.
- Trato entre bandos: aliado, escudo verde; neutral, círculo gris; enemigo, espadas rojas. Siempre ícono y color juntos.
- Todo se puede manejar con teclado y el foco siempre es visible.
- Portada y sus menús (`MenuSkin`): el planeta roto a la derecha y el contenido suelto a la izquierda, sin paneles. Lo elegido va al rojo, en `rival_e`; las razas, en placas hexagonales (`MenuFace`); las opciones, con ‹ valor › (`MenuStep`). `Ui.skin` los aplica solo con la portada abierta: en la partida rige el panel común.
- Introducción (`MenuIntro`): video de 12 s a 60 cuadros por segundo (a 30, el paneo se veía a saltos) hecho en Blender con la nodriza terrana del juego. Su último cuadro calza con la portada, así que `MenuSkin._place` y `scripts/intro/escena.py` se cambian juntos. El disparo es el de la partida: `scripts/intro/disparo.gd` lo filma con `breaker.gdshader`; si cambia el shader, se rehace el video. El planeta arde entero antes de estallar, así que la portada lo muestra carbonizado: `scripts/intro/quemar.py` hace esa lámina desde `planeta_roto_vivo.webp`. Tiene efectos propios (`intro_*` en `resources/sfx/`), con sus volúmenes en `MenuIntro.CUES`.

## Movimiento y efectos
- Entrada de paneles ≤ 180 ms. Nada parpadea a más de 3 Hz.
- Sacudida de cámara y destellos de pantalla regulables juntos de 0 a 100 %. Un destello no se repite hasta apagarse: como mucho dos por segundo.
- Planetbreaker en un planeta, en dos actos: impacto (`shock.gdshader` + quemadura en `planet.gdshader`) y, a los 0,45 s, la onda que lo consume si quedó arrasado. Pérdida: «−N» con el ícono de colonos en `mineral`. Fuego en `rival_e`, `mineral` y `text`.
- Explosión de nodriza o crucero: supernova del color de su capitán (`Fx.nova`). El resto, estallido de metralla.
- Escombros: el mismo casco cortado en 4 por `ship_hull.gdshader`, quemado y con bordes al rojo. Duran 45 s, hasta 48 pedazos; solo se ven, no chocan.
- Escudo de nave: burbuja casi redonda (`shield.gdshader`), un contorno por capa; el de afuera se apaga al gastarse. Ondas desde el lado del impacto. Al perder una capa, su contorno salta en pedazos (`Fx.shatter`), igual que su tramo en los recursos (`Fx.shards`).
- Cada arma se reconoce por su forma, no solo por el color: láser, raya; misiles, enjambre de doce que serpentea con humo (`WorldView._draw_swarm`); mina, púas; Lanza solar, lanza dorada; Planetbreaker, sol en llamas con onda de proa y cola (`breaker.gdshader`); plaga, cápsula que pierde gas.
- Cursor: una mira por arma (`resources/cursors/*.svg`, trazo blanco con borde negro, cuadrícula de 48, centro libre) teñida por `Reticle` con el color de sus explosiones. Se cierra 0,18 s al disparar, va en `alert` sin munición y en `text_dim` si no se puede disparar. Sobre paneles y con el control clásico, flecha del sistema.
- Resplandor por halos aditivos suaves, no por posproceso.
- Fondo: un `ColorRect` con `shaders/space_parallax.gdshader`, cuatro capas de estrellas y una nebulosa en cuatro profundidades (gas lejano, filamentos, polvo que tapa, jirones cercanos). El gas sale de `resources/nebula.png`, que crea `scripts/make_nebula.py` sin costo. Siempre más oscuro que naves y planetas.

## Retratos
- `resources/portraits/*.webp`, 512 × 512, enlazados desde `RaceDef.portrait`. Se muestran con `Ui.portrait(lado)`.
- Estilo: foto de estudio de un personaje con maquillaje de cine. Busto en tres cuartos, puente de nave desenfocado, contraluz cian a la izquierda y luz ámbar a la derecha.
- Hechos con el generador de imágenes de ChatGPT (2026-12-26), sin imitar franquicias ni personas reales.

## Naves y planetas
- Naves: `ShipForge.build(tipo + raza, color)`. Siete tipos por raza en `resources/ships/`: malla con relieve (`.res`, con sus toberas), pintura (`.webp`; el alfa marca dónde va el color de la facción y arranca en 8, no en 0) y `_relief.webp` (pendiente, y luces en el azul). Proa en +X, 1 unidad = 1 píxel. Cada raza se reconoce por el contorno y el material; ver `NAVES.md`.
- Flotas: `ShipForge.CRUISER + raza` (vez y media la eslora de la nodriza) y `ShipForge.ESCORT + raza` (la mitad); los dos repiten dos o tres rasgos de ella.
- Estaciones orbitales: `ShipForge.STATION`, tres niveles por raza; cada nivel conserva el anterior y suma estructura. Radio 18, 28 y 42 px. Giran, y los cargueros atracados con ellas. Van abajo a un costado del planeta, bajo las naves, con el color de su facción.
- Nave frenada por una mina: tres arcos `alert` con púas que se cierran sobre ella, llama corta y aviso en pantalla.
- Velo espectral: `ship_cloak.gdshader`. Un anillo `shield` curva el espacio y se cierra sobre la nave en 2 s, mientras un brillo la deshace de proa a popa; al reaparecer, al revés. Puesto, queda la silueta que curva el fondo, con contorno tenue: solo la ven su piloto y quien la tenga en su detector. Las naves con velo las dibuja un segundo visor (`FleetView`), apagado si no hay ninguna.
- Minas ajenas armadas: solo se ve `cloak.gdshader`, que curva el espacio de detrás. Dentro del alcance del Rompevelos (círculo punteado `energy`) se dibujan como las propias.
- Radar: `influence.gdshader` pinta la zona de cada facción según los planetas **explorados**; crece al ganarlos y con su desarrollo. Con el cursor o el foco en un ataque o una ruta del panel, el radar se oscurece y marca lo señalado: línea de puntos y mira en el destino, `alert` para atacar y `energy` para comerciar. Cada ruta propia es una línea fija entre sus dos planetas, y el carguero un cuadrado que la recorre; si lo atacan, la línea parpadea en `alert` 4 s, dos veces por segundo.
- Tipos de mundo: mar, hielo, lava, tono y saturación salen de cada `resources/worlds/*.tres`.
- Flotas, imagen de cada una en `resources/fleets/*.webp` (`RaceDef.fleet_art`; hoy ninguna pantalla la usa), con marcas marfil para no confundirse con un color de facción.
- Población: barra de 72 × 6 sobre el emblema de los planetas visitados, con el número. Llena es la mayor población vista en la partida; `energy` sobre 60 %, `mineral` sobre 30 %, `alert` por debajo.
- Ganancias de los planetas propios: `Fx.pop` con ícono, dinero a la izquierda (`mineral`) y habitantes a la derecha (`energy`). Colonos en espera, sobre la población: `text_dim`, y `energy` latiendo desde 200.
- Soles: esfera de gas (`sun.gdshader`) en `text`, `mineral`, `rival_e` y `alert`, con borde difuso. Cada uno es una luz de la escena 3D (`FleetView`): cerca de él, la luz general baja y manda la suya. Los planetas conservan su luz fija. La esfera lo cubre con placas hexagonales con borde del color de su facción, que aparecen durante la obra; debajo, resistencia y tiempo. La constructora es `ShipForge.BUILDER`, una por raza: ancha, con esas placas a la vista y su nombre debajo.
- Tutoriales: todo lo que toca usar va en `neon`. Marco y halo `neon` que laten despacio en el próximo paso del panel (pestaña, artículo, botones que ya se pueden pulsar, o Partir si hay que ir a otro planeta). La flecha, el anillo del destino y la orden de la tarjeta usan el mismo color. Habla Vega, con el retrato de la facción de la nave: una frase que se escribe sola y, debajo, la orden. Frases cortas y con un solo dato. También el mineral o los colonos de la nave mientras se juntan, el arma o el aparato pedido, el botón de Diplomacia y lo que se pide en su panel, el radar al elegir un salto y el aviso «E: orbitar» en el planeta que toca. Sin signos de exclamación.
- Misión secreta: al empezar, dos cartas al centro con medalla, qué hacer y qué tener en cuenta; después, panel a la derecha con el avance en el anillo de la medalla. Ocupa el lugar de los consejos. La esfera más avanzada se avisa arriba, `alert` si es ajena y `energy` si es propia; debajo, un cartel en `alert` mientras un rival pase el 75 % de su misión.
- Planetas: `planet.gdshader` cubre el mundo con las ciudades de su raza (`resources/cities/`; el alfa es la altura) según la población. Luces de noche: `glow_terran`, `glow_krath`, `glow_veyl`, `glow_dromar`, `glow_syndar` y `glow_oolu`.
- Plaga: `plague.gdshader`, nube `gas` (`#B3F029`) que crece con la infección. La palabra «plaga» se mantiene junto a la población. Nave infectada: manchas con vetas en el casco (`ship_hull.gdshader`) y gas que queda atrás (`WorldView._draw_sick`).
- Escudo planetario: `planet_shield.gdshader`, una burbuja de 1,62 radios, y un emisor por nivel de Defensa (`emitter.gdshader`), encendido o gris. Los escudos se cuentan por los emisores encendidos. El emblema y los textos van por fuera.
- Transbordadores: `resources/shuttles/`, uno por raza, entre el planeta y su estación.
- Minas: modelo de la raza que las puso; armadas, laten en `alert`.
- Emblemas: rombo, triángulo, cuadrado, hexágono, pentágono y triángulo invertido.
- Colores nuevos: `rival_d`, `rival_e`, `city`, `hull`, `hull_dark`.

## Voz e idiomas
El español es el origen y vive en el código; el inglés, en `resources/i18n/en.po`. El inglés se **escribe**, no se traduce: misma información y mismos números, otra frase.

**Agregar un texto:** escribirlo en español. Si es fijo en un botón, etiqueta o ayuda, Godot lo traduce solo. Si lleva datos o se dibuja, `tr("Sol %s") % nombre`; con más de un dato, `tr("{0} de {1}").format([a, b])`, porque el orden cambia. Cantidades con `tr_n`. Nunca pegar pedazos de frase. En `scripts/sim/`, un aviso nuevo es una clave en `Notices`. Después, sumar la entrada en `en.po`: `test_language.gd` falla si falta, si sobra o si cambian los datos.

**Dónde va la épica:** relato, tutoriales, razas, avisos grandes y finales. Botones, costos, teclas, peligros y errores van cortos y exactos.

**Cómo suena:** frases cortas, verbos fuertes, una imagen concreta. Amenaza, orgullo y pérdida; humor seco. Evitar listas de tres por ritmo, «not just X, but Y», rayas largas, signos de exclamación salvo peligro o triunfo, y muletillas («embark», «delve», «unleash», «tapestry»).

| Quién habla | Cómo |
|---|---|
| Vega, Flight Control | Guía al jugador («captain»). Voz calma en el oído: seca, cercana, le pesan las muertes. Usa contracciones. |
| Avisos de la partida | Parte de guerra: presente, sin adornos. |
| Interfaz | Neutra y breve, sin contracciones. |
| Terrans | Nostalgia y oficio: buscan un hogar. |
| Krath | Enjambre: uno muere, el resto sigue. |
| Veyl | Luz y silencio. |
| Dromar | Peso y orgullo: cavan, no se arrodillan. |
| Oolu | Paciencia: esperaron a que pasaran todas las guerras. |
| Syndar | Fría constancia de máquina. |

**Glosario** (un término por concepto)

| Español | Inglés | Español | Inglés |
|---|---|---|---|
| capitán | captain | planeta indeciso | unaligned planet |
| facción | faction | potencia neutral | neutral power |
| nave nodriza | flagship | afinidad, afín | loyalty, loyal to you |
| crucero, escolta | cruiser, escort | confianza | trust |
| carguero | freighter | misión secreta | Secret Order |
| nave constructora | construction ship | niebla de batalla | Fog of War |
| mineral, bodega | ore, hold | Esfera de Dyson | Dyson Sphere |
| colonos | colonists | plaga | the plague |
| vida, carga | hull, charge | arrasado | obliterated |
| impulso | afterburner | tienda | Market |

**Ítems.** Nombres propios: no volver a los genéricos ni usar los de otros juegos.

| Español | Inglés | Español | Inglés |
|---|---|---|---|
| Láser | Laser | Velo espectral | Ghost Veil |
| Misiles | Hornet Salvo | Rompevelos | Veilpiercer |
| Mina | Mine Field | Mapa estelar | Stellar Map |
| Lanza solar | Sunlance | Luz de clemencia | Mercylight |
| Planetbreaker | Planetbreaker | Nave de reserva | Reserve Ship |
| Plaga | Plague | Motor de grieta | Rift Drive |
| Campo Banshee | Banshee Field | Bodega extra | Cargo Bay |
| Capa de escudo | Shield Layer | Motor Helión | Helion Engine |
| Blindaje | Hull Plating | Tanque de impulso | Afterburner |
| Condensadores | Power Bank | | |

**Mejoras:** Mines, Academies, Shipyards, Foundries, Farmlands, Defenses.
**Misiones secretas:** Dominion, Headhunter, Tycoon, Nemesis, Empire, Admiral, Ore Baron, Lord of the Lanes, Scourge.

## Marca
- Emblema: una nave terrana parte un planeta de placas hexagonales, como las del escudo; una mitad queda entera y la otra se deshace («conquista o arruina»). Vectores propios en `resources/brand/`.
- Isologotipo: el emblema va centrado arriba, el nombre, en un solo renglón, lo pisa apenas. Un corte paralelo a la nave parte la «T» y «BREAKERS» queda un escalón más abajo. Letras macizas de esquinas cortadas, en dos tonos de acero. Para usar el emblema solo está el icono, una placa de esquinas cortadas.
- `logo.svg` para el menú, `icon.svg` para la ventana, `icon.ico` (16 a 256 px; hasta 32, un dibujo simplificado) para el `.exe`, `docs/logo.png` para compartir.
- Lema: «Conquista la galaxia o arruínala».
