# Naves, planetas y efectos

En el juego desde la 1.13.0 (2026-12-27). Reglas visuales en `STYLE_GUIDE.md`; reglas de partida en `RULEBOOK.md`.

## Estilo por raza
Cada una se reconoce por el contorno, sin color. El color de la facción va solo en paneles pintados y gastados (10 a 15 % del casco) y en los motores; el emblema sigue igual.

| Raza | Contorno | Material | Detalles | Luces y motores |
|---|---|---|---|---|
| **Terranos** | Cuña blindada de proa chata, con toberas enormes | Placas grises facetadas | Franjas en diagonal, lanzamisiles, torretas, canales oscuros con maquinaria | Ventanas cálidas; toberas redondas |
| **Krath** | Escarabajo: guadañas hacia delante y mandíbulas | Caparazón pardo y hueso, pulido | Placas encimadas, membranas, púas | Racimos de ojos ámbar; toberas como poros |
| **Veyl** | Cristales sueltos y paralelos, con huecos | Cuarzo ahumado | Facetas, filamentos de plata | Luz blanca por dentro; sin ventanas ni toberas |
| **Dromar** | Ladrillo ancho con proa de pala | Hierro fundido y polvo de roca | Módulos de carga, grúas, remaches | Reflectores; motores cuadrados |
| **Syndar** | Tridente de agujas con grandes vacíos | Titanio cepillado y cerámica negra | Juntas finísimas, sin tornillos | Una línea fría; motores de ranura |
| **Oolu** | Alas curvas que se funden con el casco; solo un eco de mantarraya | Cerámica verde mar y paneles de nácar | Juntas curvas, cúpulas de vidrio, costillas de plata. Naves construidas: sin ojos, piel ni tentáculos | Galerías aguamarina en hilera; propulsores redondos con aro |

Dentro de cada raza: la **nodriza** fija los rasgos; el **crucero** los repite más largo; la **escolta** guarda dos o tres, en piezas grandes.

## Los siete tipos
| Raza | Crucero | Escolta | Dron | Minera | Carguero | Constructora |
|---|---|---|---|---|---|---|
| **Terranos** | Acorazado con tres torretas en línea | Cuña corta con dos torretas | Hexágono con un sensor | Bodega abierta con dos taladros | Seis contenedores y cabina | Muelle en C con dos brazos |
| **Krath** | Reina con cuatro guadañas | Avispa | Larva redonda | Garras de cavar dentadas | Abdomen hinchado | Anillo de costillas con panal |
| **Veyl** | Cinco pares de cristales en flecha | Un cristal y dos menores | Estrella de ocho puntas | Tres prismas que enfocan | Geoda | Hexágono de cristales con núcleo |
| **Dromar** | Tres bloques con proa de ariete | Caja blindada | Cubo con cuatro motores | Rodillo de corte en la proa | Tren de cuatro contenedores | Fundición en U con puentes grúa |
| **Syndar** | Cinco agujas | Diapasón | Tres hojas | Garra de tres hojas | Espina con doce cápsulas | Telar en arco con placas |
| **Oolu** | Dos pares de alas y tres propulsores | Alas en media luna | Disco | Anillo extractor y brazos | Tanques esféricos | Ala volante con placas y grúas |

Las seis constructoras llevan placas hexagonales, las de la esfera: así se reconoce el oficio en cualquier raza.

## Estaciones y minas
18 estaciones (6 razas × 3 niveles) y 6 minas, armadas igual que las naves. Cada nivel conserva el anterior en el centro y le suma estructura.

| Raza | Nivel 1 | Nivel 2 | Nivel 3 | Mina |
|---|---|---|---|---|
| **Terranos** | Módulo con paneles solares | Rueda habitada | Anillo de vigas con seis muelles | Esfera con ocho espoletas |
| **Krath** | Capullo con garras | Cinco cámaras de panal | Corona de mandíbulas | Vaina con seis espinas |
| **Veyl** | Copo de cristal | Anillo de seis cristales | Sol de doce cristales | Estrella de ocho puntas |
| **Dromar** | Torre blindada | Cruz de bloques con grúas | Muralla cuadrada con torretas | Bloque con pistones |
| **Syndar** | Núcleo con tres hojas | Aro partido en tres | Segundo aro partido en seis | Hexágono con púas |
| **Oolu** | Cúpula con aletas | Rotor de paneles curvos | Anillo con seis cúpulas | Concha con doce púas |

Las estaciones miden lo mismo que su zona de golpe, 36, 56 y 84 píxeles (`Rules.STATION_SIZE`) y la mina, 21. Van centradas en su eje porque giran.

## Planetas habitados
El planeta dice **quién vive ahí** y **cuánta gente hay**. Cada raza tiene una superficie propia que crece en manchas sobre el mundo, y de noche brilla con su luz. El tipo de mundo sigue asomando debajo, y el aro conserva el color de la facción.

