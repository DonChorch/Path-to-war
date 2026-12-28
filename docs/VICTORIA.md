# Diseño: misiones secretas y Esfera de Dyson

**Estado: programado en la 1.7.0.** Las reglas vigentes están en `RULEBOOK.md` §7b y §7c; los números, en `rules.gd`.

Se suman dos formas de ganar. Las de hoy siguen igual: último en pie y puntuación al acabar el tiempo.

## 1. Misiones secretas
Desde la 1.9.0 estas cantidades son las recomendadas, en mapa mediano; los márgenes están en `RULEBOOK.md` §7b.
- Al empezar, cada jugador recibe 2 al azar y elige 1; la otra se descarta. Si no elige en 30 s, queda la primera. La IA también elige.
- En alianza, una por bando: elige el capitán que lo encabeza.
- Las 2 de un jugador son distintas, pero pueden repetirse entre jugadores: son 9 y harían falta 12 para 6.
- Solo salen las que se pueden cumplir en esa partida.
- Son secretas: cada uno ve solo la suya. Al terminar se muestran todas, con su progreso.
- En red, la misión ajena no se envía a los demás equipos.
- Cumplirla gana la partida.
- **Aviso anónimo:** cuando alguien llega al 75 % de su misión, todos reciben «Alguien está por cumplir su objetivo», sin decir quién ni cuál. Una sola vez por jugador. Además, sus rivales ven un cartel fijo mientras siga en 75 % o más.

| Misión | Objetivo | 10 min | 20 min | 40 min o sin límite | Cómo la frenan |
|---|---|---|---|---|---|
| Dominio | Controlar esta parte de los planetas habitados durante 3 min | según mapa | según mapa | según mapa | Quitando uno |
| Cazador | Destruir naves capitanas, de cualquier rival | 3 | 5 | 6 | Esquivando |
| Magnate | Retener créditos durante 2 min | 600.000 | 1 millón | 2,5 millones | Destruyendo su nave: pierde un cuarto de los créditos |
| Némesis | Destruir naves de 2 rivales marcados (mínimo a cada uno) | 3 (1) | 4 (1) | 5 (2) | Esquivando |
| Imperio | Sumar habitantes entre sus planetas | 15.000 | 25.000 | 60.000 | Bombardeando |
| Almirante | Vaciar planetas enemigos con flotas | 1 | 2 | 2 | Derribando los cruceros |
| Barón del mineral | Vender o traer con mineras estas toneladas | 75.000 | 100.000 | 150.000 | Atacando mineras y disputando asteroides |
| Rey de las rutas | Ganar créditos con rutas | 500.000 | 1.200.000 | 2.500.000 | Destruyendo cargueros |
| Azote | Eliminar habitantes enemigos con bombas | 2.000 | 3.000 | 5.000 | Con escudos y estaciones |

Cantidades elegidas según las mediciones de la sección 4, salvo Rey de las rutas: una persona ganó con 500.000 a los 8 min de una partida de 40. Cinco rutas bien armadas dan de 50.000 a 160.000 por minuto si nadie las corta, mucho más que las de los bots. Dominio: 50 % en mapa chico y mediano y 40 % en grande (desde la 1.13.0, con menos planetas habitados).

- **Némesis:** si un marcado queda eliminado, su mínimo se da por cumplido; si caen los dos, toca otro rival. No sale con un solo rival.
- **Magnate:** perder créditos al morir es una regla nueva, solo para quien tiene esta misión.
- **Barón del mineral:** cuenta lo que traen las naves mineras.

## 2. Esfera de Dyson
La puede construir cualquiera, además de su misión. **Solo en partidas de 20 min, 40 min o sin límite**; en las de 10 no hay soles, ni opción en Flotas, ni sección en el pad.

**Soles:** 1 en mapa chico, 2 en mediano y 4 en grande, a distancias parejas de las bases y siempre visibles en el radar.

**Flota de construcción**
- 1 constructora sin armas y 4 escoltas.
- La manda cualquier planeta propio que cumpla los requisitos de flota de hoy: las 6 categorías por encima del 50 % y 2.000 habitantes.
- Una por planeta, varios planetas a la vez, sin el límite de 2 flotas. Cada planeta espera 60 s para mandar otra.
- Se ordena desde Flotas, sin orbitar el planeta.
- Vuela a un quinto de la velocidad de una flota: hasta 90 s de viaje. Las minas la frenan.
- En viaje siente la mitad del daño: ningún golpe le quita más de 4.000.
- El daño del viaje no se repara: la esfera empieza con la resistencia que le quede.

**Etapas**
1. Viaje: aviso a todos; se puede interceptar.
2. Construcción, 3 % de la duración de la partida en 20 min y 6 % en 40: los paneles se cierran alrededor del sol y ya se puede atacar.
3. Retención, 10 % de la duración en 20 min y 20 % en 40: cuenta regresiva a la vista de todos. En cero, gana.

Sin límite de tiempo usa los valores de 40 min. En una de 40, la flota tiene que salir antes del minuto 28 para llegar a ganar.

**Límites:** una esfera por facción y una por sol. Las flotas siguientes la reparan; las que llegan durante la obra también la acortan. Nunca acortan la retención. Los disparos no hacen retroceder el reloj: o se la destruye a tiempo, o gana.

