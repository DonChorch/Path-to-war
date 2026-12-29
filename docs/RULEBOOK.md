# Reglamento de Planetbreakers

Fuente única de verdad. Si el código y este documento difieren, uno de los dos tiene un error.
Los números viven en `scripts/sim/rules.gd` y en `resources/items|weapons/*.tres`.
**F** = regla base, fija · **M** = modernizado, con su decisión (ADR).

## 1. Mundo
- F: 65.536 × 65.536 unidades, toroidal; 8 × 8 sectores; 4 cuadrantes; 64 planetas (16 por cuadrante).
- M (ADR-11): de 2 a 6 bases, 32 planetas habitados en total y 32 deshabitados. Hasta 64 naves, contando drones y cargueros.
- La semilla es explícita y reproduce la galaxia.
- F: la barrera entre cuadrantes daña 8.001 solo en difícil y solo al jugador.
- M: exactamente un planeta por sector, para que no se solapen.
- Vista: 10 unidades = 1 píxel con zoom 1.

## 1b. Niebla de batalla (M, ADR-49)
Se activa por partida. Afecta lo que se sabe de los planetas y de las naves ajenas (`Fog`).
- Cada bando recuerda dueño, imperio y ruina de cada planeta como los vio por última vez. Al empezar, todos conocen el estado inicial.
- Se actualiza cada segundo con lo que haya a menos de 10.000 de cualquier nave del bando, también flotas y cargueros. De lo propio, y de lo que acaba de perder, siempre se entera.
- El radar muestra los planetas visitados. El Mapa estelar suma solo los que estaban habitados al empezar, no los vacíos.
- Se puede mandar una flota a un planeta que se recuerda enemigo. Si ya no lo es, vuelve al verlo.
- El contador de planetas de cada capitán sigue lo recordado. La barra de puntos, la recompensa y las esferas se ven igual que sin niebla.
- Una nave ajena (capitán, flota, carguero o minera) se ve solo a menos de 10.000 de una nave, un planeta o la esfera del bando. Las aliadas se ven siempre. La constructora de una esfera también, porque su salida se anuncia a todos. «Cortar las rutas» marca solo las de los cargueros a la vista; la flota igual sale a buscarlos.
- La IA no usa los datos que cambiaron sin que ella lo viera, y solo caza lo que ve. Si quiere cazar y no ve a nadie, va contra un planeta enemigo que conozca.

## 2. Vuelo (M, ADR-01)
- Velocidad en puntos: 1 punto = 256 u/s (F).
- Límite de crucero = 3 + blindajes; con escudos activos, máximo 5 (F).
- M (ADR-30): Motor Helión, 3 niveles de 30.000 créditos. Cada uno suma 1 punto al crucero, también con escudos, y al tope del impulso (hasta 17).
- Impulso (M, ADR-31 y ADR-50): hasta 14 puntos y aceleración 7.500 u/s². Tiene tanque propio: 4 s, que apagado repone 0,4 s por segundo. Se enciende con más de 1 s y aguanta hasta vaciarlo. Orbitar un planeta que recarga lo llena.
- M (ADR-50): tanque de impulso, 3 niveles de 20.000 créditos, 0,5 s cada uno (hasta 5,5 s).
- Inercia: aceleración 3.000 u/s²; sin empuje la velocidad decae con constante 1,6/s; giro clásico 200°/s.
- Órbita: caja de `radio·64` unidades (F). Se entra con una orden y se sale al empujar.

## 3. Energía, carga y escudos (F)
- Máximos de vida (`energy` en el código), carga y bodega: `(piezas + 1)·1000 − 1`, con Blindaje, Condensadores y Bodega extra. La carga lleva un 15 % más (M, ADR-39): 1.148 sin Condensadores.
- Energía: +5·(blindajes + 1)/s detenido u orbitando. Carga: +41/s sin velo ni Campo Banshee.
- Velo espectral −66/s, Campo Banshee −264/s; ambos se cortan por debajo de 660 de carga.
- Velo espectral: 2 s de transición vulnerable. Encendido: sin escudos, sin armas, invisible para planetas, drones e IA.
- Daño: se ignora < 20. El casco recibe `daño >> capas`. La capa exterior absorbe el daño íntegro sobre 8.000 (regenera 133/s) y revienta al agotarse.
- M (ADR-29): Rompevelos, 3 niveles de 45.000 créditos; 2.500 unidades de radio por nivel. Revela naves bajo el velo y minas ajenas, y los disparos de quien las detecta las tocan. La IA también lo compra.
- El Campo Banshee divide entre 2 las capas de todos los del sector, y se acumula.
- Impacto > 500 al casco: 3/16 de perder un módulo.

## 4. Armas
Daño de onda: `potencia / max(1, d²/32768)`; cero a partir de 1.000 unidades por eje (F). Cada disparo cuesta 166 de carga (F).
- M (ADR-03): alcance de puntería 6.000 unidades y cadencia propia por arma.
- M (ADR-03): los proyectiles estallan también al tocar una nave hostil (120 unidades).
- F: mina, contacto a 320 unidades, vida 120 s. Plaga: no daña naves; suma infección al planeta, sin que la frenen los escudos. Por turno crece 1/64 y mata `plaga / 64 · población / 3.000` (ADR-48; la base mataba plaga/64 fijo): 1,6 % con una bomba, 15,6 % al máximo.
- M (ADR-36): toda nave alcanzada por la explosión de una mina, aun con escudos, vuela al 50 % de su velocidad por 4 s, también con impulso. No se acumula: otra mina reinicia el tiempo.
- M (ADR-36): una mina armada estalla con un daño de onda ≥ 250: láser a menos de unas 310 unidades, misiles a 400, otra mina a 540. Los disparos la tocan (120 unidades) salvo que sea propia o aliada. El daño cuenta para quien la puso.
- M (ADR-29): una mina armada se camufla para los demás bandos: solo se nota una distorsión del espacio.
- F: el láser disparado por un planeta tiene potencia 2.000.

## 5. Planetas y economía (F)
- Categorías 0–30.000: minería, educación, puerto, fabricación, agricultura, defensa. Desarrollo = media.
- Van en 5 niveles de 6.000 puntos (M, ADR-43), o hasta donde deje el mundo (§8e). El efecto cambia solo al completar un nivel.
- Cuestan 2.000, 4.000, 6.000, 8.000 y 10.000 créditos: 30.000 en total. Una persona compra niveles enteros; la IA puede pagar una parte.
- El daño baja puntos. Un nivel se pierde cuando le falta más de un cuarto; antes de eso se repara pagando la parte que falta.

| Mejora | Qué da por nivel | Al máximo |
|---|---|---|
| Minería | 1 t de mineral propio cada 10 s | 5 t |
| Educación | 20 % más de tributo | El doble |
| Puerto | 1.200 de vida al orbitar | 6.000 |
| Fabricación | 20 % de la velocidad con que repone la tienda | 100 % |
| Agricultura | 20.000 habitantes de tope | 100.000 |
| Defensa | 1 escudo, 1 escolta (de 1 a 4) y 15 % de fuerza de la flota (§8d) | 5 escudos, 4 escoltas, 130 % |