| Raza | Superficie | Luz de noche |
|---|---|---|
| **Terranos** | Ciudades redondas unidas por autopistas | Amarillo cálido |
| **Krath** | Colmenas con cráteres, túneles y panal | Ámbar |
| **Veyl** | Copos de cristal | Blanco violáceo |
| **Dromar** | Fortalezas de hierro y minas cuadradas a cielo abierto | Naranja de fundición |
| **Syndar** | Placas hexagonales y circuitos | Verde azulado frío |
| **Oolu** | Espirales de nácar y cúpulas; prefieren el agua | Aguamarina |

Los edificios tienen **relieve**: sobresalen del planeta, dan sombra y rompen la silueta en el borde. La capital crece en superficie y en altura. Es un efecto de dibujo: la zona de impacto sigue siendo la de `radius`, aunque las torres asomen hasta un 14 % por fuera del disco.

Seis imágenes de 512 px en `resources/cities/` (1,5 MB; color, más la altura en el alfa) dan todas las combinaciones de raza, mundo y población. Las mejoras se dibujan más suaves sobre la ciudad para no tapar a la raza.

Cuánto cubre la ciudad es la raíz de población / `Rules.MAX_POPULATION`: así se notan las colonias chicas.

### Nube de plaga
Nube en volumen (`plague.gdshader`): gira, se retuerce, brilla de noche y suelta jirones por fuera del disco. Crece con la raíz de la infección, así se nota desde el primer impacto. Un planeta sano no la dibuja. Es solo dibujo: asoma hasta 0,4 radios y no cambia la zona de impacto.

### Escudo planetario
Cada nivel de Defensa es un emisor en órbita, adentro de la burbuja, que apunta hacia afuera y sostiene su parte del campo. Encendidos hay tantos como escudos quedan; los demás van grises. Con cero escudos no hay burbuja, pero los emisores se ven.

- El último encendido se apaga y parpadea a medida que se gasta su capa. Un invitado en red lo ve entero hasta que cae, porque ese dato no viaja.
- Hay tantos emisores como el mayor entre el nivel de Defensa y los escudos: un bombardeo puede bajar la Defensa con los escudos todavía puestos.
- Es solo dibujo: los emisores no se pueden destruir por separado.

## Cargueros que atracan
- Con estación, atraca de proa en un muelle libre, nunca sobre el planeta. Queda unido por un brazo y gira con ella los 3 s de la parada; después se aleja derecho y da la vuelta. Sin estación, todo sigue igual.
- Los transbordadores (`_draw_traffic`) van a la estación y vuelven cada 13 a 17 s, doce como mucho según el desarrollo. Sin estación no hay ninguno.
- Las naves del puerto (`_draw_port`, dos por nivel) también usan la estación y ese dibujo, con motores celestes. Todo esto es solo dibujo. Las mineras siguen descargando en el planeta.
- La estación se corre hacia afuera, a `Rules.DOME` = 1,62 radios, para no pisar el escudo nuevo. Es su posición real: también dispara y recibe golpes desde ahí.
- La estación gira a 0,25 rad/s (antes 0,12) para que el enganche se note.
- No cambia el pago por entrega ni la parada. El viaje se alarga o acorta apenas, porque el punto de llegada se corre.

## Misiles en enjambre
El torpedo pasó a llamarse **Misiles** y cada disparo es una salva de doce que se abre en abanico, serpentea, deja humo y pega uno tras otro.

- Es dibujo (`WorldView._draw_swarm`, estallidos en `Fx`): la simulación sigue con un solo disparo recto, así que no cambian daño, precio, alcance, velocidad ni red. No persiguen al blanco. Por dentro se sigue llamando `TORPEDO`.
- El sonido es el del torpedo.
- 30 salvas a la vez (360 misiles): 7,6 ms de procesador y 3,8 ms de GPU en el equipo de desarrollo.

## Cómo se hizo una nave
Pintura con relieve: una imagen cenital y su mapa de alturas arman una malla liviana. Es fotorrealista desde arriba, que es como se juega. De costado se estira, pero la cámara es cenital y la nave se inclina como mucho 43°.

1. Lámina de varias naves y su mapa de alturas, con el generador de imágenes de ChatGPT. Fondo liso, facción en magenta, luz pareja. Las indicaciones no nombran películas, series ni juegos.
2. Se recorta cada nave, se separa la pintura de la facción y se sacan relieve y luces.
3. En Blender, malla de 1.000 a 8.000 triángulos. En el juego va como `.res`, con las toberas como dato de la malla (`jets`).

Las láminas y las herramientas están solo en el equipo del autor, en `build/naves_prueba/` (fuera de git); `pasar.py` y `pasar.gd` las convierten a `resources/`.

Siguen con el arte anterior el sol, la esfera, los asteroides y las ilustraciones de flota.