| | 20 min | 40 min o sin límite |
|---|---|---|
| Construcción | 36 s | 2 min 24 s |
| Retención | 2 min | 8 min |
| Resistencia | 160.000 | 240.000 |
| Repara cada refuerzo | 80.000 | 120.000 |
| Ahorra cada refuerzo en obra | 6 s (0,5 %) | 24 s (1 %) |
| Precio, mapa chico | 600.000 | 600.000 |
| Precio, mapa mediano | 800.000 | 1.200.000 |
| Precio, mapa grande | 800.000 | 2.000.000 |

Ningún golpe le quita más de 8.000. Con 240.000, una nave sola con la Lanza solar tarda 54 s o más, y hacen falta 30 Planetbreakers.

## 3. Panel de la misión secreta
- Botón en el HUD junto a Diplomacia, tecla **T**, con el ícono de la misión, el progreso («5/8») y un punto `alert` si hay mensajes nuevos.
- Al empezar, dos cartas al centro; después, un panel a la derecha, sobre el radar. No pausa la partida. Oculta los consejos del tutorial mientras está abierto.
- Contiene la misión con su progreso, las esferas en curso (quién, en qué sol, cuánto falta) y los mensajes; si no entran, se ven los más nuevos.
- La esfera avisa en rojo arriba y marca su sol en el radar aunque el panel esté cerrado.

## 4. Mediciones (2026-12-26)
28 partidas entre bots de 40 min, dificultad media, sin alianza: 10 en mapa chico (3 capitanes), 10 en mediano (4) y 8 en grande (6).

| Mapa | Duración mediana | Ingreso acumulado del que más gana, min 10 / 20 |
|---|---|---|
| Chico | 19 min | 1,3 / 3,1 millones |
| Mediano | 27 min | 1,3 / 2,7 millones |
| Grande | 39 min | 1,6 / 2,9 millones |

- Planetas aptos por facción: 1 en promedio hasta el minuto 15; el máximo fue 5.
- El dato del mapa chico al minuto 20 sale de solo 2 partidas.
- Los precios suponen que el que más gana ahorra la mitad. Los de 20 min se estimaron con estas partidas de 40.

### Misiones
Las mismas 28 partidas (118 capitanes), contando en qué minuto cada bot habría cumplido cada misión. Los bots no las persiguen: sirve para descartar lo imposible y lo regalado, no para el ajuste fino.

| Misión | Cantidad original | Bots que la cumplían | Con la nueva, en 40 min (chico / mediano / grande) |
|---|---|---|---|
| Dominio | 60 % | 6 % / 0 % / 0 % | 10 % / 12 % / 8 % |
| Cazador | 8 | 6 % / 10 % / 12 % | 13 % / 25 % / 27 % |
| Némesis | 8, mínimo 3 | 6 % / 7 % / 0 % | 20 % / 15 % / 20 % |
| Magnate | 5 millones | nadie | 16 % / 27 % / 39 % ganó el doble en total |
| Imperio | 150.000 | 0 % / 0 % / 2 % | 10 % / 27 % / 29 % |
| Almirante | 4 | nadie | 0 % / 0 % / 4 % |
| Barón del mineral | 2 millones | nadie; 200.000 solo 10 % en grande | 0 % / 17 % / 25 % |
| Rey de las rutas | 1 millón | 3 % / 2 % / 10 % | 16 % / 25 % / 37 % |
| Azote | 100.000 | nadie; el máximo fue 24.709 | 10 % / 20 % / 33 % |

- Almirante no se puede medir así: los bots casi no usan flotas.
- Magnate se estimó con el ingreso total, porque los bots gastan en vez de ahorrar.

### Con bots que persiguen su misión
48 partidas de 20 y 40 min, antes de multiplicar por capitanes en alianza. Minuto mediano en que se cumple y cuántas de las repartidas:

| Misión | 20 min | 40 min |
|---|---|---|
| Dominio | nunca (0 de 15) | nunca (0 de 15) |
| Cazador | 14,8 (6 de 7) | 13,4 (4 de 7) |
| Magnate | 14,5 (2 de 21) | 33,5 (1 de 21) |
| Némesis | 9,2 (2 de 8) | 8,0 (1 de 8) |
| Imperio | 18,3 (1 de 18) | 22,1 (1 de 18) |
| Almirante | 16,6 (1 de 7) | 24,9 (1 de 7) |
| Barón del mineral | 15,3 (2 de 8) | 23,0 (1 de 8) |
| Rey de las rutas | 15,3 (1 de 9) | 21,7 (4 de 9) |
| Azote | 9,5 (3 de 11) | 12,5 (1 de 11) |

Se levantaron 17 esferas y ganaron 4, todas en partidas de 20 min.

## 5. Por hacer
- Las misiones no tardan parecido: Azote y Némesis son rápidas y Dominio casi no sale. Decidir los cambios jugando.
- Los bots no mandan varias flotas juntas para acortar la obra; solo refuerzan una esfera dañada.
- Vigilar al Mercader con Magnate y Rey de las rutas: ya gana 24 de 30 partidas entre bots.