- Con Minería, Puerto y Fabricación en nivel 2 manda una nave minera (§8f). Con todo en nivel 3, flotas de ataque (§8d).
- M (ADR-11): cada planeta tiene una afinidad por facción: propia + imperio/4, entre ±20.000. Es de la facción que aventaja a la segunda en ≥ 5.000. Lo que pasa del máximo se resta a las demás. Con dos bandos equivale a la base.
- Un planeta es hostil si es de un bando enemigo, si su afinidad contigo es ≤ −5.000 o si su potencia es enemiga (§6b).
- Turno planetario cada 10 s y tributo cada 60 s.
- Mejorar un planeta = invertir. 1 crédito = 1 punto, tope 30.000 por categoría.
- Precio del mineral por 100 t: `max(1, (32767 − recursos)/10)`.
- Préstamos: pasos de 100.000, sin interés, garantía = lo invertido. Con deuda no se invierte. Presta un planeta habitado que no sea enemigo; se devuelve en cualquiera.

## 6. Conquista (F, ADR-02)
Hay dos caminos, y ninguno es automático:
1. **Fuerza:** bombardear hasta población 0 y colonizar con al menos 200 colonos.
   - **Muertos por impacto (ADR-48):** 1 cada 10 de daño, ya descontados los escudos. Desde 3.000 habitantes son `población / 3.000` veces más: con 20.000, un misil mata 656 en vez de 100. Sin escudos, 20.000 habitantes son unos 87 misiles o 22 lanzas solares; 3.000 son 30 u 8.
   - **Ruina (ADR-18):** si el golpe final es un Planetbreaker, nadie puede colonizar durante `población antes del impacto / 2` segundos. Una bomba vacía hasta 3.200 personas como máximo, así que el tope es de unos 27 minutos. Se puede minar mientras tanto.
2. **Influencia:** invertir, comerciar tras un auxilio o curar la plaga hasta lograr 5.000 de ventaja.

## 6b. Diplomacia (M, ADR-33)
Cada par de bandos tiene un trato. Se empieza en guerra.

| Trato | Disparos y flotas | Comercio | Recarga y refugio |
|---|---|---|---|
| Enemigo | sí | no | no |
| Neutral | no | sí | no |
| Aliado | no | sí | sí |

- Para subir un escalón hacen falta los dos: uno propone y el otro acepta en 45 s. Para bajarlo alcanza uno.
- Un aliado por bando, y solo si queda un tercero en pie. Quien declara la guerra a uno, la tiene también con su aliado. Si los dos últimos bandos son aliados, ganan juntos; también por tiempo.
- En el planeta de otro bando no se invierte, aunque haya paz: se lo quitarías.
- **Confianza** de un bando en otro, de −60 a 100. Cada 200 de daño recibido resta 1. Con pacto y por debajo de −25, vuelve la guerra. Cada 10 s: +2 hasta 0 si es negativa, +1 hasta 50 en paz. Romper una alianza −20, declarar la guerra −40, regalo de 20.000 créditos +10. Al firmar sube al menos a 0.
- **IA**, cada 10 s: `confianza + misión + 60 · (sus puntos − los míos)/(suma) + 20 si comparten enemigo − 40 si se queda sin enemigos`. Con el que va primero, mientras queden más de dos bandos, el término de puntos se cambia por −50. Misión: −25 con las de pelea, +25 con las de dinero, 0 con Dominio, Imperio o ninguna (§8). Paz desde 30, alianza desde 40 con 20 de confianza, guerra desde −25 pasada la paz inicial. Siempre contesta.
- **Potencias neutrales:** aliada con 4.000 de afinidad de imperio, enemiga con −4.000. Vale para sus planetas indecisos: la aliada recarga y refugia; la enemiga dispara y no comercia. Regalo de 20.000 créditos: +1.000.

## 7. Derrota y victoria (F)
- Energía 0: nave destruida. Reaparece a los 3 s en su base con ≥ 1 escudo si quedan cascos (5 de reserva).
- Normal conserva equipo especial y la mitad del resto; difícil lo pierde todo.
- Cae la facción sin capitanes o sin planetas afines; sus planetas quedan disponibles. La partida termina si no queda ninguna persona en pie, queda una sola facción o las dos últimas son aliadas. Con límite de tiempo gana la mayor puntuación.
- Puntuación = Σ población + Σ desarrollo/4 + 2.000 por planeta afín.
- Recompensa por destruir a un capitán (M, ADR-44): 20.000 más el 30 % de lo que cuesta su equipo si su facción va primera en puntuación, o el 10 % si no. Tope 500.000. Cuentan escudos, módulos y aparatos; no la munición. Se cobra por cada nave perdida.
- También gana quien cumple su misión secreta (§7b) o retiene una Esfera de Dyson (§7c).

## 7b. Misiones secretas (M, ADR-37)
Diseño y mediciones en `VICTORIA.md`; cantidades en `rules.gd` (`QUEST_*`).
- Dos al azar por bando, posibles y de un mazo común de nueve (M, ADR-58): ninguna se repite mientras queden que le sirvan; si no, se baraja un mazo nuevo. Elige el capitán que lo encabeza. A los 30 s queda la primera.
- Dominio: una cantidad fija de planetas, durante 3 min (M, ADR-58). Recomendada con 2, 3, 4, 5 y 6 bandos: 8, 7, 6, 5 y 5 en mapa chico; 16, 14, 12, 11 y 10 en el medio; 24, 20, 18, 17 y 16 en el grande. En 10 min, tres cuartos de eso. El margen va de la mitad a una vez y media. Magnate: créditos de un solo capitán, durante 2 min; al morir pierde un cuarto, solo quien tiene esa misión.
- Las demás se cumplen al llegar a la cantidad. En alianza, esas cantidades (no las de Dominio ni Magnate) se multiplican por los capitanes del bando.
- Némesis pide un mínimo a cada marcado. Un marcado eliminado lo da por cumplido; si caen los dos, toca otro rival.
- Al 75 %, un aviso sin nombre para todos, una vez por bando. Además, un cartel fijo para sus rivales mientras siga en 75 % o más; si baja, se va.
- Quien arma la partida ajusta cada meta (M, ADR-42) entre un mínimo y un máximo, en 5 pasos hacia cada lado. El ajuste se guarda en pasos: si cambian mapa, duración o rivales, la cantidad se acomoda sola.
- Mínimo / recomendada / máximo por capitán, en mapa medio:

| Misión | 10 min | 20 min | 40 min o sin límite |
|---|---|---|---|
| Dominio (4 bandos) | 5 / 9 / 14 | 6 / 12 / 18 | 6 / 12 / 18 |
| Cazador | 2 / 3 / 6 | 2 / 5 / 10 | 3 / 6 / 15 |
| Magnate | 200.000 / 600.000 / 1.000.000 | 400.000 / 1.000.000 / 2.500.000 | 1.000.000 / 2.500.000 / 8.000.000 |
| Némesis | 2 / 3 / 5 | 2 / 4 / 6 | 2 / 5 / 6 |
| Imperio | 10.000 / 30.000 / 50.000 | 20.000 / 50.000 / 100.000 | 40.000 / 100.000 / 200.000 |
| Almirante | 1 / 1 / 2 | 1 / 2 / 4 | 1 / 2 / 5 |
| Barón del mineral | 40.000 / 75.000 / 150.000 | 60.000 / 100.000 / 250.000 | 100.000 / 150.000 / 400.000 |
| Rey de las rutas | 200.000 / 500.000 / 750.000 | 500.000 / 1.200.000 / 2.000.000 | 1.000.000 / 2.500.000 / 4.000.000 |
| Azote | 1.000 / 2.000 / 5.000 | 1.500 / 3.000 / 10.000 | 2.000 / 5.000 / 15.000 |

- Magnate, Imperio y Barón: ×0,6 en el mapa chico y ×1,25 en el grande. Imperio nunca baja de 6.500.
- Cazador nunca pasa de la mitad de las naves con que empiezan los rivales.
- Almirante solo cuenta el planeta al que iba la flota, y si tenía 500 habitantes o más cuando salió (M, ADR-56).

## 7c. Esfera de Dyson (M, ADR-38)
- Solo en partidas de 20 min, 40 min o sin límite. Soles: 1, 2 o 4 según el mapa. Una esfera por bando y una por sol.
- La manda un planeta que pueda lanzar flotas (§8d), sin orbitarlo ni contar en el límite de flotas: 1 constructora sin armas y 4 escoltas, a un quinto de la velocidad de una flota.
- Resistencia de la constructora y de la esfera: 160.000 (20 min) o 240.000. Un golpe quita como mucho 8.000 a la esfera. La constructora en viaje siente la mitad: como mucho 4.000. La esfera empieza con lo que le quede a la constructora.
- Construcción de 36 s o 2 min 24 s; después, retención de 2 u 8 min. En cero, gana.
- Cada flota propia que llega después repara la mitad de su resistencia. Si llega durante la obra, además ahorra un sexto de la construcción: 6 s o 24 s (0,5 % o 1 % de la partida). Nunca acorta la retención.
- Los disparos no hacen retroceder el reloj.

## 8. IA (M, ADR-04)
Los rivales usan las mismas órdenes, costes y límites que el jugador.
Cada capitán de la IA solo usa los planetas que visitó, o todos con el Mapa estelar, que compra cuando puede (ADR-41). De los demás ve dónde están, y va a explorarlos si el mineral conocido le queda lejos. De los conocidos sabe a distancia las existencias y los fondos.
Estados: REPOSO → VIAJE → MINADO | COMBATE | BOMBARDEO → REPOSO.
Metas: minar, vender, comprar, reabastecer, invertir, colonizar, bombardear, cazar.
Interrupciones: huye con vida < `max(666, máx/3) >> (escudos/2)` (F); contesta a quien le causa daño por encima de su tolerancia.

Todos los rivales juegan igual (`CaptainAI.PLAN`, ADR-54): toleran 500 de daño, cazan 10 %, bombardean 12 %, invierten 20 % de sus créditos por visita, colonizan con 200, mantienen 3 rutas, mandan flota 25 % de las veces y pausan 1,8 s. Eligen la primera de sus dos misiones, y cada una cambia algo:

| Misión | Qué cambia | Al pactar |
|---|---|---|
| Dominio, Imperio | compra solo lo básico y la Guía; sale a invertir con 30.000 créditos en vez de 60.000 y pone el 90 %, primero en Agricultura hasta el tope; busca los indecisos con más gente | 0 |
| Cazador, Némesis | caza 40 %; Némesis busca antes a sus marcados | −25 |
| Azote | bombardea 40 % | −25 |
| Almirante | desde el 40 % de la partida compra solo lo básico y la Guía, vuelve a sus planetas y manda flota siempre que puede | −25 |
| Magnate | todas las rutas que pueda; ahorra desde el 40 % de la partida o el 20 % de la meta, y ahí compra solo lo básico | +25 |
| Rey de las rutas | todas las rutas que pueda | +25 |
| Barón del mineral | nada: minar ya es lo que hacen todos cuando no hay otra cosa | +25 |

En los tutoriales el rival no busca pelea (`CaptainAI.CALM`).

**Se adapta a la partida (M, ADR-55).** Solo con lo que también ve una persona: el reloj, los puntos y los avisos.
- Ritmo: los tiempos van en partes de la duración; sin límite cuenta como 2.000 s. En partidas de menos de 20 min la paz inicial se acorta en proporción.
- Marcador: `atraso = 1 − sus puntos / los del primero`. Multiplica por `1 + atraso` lo que invierte y las ganas de pelear del final.
- Aviso de que un rival está por ganar: caza y bombardea al menos 35 %, con preferencia por el que va primero. No sabe quién es.
- Con el 75 % de su propia misión: si es peleando, el doble de ganas; si no, deja de buscar pelea mientras no haya aviso de otro.

M (ADR-34), igual para todos:
- Caza y bombardea solo con 10 salvas de misiles, 4 escudos y 3 blindajes. Contestar un ataque no lo exige.
- Entre el 30 y el 60 % de la partida, la probabilidad de cazar y la de bombardear suben hasta 15 % (30 % para el que va muy atrás) si la suya es menor.
- Al elegir a quién cazar o bombardear, lo que es del bando que va primero cuenta como si estuviera al 40 % de su distancia; su capitán, al 25 %.
- Mientras haya guerra con el que va primero, la probabilidad de cazar es al menos `0,6 · recompensa / 500.000`. Lo persigue 2 minutos en vez de 1. Toda caza usa el impulso si la presa está a más de un sector.

| Dificultad | Pausa | Error de puntería | Paz inicial | Barrera |
|---|---|---|---|---|
| Fácil | ×2 | 700 | 6 min | no |
| Normal | ×1 | 380 | 3 min | no |
| Difícil | 0 (F) | 160 | 1 min | daña al jugador (F) |

## 8b. Razas (M, ADR-12)
Los factores viven en `resources/races/*.tres`. Las potencias neutrales también tienen raza.

| Raza | Ventaja | Desventaja |
|---|---|---|
| Terranos | rutas +25 % | — |
| Krath | daño recibido −25 % | influencia −20 % |
| Veyl | regeneración +50 % | bodega −20 % |
| Dromar | bodega +60 % | velocidad −10 % |
| Syndar | velocidad +20 % | crecimiento −25 % |
| Oolu | influencia +40 %, crecimiento +50 % | daño recibido +15 % |

## 8c. Rutas comerciales (M, ADR-13)
- Se abren en órbita, entre dos planetas de tu facción o afines: 10.000 créditos, sin repetir pareja.
- Un planeta es afín si no tiene facción, te prefiere con 1.000 de ventaja o más y su potencia no es tu enemiga.
- Máximo por capitán: 1, más 1 por cada planeta de su facción o afín, hasta 12. Perder un planeta no cierra las rutas de los demás, pero no se abren nuevas por encima del máximo.
- Con un planeta que solo es afín, la ruta paga la mitad. Si se une a tu facción, paga entera desde la entrega siguiente.
- El carguero va y viene a 4 puntos de velocidad y para 3 s en cada extremo. Si el planeta tiene estación, para en ella: ocupa un lugar libre del lado de afuera y gira con ella (0,25 rad/s). Sin estación, sobre el planeta.
- Pago por entrega = `(distancia · 0,25 · desarrollo medio + toneladas · precio/200) · raza`.
- Lleva hasta 500 t desde el planeta con más mineral; deja al menos 2.000.
- Cada entrega suma 120 a Puerto y Fabricación del destino.
- Energía 1.500, sin escudos. Quien lo destruye cobra 12.000 + 20 por tonelada. La ruta se pierde si uno de los planetas deja de ser de la facción o afín.

## 8d. Flotas de los planetas (M, ADR-20)
- **Defensa:** todo planeta con facción lanza solo su flota contra la nave enemiga o neutral que lo daña, o que daña a una nave de su bando o aliada dentro de su zona de influencia (§8f: de 4.200 a 7.800 unidades, unos 4 a 7 planetas de ancho). Es gratis.
  - No sale contra aliados suyos, ni si el agresor está oculto o a más de 12.000 en un eje: no lo alcanzaría.
  - Responder a un neutral no rompe el pacto. Caído el agresor, sigue con las flotas que atacan su planeta o los cargueros de su bando, si están cerca.
- **Ataque:** lo ordena un capitán en órbita de un planeta suyo con **todas las mejoras en nivel 3** o más y **2.000 habitantes** o más. Cuesta 20.000 por el crucero más 8.000 por escolta.
  - Bombardear un planeta de otra facción o indeciso. Los daños y la afinidad perdida cuentan como si disparara el capitán.
  - Cortar rutas: persigue los cargueros de un bando. Cada uno hundido paga 12.000.
- Composición: siempre un **crucero de batalla** y de 1 a 4 escoltas, una por nivel de Defensa. Viajan en cuña; **si cae el crucero, las escoltas se retiran**.
- **Descanso del hangar** (también para defenderse): empieza cuando vuelve la última nave. Son 30 s si la flota vuelve intacta, más 30 s si cayó el crucero y 10 s por cada escolta: de 30 a 100 s. Tras mandar una constructora son 60 s desde que sale.
- **Fuerza según la Defensa (ADR-51):** `0,55 + 0,15 · nivel`, con 1 como mínimo: 70 % en nivel 1 o sin defensa, 100 % en 3 y 130 % en 5. Multiplica la vida, los misiles y la recompensa del crucero. No toca a las flotas constructoras.
- En nivel 3, crucero: vida 5.000, 12 salvas de misiles (una cada 1,4 s), recompensa 25.000. Escolta: vida 1.500, 5 salvas (una cada 2,5 s). Sin escudos, 5 puntos de velocidad por raza, 120 s de autonomía. Al agotarse o quedarse sin blanco vuelve a su planeta.
- Hasta 2 flotas de ataque por bando fuera a la vez.
- IA: en cada visita a un planeta apto, pasada la paz inicial y con vez y media lo que cuesta la flota: 25 % de las veces, o siempre si es Almirante, pasado el 40 % de la partida (y le alcanza con el costo justo). La mitad de las veces corta rutas, si las hay.

## 8e. Tipos de exoplaneta (M, ADR-21)
Nivel máximo de cada mejora. En `resources/worlds/*.tres` va en %: 20 por nivel.

| Mundo | Cada 100 | Minería | Educación | Puerto | Fabricación | Agricultura | Defensa |
|---|---|---|---|---|---|---|---|
| Templado (y toda base) | 26 | 5 | 5 | 5 | 5 | 5 | 5 |
| Oceánico | 18 | 2 | 5 | 4 | 2 | 5 | 3 |
| Desértico | 18 | 5 | 4 | 5 | 4 | 2 | 5 |
| Helado | 14 | 4 | 5 | 4 | 3 | 1 | 5 |
| Volcánico | 12 | 5 | 2 | 3 | 5 | 1 | 4 |
| Supertierra | 12 | 5 | 4 | 3 | 5 | 4 | 5 |

- Estación orbital: nivel 1, 2 y 3 al 33, 66 y 99 % de desarrollo, de la raza que habita el planeta. Todos los mundos llegan al nivel 2; al 3, solo los templados y las bases. Queda por fuera de la burbuja del escudo: su borde, a 1,62 radios de órbita más 20 unidades.
  - Refugio: a una nave de su bando que orbita con escudos activos, el daño le llega dividido por 1,5 × nivel (1,5, 3 o 4,5), tanto al casco como a la capa.
  - Defensa: láser de 250 de potencia a 5.000 unidades cada 3, 2 o 1 segundos, al hostil más cercano. Cuentan los capitanes que ya orbitaron el planeta, cualquiera cerca mientras lo están atacando, y las flotas que vienen por él. No ve a quien va bajo el velo. No tiene vida propia: baja de nivel si el bombardeo baja el desarrollo.
- Ni la inversión ni las rutas pasan del tope.
- Población (M, ADR-44): cada nivel de Agricultura admite 4.000 habitantes y suma 10 % al crecimiento de 1/128 por turno. Una base llega a sus 20.000 hacia el minuto 28.
- Civilizaciones neutrales (M, ADR-44): una cada 4 planetas sin capitán, con Agricultura en nivel 2 (o el tope de su mundo). Crecen el triple mientras no tienen facción.
- Consecuencia: solo templados y supertierras pueden lanzar ataques, y solo un templado llega a fabricar Planetbreaker y Plaga (97 % de desarrollo).

## 8f. Asteroides y naves mineras (M, ADR-25)
- Un campo de 5 rocas cada 4 sectores, lejos de los planetas. Cada roca guarda 600 a 2.000 t y recupera 20 t cada 10 s.
- Una nave capitana mina quieta a menos de 500 unidades: 250 t/s, escudos abajo, sin disparar. Moverse lo interrumpe.
- Un planeta con minería, puerto y fabricación en nivel 2 o más manda sola una nave (una por planeta, 5 por bando). Carga 500 t a 50 t/s, alcanza 16.000 unidades y deja el mineral en los recursos del planeta.
- Con todas las mejoras en el tope de su mundo, también mina planetas deshabitados dentro de la zona de su bando. Respeta 2.000 t. Elige el destino más cercano.
- Si el planeta cambia de bando, la nave se retira. Destruirla avisa a su bando.
- Zona de influencia: cada planeta suma `exp(-d²/r²)`, con `r = 4.200 + 3.600 · desarrollo`. Un punto es del bando que más suma, si pasa de 0,3. Es la mancha del radar.

## 9. Contrato de señales de `GameSim`
| Señal | Cuándo |
|---|---|
| `exploded(pos, weapon, power)` | estalla un proyectil |
| `fired(ship_id, weapon)` | alguien dispara; −1 si es un planeta |
| `ship_hit(ship_id, damage, shield_lost)` | una nave recibe daño |
| `ship_destroyed(ship_id, killer_id)` | nave o dron destruido |
| `ship_respawned(ship_id)` | un capitán reaparece |
| `planet_hit(planet_id, attacker_id)` | un planeta habitado va a recibir daño; se emite antes de aplicarlo |
| `planet_changed(planet_id)` | cambia de dueño o de bando |
| `trade_done(trader_id, planet_id, income)` | un carguero entrega y cobra |
| `notice(captain, text, kind)` | aviso para ese capitán, o para todos con `Rules.NONE` |
| `launched(shot)`, `shot_ended(id)` | nace o termina un proyectil |
| `helper_added(ship_id)` | dron, carguero o nave de flota nueva |
| `revealed(chosen, progress)` | justo antes del final: misión y progreso de cada bando |
| `game_over(winner_side, reason)` | fin de partida |

## 10. Decisiones (ADR)
- **ADR-01 (2026-12-26) Inercia.** La base no tiene. El encargo pide inercia parametrizada; se conservan los topes y el consumo.
- **ADR-02 (2026-12-26) Captura.** El encargo habla de capturar bombardeando. Se mantiene la regla base: bombardear vacía, colonizar captura.
- **ADR-03 (2026-12-26) Armas.** Se añade cadencia, alcance y contacto: con botón mantenido, el gasto de carga solo no frena la ráfaga inicial.
- **ADR-04 (2026-12-26) Personalidades.** La base usa la misma lógica para los tres rivales. Se diferencian con pesos sobre la misma máquina.
- **ADR-05 (2026-12-26, opcional desde ADR-11) Bandos.** Como en la base, los rivales forman un solo bando (Rojo) contra el jugador (Verde). Los colores distinguen capitanes.
- **ADR-06 (2026-12-26) Colisiones.** La simulación resuelve colisiones por distancia, sin cuerpos ni capas de física: la base es puntual y así el resultado es determinista. Quién golpea a quién se decide por bando.
- **ADR-07 (2026-12-26) Red.** Fuera de alcance. Un jugador. *Reemplazada por ADR-15.*
- **ADR-08 (2026-12-26) Mapa estelar.** Con el mapa, el radar muestra el bando de todos los planetas; sin él, solo los visitados.
- **ADR-09 (2026-12-26) Piloto automático.** Clic en el radar lleva la nave y la pone en órbita. En Difícil no cruza una barrera que la destruiría.
- **ADR-10 (2026-12-26) Láser.** Se omite el gasto de carga de la base mientras el láser está en vuelo; solo se cobra el disparo.
- **ADR-11 (2026-12-26) Facciones.** A pedido: hasta seis facciones, cada una por su cuenta, en lugar de Verde contra Rojo. La alianza rival de la base queda como opción.
- **ADR-12 (2026-12-26) Razas.** A pedido. Factores simples sobre reglas existentes; ninguna raza tiene órdenes propias.
- **ADR-13 (2026-12-26) Comercio.** A pedido. El carguero existe en el mapa: se ve, se protege y se asalta.
- **ADR-14 (2026-12-26) Naves 3D.** Mallas generadas por código en un visor transparente alineado con la cámara 2D. La simulación sigue siendo 2D.
- **ADR-15 (2026-12-26) Multijugador.** A pedido. El anfitrión corre la única simulación con reglas (ENet, UDP 24680, 2 a 6 personas). Los clientes mandan mandos (30/s) y órdenes, que pasan por `GameSim.order`, y dibujan una copia que `coast` mueve entre estados (naves 20/s; economía 4/s; sucesos en orden y sin pérdida). La nave propia se predice. Las personas ocupan los primeros puestos; la partida sigue mientras quede una en pie. En Difícil la barrera daña a todas las personas. Sin pausa. Un corte pasa la nave a la IA y el regreso se reconoce por una ficha guardada en cada equipo. `Net.VERSION` sube con cada cambio de reglas o mensajes.
- **ADR-16 (2026-12-26) Seguridad de red.** A pedido. DTLS de Godot con certificado nuevo por sala. La invitación lleva dirección, secreto de 128 bits y ese certificado, que el cliente exige: así se evita la suplantación. Expulsar renueva el secreto. En partida solo vuelve quien ya estaba, por su ficha. Los clientes no se hablan entre sí (`server_relay` apagado).
- **ADR-17 (2026-12-26) Nombre.** El juego se llama **Planetbreakers** desde la 1.17.0; antes, Path to War. Conservan el nombre viejo, a propósito: la carpeta de partidas y ajustes (`custom_user_dir_name`), el repositorio y el texto que se firma. Desde la 1.17.2 el juego se actualiza con `Planetbreakers.zip`; cada publicación lleva además `PathToWar.zip`, la única copia que buscan las versiones hasta la 1.17.1. `Updater` conserva el nombre del `.exe` de cada jugador.
- **ADR-18 (2026-12-26) Ruina.** A pedido; no está en la base. Solo cuenta el Planetbreaker: vaciar con otras armas permite colonizar enseguida, y hay que elegir entre conquistar y arruinar. Constante `RUIN_PEOPLE_PER_SECOND`.
- **ADR-19 (2026-12-26) Guardar partida.** A pedido, solo un jugador. `SaveGame` guarda todas las variables de la simulación, incluido el azar: al cargar sigue idéntica. Un campo nuevo entra solo, pero invalida las partidas viejas, que se rechazan con aviso. Tres lugares, sin autoguardado.
- **ADR-20 (2026-12-26) Flotas.** A pedido; no están en la base. No conquistan: bombardean o cortan rutas, y así colonizar e influir siguen siendo los únicos caminos. Lanzar un ataque deja al planeta 60 s sin defensa.
- **ADR-21 (2026-12-26) Tipos de exoplaneta.** A pedido; en la base todo planeta llegaba al 100 %. El tipo sale de la semilla, así la red no lo envía.
- **ADR-22 (2026-12-26) Internet por Epic P2P.** Sala sin puertos ni direcciones: la invitación lleva el identificador anónimo del anfitrión, un secreto y un canal al azar. No usa salas públicas de Epic: nadie puede buscar la partida. Los mensajes rápidos van numerados y los atrasados se descartan, porque Epic no los ordena. La red local sigue con ENet y DTLS.
- **ADR-23 (2026-12-26) Sonidos grabados.** 24 efectos creados con ElevenLabs a partir de descripciones propias reemplazan a los sintetizados al arrancar. La clave queda en `elevenlabs_clave.cfg`, fuera de git y del juego.
- **ADR-24 (2026-12-26) Tamaño del mapa.** En la sala se elige 4 × 4, 6 × 6 u 8 × 8 sectores, siempre con un planeta por sector y la mitad habitada. Distancias, velocidades y armas no cambian. Un jugador usa el mapa original de 8 × 8.
- **ADR-25 (2026-12-26) Asteroides y mineras.** A pedido; no están en la base. Las rocas salen de la semilla con un azar aparte, así una semilla da la misma galaxia que antes. Los capitanes de la IA no minan asteroides por su cuenta; sus planetas sí mandan naves.
- **ADR-26 (2026-12-26) Todos listos.** A pedido. En la sala cada persona, también el anfitrión, marca que está lista; recién entonces se puede despegar. Cambiar una opción de la partida desmarca a todos.
- **ADR-27 (2026-12-26) Actualización automática.** A pedido. Al abrir, el juego exportado consulta la última publicación de GitHub, la baja, comprueba la firma RSA del autor sobre versión y contenido, cambia sus cuatro archivos y se reinicia, solo desde el menú. No vuelve a versiones anteriores. Sin internet se juega igual. Desde la 1.15.0 vuelve a buscar cada 10 minutos en el menú; lo que encuentra así no se instala solo: aparece un botón.
- **ADR-28 (2026-12-26) Estaciones orbitales.** A pedido. El desarrollo se ve de lejos: `PlanetState.station()` da el nivel y la vista dibuja el modelo. Sin colisión ni efecto en las reglas, así que no cambia `Net.VERSION` ni las partidas guardadas.
- **ADR-29 (2026-12-26) Estaciones que defienden, camuflaje y Rompevelos.** A pedido. Deja sin efecto lo de "sin efecto en las reglas" de ADR-28. El refuerzo divide el daño en vez de multiplicar capas: cada capa ya lo divide por 2, y 5 × 4,5 capas harían invulnerable a la nave. `Net.VERSION` 8. Las partidas guardadas de antes se siguen cargando.
- **ADR-30 (2026-12-26) Aprender jugando.** A pedido.
  - «Primer vuelo»: mapa chico fijo (semilla 5), rival tranquilo, dificultad fácil, sin límite de tiempo y diez misiones con flecha y premio (`Missions`, `Rules.MISSION_PAY`). La misión vive en `GameSim.mission`, se guarda con la partida y se puede saltar. La novena enseña combate: a los 12 s, el planeta rival más cercano manda contra la base una flota de práctica (2 escoltas y un crucero de 15.000 de vida, para que haya pelea) y se cumple al caer el crucero, lo derribe quien lo derribe. Si se vuelve entera, sale otra a los 12 s; sin rival en guerra, se da por cumplida.
  - «Práctica de armas» (`Drill`): mismo mapa, 3 escudos, 2 blindajes y 3 condensadores, y nueve pasos. Naves: láser a un dron quieto, misiles al dron en movimiento, lanza solar a su escudo y mina en su camino. Aparatos: Rompevelos, Velo espectral y Motor de grieta. Planetas: Campo Banshee y lanza solar a su escudo. El dron (6.000 de vida, no muere ni dispara) está a 3.500 unidades de la base y gira en un radio de 1.100; el planeta es el neutral habitado más cercano, con 6.000 habitantes al menos y sin rencor mientras dura el paso. Escudos y daño son los de siempre: una capa de nave cae a la tercera lanza solar y una de planeta, a la séptima seguida. Cada paso repone su munición y apaga el velo y el Campo Banshee.
  - «Conquista» (`Conquest`): mismo equipo y seis pasos. Un duelo con la nave nodriza del rival (2 escudos, 4 blindajes y 20 misiles), que espera a más de 9.000 unidades de la base y pelea cuando uno se acerca. Después, los dos planetas más cercanos a la base pasan a ser colonias suyas de 3.000 habitantes, sin estación ni flota: el primero se infecta, se vacía, se coloniza con 500 colonos regalados y se cura; el segundo se arrasa con un Planetbreaker. Mientras dura, el rival no junta colonos, y perder la nave no gasta equipo ni reservas.
  - «Diplomacia» (`Envoy`): mapa de «Primer vuelo» con un segundo rival, porque una alianza pide un tercero en pie, y cinco pasos. El neutral habitado más cercano empieza con 4.500 de afinidad y se une con mejoras; un regalo vuelve aliada a su potencia; otro da confianza con el rival; después se le propone la paz y la alianza, que siempre acepta. Nadie firma ni ataca antes de su paso, y nunca faltan créditos para dos regalos.
  - Al terminar un curso, la tarjeta queda en pantalla y ofrece seguir con el próximo o quedarse en esa partida.
  - En «Primer vuelo», los 200 colonos de la primera colonia ya vienen a bordo.
  - Libreto de los cuatro cursos en `Missions.LIST`: presentación (`say`), orden (`hint`), festejo de 3 s más lo que lleva leerlo (`done`) y pista a los 25 s (`help`). Fuera de ahí no hay misiones ni premios.
  - Consejos (`Coach.TIPS`): salen una vez por persona, también en red; se apagan en Ajustes.
  - Colonos: nacen en los planetas que prefieren a tu bando, `ventaja de afinidad / 512` cada 10 s, y esperan hasta 500 o 1 cada 8 habitantes. Antes subían solo al llegar; ahora también mientras se orbita.
  - Motor Helión (sección 2). `Net.VERSION` 9: cambian una regla y el libro de naves.
- **ADR-31 (2026-12-26) El impulso gasta carga.** A pedido. La base cobraba energía por exceso y pedía 1.000: la nave inicial tiene 999, así que nunca lo tenía. Ahora comparte la carga con las armas: un tanque inicial da unos 4,5 s, lo mismo que seis disparos. El tope queda por debajo de los torpedos (18 puntos) aun con tres motores. La IA lo usa para huir y en viajes de más de un sector, guardando un 35 % de carga. `Net.VERSION` 10.
- **ADR-32 (2026-12-26) El líder vale más.** A pedido. La base paga 500.000 + azar·32 por cualquier capitán, y convenía cazar siempre al más débil. Ahora depende de la puntuación (`GameSim.captain_bounty`) y el precio del líder se ve en el marcador y bajo su nave. Montos sin medir en partida. `Net.VERSION` 11.
- **ADR-33 (2026-12-26) Diplomacia.** A pedido. La base no tiene pactos. Se empieza en guerra para que una partida sin tocar la diplomacia se juegue como antes; todo lo que preguntaba «¿otro bando?» pregunta ahora `GameSim.relation` o `stance`. La IA pierde interés en la paz cuando se queda sin enemigos, para que la galaxia no se congele. Las partidas guardadas de antes cargan en guerra. Montos medidos solo entre bots. Entra en `Net.VERSION` 11, junto con ADR-32. Ajuste a pedido: con la primera fórmula la IA buscaba la paz con el que iba primero (43 % de sus tratos en guerra, contra 65 % del resto) y casi todos aceptaban la paz a los 10 s. Ahora desconfía del líder y pide 30 de interés: en 60 partidas entre bots, el tiempo sin ninguna guerra pasó de 29 % a 0 %. A cambio, los bots pactan poco entre ellos.
- **ADR-34 (2026-12-26) Rivales para el final de partida.** A pedido. Los agresivos atacaban con 2 escudos y quedaban fuera pronto; ganaba casi siempre el Mercader, que no pelea. Medido entre bots, 30 partidas por caso: con cinco rivales la primera caída pasó del minuto 10,6 al 14,2 y el Mercader de ganar 28 a 24; con tres, en semillas distintas de las usadas para elegir los valores, casi no cambió (13,8 a 14,9, y 24 victorias en los dos casos). La ventaja del Mercader sigue abierta. No cambia mensajes ni reglas que calcule el invitado: `Net.VERSION` sigue en 11.
- **ADR-35 (2026-12-26) Ajuste del combate.** A pedido. `Balance` multiplica 16 números del combate (de ×0,1 a ×3): daño de cada arma, recarga, casco y escudos de las naves, y escudos y láser de planetas y estaciones. Se mueve en Pausa → Balance del combate, solo corriendo desde el proyecto y en partidas de un jugador; en red, en las pruebas y en el juego publicado siempre es ×1. Se guarda en los ajustes del equipo, no en la partida guardada. Un valor que convenza se pasa a `rules.gd` o al `.tres` y aquí.
- **ADR-36 (2026-12-26) Minas que frenan y se destruyen.** A pedido; en la base solo dañan. Destruirla la hace estallar en su sitio en vez de borrarla: premia dispararle de lejos y permite usarla como trampa. Sube `Net.VERSION` a 12 porque el freno cambia el vuelo que predice el invitado.
- **ADR-37 (2026-12-26) Misiones secretas.** A pedido. El anfitrión manda a cada invitado solo la de su bando y las revela al final; el reparto no sale de la semilla si juega más de una persona, para que nadie pueda deducirlo. Las partidas guardadas de antes cargan sin misiones. En alianza se multiplica por capitanes porque un bando de cinco cumplía en minutos. Entra en `Net.VERSION` 13.
- **ADR-38 (2026-12-26) Esfera de Dyson.** A pedido. Un objetivo a la vista de todos para cerrar la partida. El tope por golpe evita que caiga por unos pocos Planetbreakers. A pedido, la constructora siente la mitad del daño, porque es cara, y cada llegada durante la obra la acorta; el ahorro se duplica en 40 min, igual que la construcción. Entra en `Net.VERSION` 13.
- **ADR-39 (2026-12-26) Más carga.** A pedido. La carga máxima sube un 15 % para disparar y usar el impulso más tiempo; la recarga por segundo y los gastos no cambian, así que llenarla del todo tarda un 15 % más. Entra en `Net.VERSION` 15.
- **ADR-40 (2026-12-26) Mejoras por niveles.** A pedido: el porcentaje no decía qué se ganaba. Son 20 niveles de 5 % porque así todos los topes de los mundos caen en un nivel entero. La inversión sigue siendo punto a punto. Para atacar alcanza con el 50 % justo; antes había que pasarlo. Educación no hacía nada propio: ahora sube el tributo (`EDUCATION_TAX`).
- **ADR-41 (2026-12-26) La IA explora.** A pedido: conocía todo el mapa desde el inicio. En 36 partidas entre bots de 40 min, contra la versión anterior: 22 % menos riqueza al minuto 3, 14 % menos al 5 y 15 % menos al 10; al 15 ya no hay diferencia. Las terminadas antes del minuto 20 no cambian (24), pero más por eliminación (13 contra 7). Contar los planetas sin explorar como si tuvieran mineral las acortaba de 17 a 12 min. No cambia mensajes ni el vuelo: no sube `Net.VERSION`.
- **ADR-42 (2026-12-26) Metas ajustables.** A pedido. Márgenes estimados con 90 partidas entre bots de la 1.7.3 (79 llegaron a 10 min, 56 a 20 y 18 a 40) y puestos por encima de lo típico, porque una persona rinde más. A 40 min los datos son pocos y solo de los que sobrevivieron. El mapa cambia el mineral, los créditos y la población; en las rutas no se vio efecto, ni un efecto claro de la cantidad de rivales en el dinero. Magnate e Imperio suben a 40 min: la mitad de los bots en pie ya los cumplía. Entra en `Net.VERSION` 18.
- **ADR-43 (2026-12-26) Mejoras de 5 niveles.** A pedido: 20 niveles daban poco cada uno y no se notaban. Reemplaza el reparto de ADR-40. El costo sube por nivel pero suma lo mismo (30.000). Los topes de los mundos se redondean a niveles enteros. Un indeciso nace con nivel 0 o 1 en cada mejora (6 de cada 10 veces, 1). El margen de un cuarto evita que un rasguño apague un nivel. Dos tandas de 40 partidas entre bots de hasta 40 min, contra la 1.9.0: duran más (mediana de 18,7 min contra 13,9) y los Mercaderes siguen ganando la mitad (20 y 20); Corsarios 10 contra 14, Colonos 10 contra 6. Son pocas partidas para afirmar más que eso. Entra en `Net.VERSION` 19.
- **ADR-44 (2026-12-26) Rutas, población, neutrales y recompensa.** A pedido. Las rutas crecen con el imperio y la afinidad ya da algo antes de ganar el planeta. Agricultura prometía 100.000 habitantes, pero una base tenía 12.000 al minuto 30: el tope baja a uno que se alcanza y cada nivel acelera el crecimiento. Hay la mitad o menos de civilizaciones neutrales, porque ganar una temprano daba población y flota de regalo; por eso Dominio pide más % en los mapas mediano y grande. Reemplaza los montos de ADR-32: 500.000 de entrada rompían la economía, y ahora el premio sigue al equipo. 24 partidas entre bots de hasta 40 min, antes y después: el líder cayó ante otro capitán 50 y 87 veces, la duración mediana fue 16,1 y 16,7 min, y los Mercaderes ganaron 13 y 13. El máximo de 12 rutas cuida el cupo de `MAX_SHIPS`. `Net.VERSION` 20.
- **ADR-45 (2026-12-27) Los planetas defienden a las naves.** A pedido. Usa la zona de influencia del radar, que empieza en unos 4 planetas de ancho, para que lo que se ve sea lo que se defiende. Comparte hangar y descanso con el resto de las flotas. 24 partidas entre bots de hasta 40 min, sin y con la regla: capitanes derribados 400 y 441, partidas terminadas sin rivales con naves 10 y 16, duración mediana 19,8 y 19,1 min. Entró en la 1.13.0, sin publicar todavía, con el mismo `Net.VERSION` 20.
- **ADR-46 (2026-12-27) Cargueros que atracan y misiles.** A pedido. El carguero para en la estación, que se corre hacia afuera para no pisar el escudo nuevo; también dispara y recibe golpes desde ahí. Pago y parada no cambian; el viaje varía apenas y no se midió cuánto cambia el ingreso por minuto. «Misiles» es el torpedo con otro nombre y otro dibujo: la simulación sigue con un disparo recto por salva, y por dentro es `TORPEDO`. Entra en `Net.VERSION` 20.
- **ADR-47 (2026-12-27) Descanso según las bajas.** A pedido. Reemplaza los 60 s fijos desde la salida (ADR-20): cuidar la flota devuelve antes la defensa, y destruirla deja al planeta abierto más tiempo. 24 partidas entre bots de hasta 40 min, antes y después: capitanes derribados 441 y 443, duración mediana 19,1 y 19,1 min.
- **ADR-48 (2026-12-27) Más gente, más víctimas.** A pedido: 20.000 habitantes no caían ni con 400 s de misiles, y la plaga casi no los tocaba mientras vaciaba enseguida a los planetas chicos. Los dos se apartan de la base, que restaba una cantidad fija. En las bombas, hasta 3.000 habitantes no cambia nada; se calcula como un desgaste continuo para que muchos golpes chicos valgan igual que uno grande y un Planetbreaker no arrase de una un planeta lleno. En la plaga, los chicos aguantan más. Solo con las bombas, 24 partidas entre bots de hasta 40 min, antes y después: capitanes derribados 443 y 444, victorias por Azote 2 y 2, duración mediana 19,1 y 17,4 min. `Net.VERSION` 21.
- **ADR-50 (2026-12-27) Impulso con tanque propio.** A pedido. Cambia ADR-31: esquivar costaba disparos, y el juego es de puntería. El tanque es corto para que siga siendo una decisión. La mejora alarga cada tramo pero también lo que tarda en llenarse, así que la fracción de tiempo con impulso no pasa del 29 %. Con cinco condensadores el impulso duraba 31 s: ahora, 5,5 como máximo. La mejora sumaba 2 s por nivel y se bajó a 0,5 tras probarla (2026-12-28): con tres tanques y tres motores se recorrían 43.500 unidades de un tirón, casi un mapa medio entero (49.152); ahora, 23.900. 12 partidas entre bots de hasta 20 min con cada regla (incluye ADR-51, y con la mejora en 2 s): capitanes derribados por minuto, 1,15 antes y 1,19 después; por otro capitán, 0,64 y 0,63.
- **ADR-51 (2026-12-27) Flota según la Defensa.** A pedido. Un planeta sin defensa sacaba un crucero completo. El nivel 3, el mínimo para atacar, queda igual que antes. La recompensa cambia igual, para que provocar planetas débiles no sea negocio. 18 partidas entre bots de hasta 25 min con cada regla: capitanes derribados por minuto, 1,14 antes y 1,18 después; terminaron 17 y 14. `Net.VERSION` 23.
- **ADR-49 (2026-12-27) Niebla de batalla.** A pedido, optativa por partida (`MatchConfig.fog`), apagada de fábrica y en los tutoriales. Reglas en §1b. En 16 partidas entre bots de 15 min, con la IA también a ciegas de naves lejanas, los puntos quedaron parejos: 1.496.000 sin niebla y 1.490.000 con ella; los planetas al final, 205 y 261. La planilla del anfitrión sigue mandando el estado real de planetas y naves: un cliente modificado podría verlo. Sube `Net.VERSION` a 22.
- **ADR-52 (2026-12-28) Español e inglés.** A pedido. Usa la traducción de Godot (`tr`, plurales, `.po`) con la frase española como origen, para que el código se siga leyendo solo. La simulación ya no arma frases: emite una clave de `Notices` con números, y cada equipo la dice en su idioma; el invitado rechaza claves, datos o índices que no correspondan. Así la partida y las partidas guardadas no dependen del idioma. Los ítems llevan nombres propios en los dos idiomas (`STYLE_GUIDE.md`); por dentro conservan los suyos (`TORPEDO`, `NEUTRON`, `SCREAM`, `WARP`…), y este documento usa los nuevos también en las decisiones anteriores. No cambia ninguna regla. Cambia mensajes de red: entra en `Net.VERSION` 24.
- **ADR-53 (2026-12-28) Infección a la vista.** A pedido. La plaga de un capitán la sabía solo él; ahora se ve en su nave y viaja con ella, en un byte, a todos los de la sala. No cambia ninguna regla. `Net.VERSION` 25.
- **ADR-54 (2026-12-28) Rivales sin personalidad.** A pedido: con misiones secretas, Corsario, Mercader y Colono eran otra capa encima de lo mismo. Reemplaza a ADR-04. Los valores comunes salen del promedio de los tres. 30 partidas entre bots de 20 min, antes y después: duran 14,1 y 15,1 min; capitanes derribados por minuto, 1,03 y 1,10; se ganaron por misión 8 y 13; planetas habitados con dueño al final, 14 y 18. `MatchConfig` ya no lleva la personalidad; las partidas guardadas de antes se siguen abriendo. `Net.VERSION` 26.
- **ADR-55 (2026-12-28) Rivales que se adaptan.** A pedido. Los tiempos eran fijos: en 10 minutos la IA nunca llegaba al final agresivo. No hay ventajas ocultas ni se mide a la persona: la dificultad sigue siendo la elegida. También aprende Magnate y Almirante: gastaba todo en equipo antes de llegar a ellas. Dedicada al Almirante desde el principio ganaba a los 3 a 5 min, porque una colonia recién nacida cuenta como planeta vaciado; por eso espera al 40 %. 30 partidas entre bots por caso, contra ADR-54: en 20 min, 13 y 18 ganadas por misión, 15,1 y 14,2 min, 1,10 y 1,03 capitanes derribados por minuto; en 10 min, 10 y 13, 9,3 y 8,5 min, 0,96 y 0,87. Avance medio en 20 min: Magnate de 5 a 44 %, Almirante de 0 a 46 % (33 % con ADR-56).
- **ADR-56 (2026-12-28) Mínimo en Almirante.** A pedido. Solo cuenta el planeta que era blanco de la flota y tenía 500 habitantes o más cuando salió (`Rules.ADMIRAL_PEOPLE`, `ShipState.goal_people`). Una colonia recién nacida tiene 200 a 350. Se probó con 1.000 y casi nadie la cumplía: 1 de 36 bots con 1.000 y 8 de 36 con 500, en partidas de 20 min; entre las colonias chicas y las bases con 5 escudos casi no hay planetas.
- **ADR-57 (2026-12-28) Imperio más alto.** Lo notó el dueño jugando: se cumplía sumando neutrales. En mapa grande hay 15, y casi todos llegan a 8.000 habitantes hacia el minuto 10 (unos 100.000 entre todos), así que nueve daban los 75.000. La meta media sube a 30.000, 50.000 y 100.000 según la duración. Además la IA aprende a buscarla: con dos bots de Imperio por partida, en 18 de 40 min, antes el mejor llegó a 20.000 habitantes; después, varios pasaron de 60.000 y dos cumplieron. En 30 partidas de 20 min la cumplen 7 de 21, y en 30 de 10 min, 4; duran lo mismo que antes. Dominio usa la misma conducta y sube de 30 a 48 % de avance medio en 20 min, pero sigue sin cumplirse.
- **ADR-58 (2026-12-28) Dominio fijo y mazo común.** A pedido, tras una partida que empezó pidiendo 8 planetas y terminó pidiendo 16: era un % de los habitados y todos colonizan. Los mapas tienen 16, 36 y 64 planetas y se llenan entre los minutos 5 y 20, así que la cantidad se fijó por lo que llega a juntar un bot dedicado, y baja con más bandos. También le tocó Dominio a los tres: ahora se reparte de un mazo común. En 30 partidas de bots de 20 min, Dominio pasa de no alcanzarse nunca a que lleguen a la cantidad 5 de 15 bandos que la eligieron, y 4 ganan; las partidas duran 13,6 min (antes 14,3). En 10 min, también 5 de 15 y 4 ganan.
