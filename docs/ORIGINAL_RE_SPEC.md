# Especificación del original: *Warpath* (1994)

Referencia de **reglas**, no de código. Todo se obtuvo por análisis estático; el ejecutable nunca se ejecutó.

- Fuentes: `../cd/WARPATH.EXE` (332.864 B, sha256 `0d837cde…9fce74`) y `../cd/WARPATH.HLP` (241.659 B, sha256 `a76b49ad…5d4870`).
- Formato: NE Win16, C de Microsoft, coma flotante `win87em`. Se descompiló con Ghidra 12.2 (683 funciones, 3 fallidas).
- Notación: `1000:`, `1008:` y `1010:` son los segmentos de código 1–3; `1028:` es el de datos (offset de archivo = `0x2e090` + offset).
- Etiquetas: `[CONFIRMADO]` evidencia directa · `[INFERIDO]` deducción razonada · `[DESCONOCIDO]` sin evidencia suficiente.
- Fuera de alcance por decisión: registro, activación y límites shareware. No se analizaron.

## 0. Inventario
944 archivos, 53 MB. Es una instalación de Windows 3.x (WINDOWS, SB16, controladores, Apps). `WARPATH/` está vacío; el juego está en `cd/` (37 archivos): EXE, HLP, 28 WAV de 8 bits a 11/22 kHz, `MYIPX.DLL` (red), instalador y textos. `Warpath (1994).ba1` lanza *Loom* en ScummVM y no pertenece al juego. No hay partidas guardadas ni `Warpath.ini`.

## 1. Tablas en memoria
| Entidad | Cantidad | Tamaño | Base | Evidencia |
|---|---|---|---|---|
| Naves y drones | 32 (0–3 capitanes, 4–31 drones) | 0x84 | `0x8f50` | bucles `<0x20`, `<4` en `1000:7c84` |
| Capitanes | 4 | 0x166 | `0x6958` | `1008:419e` |
| Planetas | 64 | 0x123 | `0x208a` | bucle `<0x40` en `1008:3102` |
| Proyectiles | 50 (cola circular) | 0x1e | `0xaaba` | `1000:7fa2` |
| Ítems de tienda | 15 | 0x256 | `1028:127e` | `1008:101e` |

Todo `[CONFIRMADO]`.

## 2. Espacio
- `[CONFIRMADO]` Mundo de 65.536 × 65.536 unidades con coordenadas de 16 bits con signo: es **toroidal**.
- `[CONFIRMADO]` 8 × 8 sectores de 8.192 unidades (`1000:b1ba`) y 4 cuadrantes según el signo de x e y (`1000:b24c`).
- `[CONFIRMADO]` Cruzar de cuadrante inflige 8.001 de daño antes de escudos. Un disruptor activo lo reduce a la mitad por capa (`1000:bd12`).
- `[CONFIRMADO]` La barrera daña solo al jugador local en multijugador y en modo difícil; en solitario normal la condición no se cumple (`1000:bd12`: `MultiPlayer != 0 || MakeItHard != 0`). La ayuda la describe como dañina siempre: **discrepancia**.
- `[CONFIRMADO]` Pantalla: 1 píxel ≈ 32 unidades (`>> 5` en `1000:9b22`).

## 3. Vuelo
- `[CONFIRMADO]` **Sin inercia**: `pos = origen + dt_ms·vel·10·dir/10000`, con `dir` unitario × 256 (`1000:bd12`; constante 256.0 en `1028:563a`). Resulta **256 unidades/s por punto de velocidad**.
- `[CONFIRMADO]` Velocidad entera 0–10. Al recibir rumbo estando detenida arranca en 3. Existen acelerar, frenar, parar e invertir (`1000:81d0`, casos 9 y 0x10–0x13).
- `[CONFIRMADO]` Velocidad libre = 3 + módulos de energía, con tope 5 si hay escudos activos (`1008:3f10`).
- `[CONFIRMADO]` Por encima de la libre gasta 13 de energía/s por punto de exceso; con menos de 1.000 de energía baja un punto por segundo (`1010:5b46`).
- `[CONFIRMADO]` Con menos de 100 de energía la aceleración queda limitada a la velocidad libre (`1000:81d0`).
- `[CONFIRMADO]` No hay aceleración, fricción ni velocidad de giro que recuperar: el modelo no las tiene.
- `[CONFIRMADO]` Órbita: se entra al coincidir con el planeta de destino, dentro de su radio (`1000:bd12`). Radio dibujado 7–10 px (`1008:3102`).
- Discrepancia: la ayuda afirma que a velocidad 10 se es algo más rápido que un torpedo; el código da 2.560 frente a 4.608 unidades/s. Se toma el código.

## 4. Energía, carga y escudos
| Regla | Valor | Evidencia |
|---|---|---|
| Energía máxima (casco) | (módulos energía + 1)·1000 − 1 | `1008:3ed4` |
| Carga máxima (armas/sigilo) | (módulos carga + 1)·1000 − 1 | `1008:3e98` |
| Bodega máxima (t) | (módulos carga útil + 1)·1000 − 1 | `1008:3e4c` |
| Recarga de energía detenido u orbitando | (módulos energía + 1)·5 /s | `1010:5b46` |
| Recarga de carga | 41 /s (sin sigilo ni disruptor) | `1010:5b46` |
| Sigilo | −66 /s; se corta por debajo de 660 | `1010:5b46` |
| Disruptor sónico | −264 /s; se corta por debajo de 660 | `1010:5b46` |
| Disparo de cualquier arma | −166; requiere 167 | `1008:6b36` |
| Láser en vuelo | −10 por paso; se corta por debajo de 100 | `1000:bd12` |
| Salto Trans-Warp | −543 | `1008:6a98` |

Todo `[CONFIRMADO]`.
- `[CONFIRMADO]` Daño a nave: se ignora si es < 20. Con *n* capas efectivas el casco recibe `daño >> n`. La capa exterior acumula el daño íntegro sobre un depósito de 8.000 que se regenera a 133/s; al agotarse se pierde una capa y el depósito se rellena (`1000:786a`, `1010:5b46`).
- `[CONFIRMADO]` Escudos anulados con sigilo activo o en transición y mientras se mina (`1000:89f2`). El disruptor divide por 2 (entero) las capas de todos en el sector, y se acumula (`1000:73b4`).
- `[CONFIRMADO]` Sigilo: transición de unos 2 s (`fps·2`, `1008:5e0a`). Rayo esterilizador: unos 8 s (`fps·8`, `1008:601e`).
- `[CONFIRMADO]` Un impacto > 500 al casco puede destruir un módulo de carga útil, energía o carga: 3 de 16 casos (`1000:786a`).
- `[CONFIRMADO]` Energía ≤ 0: nave destruida. Reaparece en su planeta base si quedan naves (5 de reserva al empezar). Normal: pierde bodega y parte del inventario, conserva sigilo, disruptor, rayo, Trans-Warp y guía. Difícil: pierde todo el inventario. Siempre recibe al menos 1 escudo (`1000:8d38`, `1008:3d40`, `1008:419e`).
- `[INFERIDO]` «Parte del inventario» = la mitad: es un desplazamiento a la derecha cuyo contador no se verificó.

## 5. Armas
Onda: `daño = potencia / max(1, d² / 32768)`; cero si |dx| o |dy| ≥ 1.000 (`1000:7452`, desplazamiento 0xf en `1000:74dd`). Daño pleno hasta unas 181 unidades.

| Arma | Potencia | Velocidad (u/s) | Munición | Particularidad |
|---|---|---|---|---|
| Láser | 500 (nave) / 2.000 (planeta) | 9.216 | no | gasta carga al volar |
| Torpedo | 1.000 | 4.608 | sí | |
| Mina | 2.000 | 4.608 | sí | se arma al llegar; radio 5; vence a los ~120 s |
| Plasma | 4.000 | 4.608 | sí | |
| Neutrones | 32.000 | 4.608 | sí | planetaria |
| Plaga | 3.000 | 1.152 | sí | no daña naves; suma infección al planeta |

`[CONFIRMADO]` potencias en `1000:7fa2`; velocidades por constante 4608.0 (`1028:5632`), láser ×2 y plaga ÷4 (`1000:83e7`, `1000:8578`); vencimiento de mina en `1000:bd12`.
- `[INFERIDO]` El radio 5 de la mina está en la escala de pantalla (≈160 unidades).
- `[CONFIRMADO]` Los proyectiles viajan **a un punto** y estallan allí; no colisionan por el camino.
- `[CONFIRMADO]` No hay cadencia propia: la limita el gasto de carga.
- `[CONFIRMADO]` Recompensas: capitán enemigo 500.000 + azar·32 (hasta ≈1.548.000); dron 7.000 + |afinidad del planeta|/2 (`1000:722a`).

## 6. Tienda
| # | Ítem | Precio | Tope a bordo | Tope de stock | Desarrollo mínimo | Ritmo |
|---|---|---|---|---|---|---|
| 0 | Torpedo | 110 | 1000 | 10000 | 600 | 56888 |
| 1 | Mina | 230 | 1000 | 1000 | 1500 | 19200 |
| 2 | Plasma | 1.000 | 100 | 250 | 7500 | 4977 |
| 3 | Bomba de neutrones | 100.000 | 25 | 10 | 29000 | 497 |
| 4 | Bomba de plaga | 200.000 | 25 | 5 | 29000 | 497 |
| 5 | Capa de escudo | 25.000 | 5 | 100 | 3000 | 2844 |
| 6 | Sigilo | 53.000 | 1 | 5 | 15000 | 284 |
| 7 | Disruptor sónico | 147.000 | 1 | 10 | 15000 | 284 |
| 8 | Rayo antiplaga | 27.000 | 10 | 10 | 15000 | 284 |
| 9 | Trans-Warp | 1.500.000 | 1 | 2 | 15000 | 71 |
| 10 | Módulo de bodega | 22.350 | 5 | 10 | 750 | 2133 |
| 11 | Módulo de energía | 37.500 | 5 | 10 | 600 | 2133 |
| 12 | Módulo de carga | 12.500 | 5 | 10 | 600 | 2133 |
| 13 | Guía planetaria | 25.000 | 1 | 100 | 6000 | 711 |
| 14 | Casco de reserva | 3.000.000 | 99 | 2 | 15000 | 71 |

`[CONFIRMADO]` campos en `1028:12c2/12c6/12ca/12ce/12d2` + 0x256·n. Precio fijo (`1008:0ff2`).
- `[CONFIRMADO]` Reposición cada 10 s, en 1/256 de unidad: `ritmo·(desarrollo + recursos/4)/100 · fabricación% / 30000`, si `desarrollo ≥ mínimo` y hay hueco (`1008:101e`).

## 7. Planetas y economía
Escala de inversión, desarrollo y plaga: 0–30.000. Categorías: 0 minería, 1 educación, 2 puerto, 3 fabricación, 4 agricultura, 5 defensa. `[CONFIRMADO]` por uso: 2 en `1000:bac6`, 3 en `1008:101e`, 4 en `1000:ba60`, 5 y 0 en `1010:5df8`; `[INFERIDO]` 1 = educación, por descarte.
- `[CONFIRMADO]` Desarrollo = media de las seis (`1010:5a96`).
- `[CONFIRMADO]` Afinidad = afinidad propia + afinidad del imperio/4; ambas entre ±20.000. ≥ 5.000 Verde, ≤ −5.000 Rojo, resto indeciso (`1000:6bec`, `1000:6d2c`).
- `[CONFIRMADO]` Todo cambio de afinidad propia suma ¼ al imperio (`1000:6d2c`).

**Cada 10 s por planeta habitado** (`1010:5df8`), `[CONFIRMADO]`:
1. Auxilio activo: la afinidad se acerca al bando contrario en 50 por turno.
2. Escudos planetarios: objetivo = defensa% / 20; sube una capa por turno gastando 10 del stock de escudos.
3. Recursos: baja `(población − desarrollo/4)/1024` si es positivo; sube `minería/8192`.
4. Sin recursos: la población cae 1/128 y pide auxilio. Con recursos y bajo el máximo (`agricultura%·1000`), crece 1/128.
5. Colonos disponibles: `+= afinidad/512`, tope ± min(500, población/8).
6. Plaga: crece 1/64, y la población pierde plaga/64.
7. Tesoro del imperio: `+= población/64`. Reposición de tienda.

**Otras reglas** `[CONFIRMADO]`:
- Venta de mineral: precio por 100 t = `max(1, (32767 − recursos)/10)`, limitado por el tesoro del imperio; cada venta calma el auxilio con ±100 de afinidad (`1008:23ea`, `1008:25a4`).
- Minería: solo deshabitados, ~999 t/s, tope 999 t por pasada (`1008:2194`, `1008:2104`).
- Inversión: 1 crédito = 1 punto; afinidad += importe/10 hacia el inversor; el 90 % va al tesoro del imperio. Bloqueada con préstamos (`1010:49d0`).
- Colonizar: deshabitado o del propio imperio; el planeta pasa a tu imperio con afinidad ±5.000 si estaba vacío (`1008:1d58`, `1008:1c46`). La ayuda fija un mínimo de 200 colonos. La población máxima es 100.000 (`1010:5958`).
- Subir colonos: automático al orbitar, hasta 1.999 (`1008:1ede`).
- Reabastecer: en planetas de tu bando, energía hasta `puerto·5999/30000` y carga completa (`1000:bb2a`, `1000:bac6`).
- Contagio al orbitar: la nave toma ¼ de la diferencia y el planeta ½ (`1008:1ede`).
- Rayo antiplaga: divide la plaga por 2 cada segundo en el sector y suma 500 de afinidad (`1010:62e6`).
- Impuestos cada 60 s: `(Σ población + Σ desarrollo/4)` del bando, repartido entre sus capitanes (`1010:62e6`, `1010:6252`). `[INFERIDO]` el reparto equitativo.
- Crédito máximo 99.999.999… (`0x5f5e100` = 100.000.000, `1010:62e6`).

**Bombardeo** (`1000:7526`) `[CONFIRMADO]`: el escudo aplica `daño >> capas`; cada capa aguanta 20.000 acumulados, que disipan 333/s. Lo que pasa resta `daño/10` de población y `daño` a **cada** categoría. La afinidad se aleja del atacante en el daño bruto. Población 0 → deshabitado: se vacían imperio, inversión, escudos y plaga, y los recursos suben en el valor del desarrollo (`1010:5958`, `1010:57de`). La población < 4.000 dispara auxilio.

**Respuesta planetaria** (`1010:280a`, tabla `1028:3f72`) `[CONFIRMADO]`: un planeta hostil visto antes actúa cada 8.000 ms; el daño recibido acorta ese intervalo hasta 250 ms y se recupera 100 ms/s. Sorteo de 20: láser 5, torpedo 4, mina 3, plasma 3, neutrones 1, dron 4. Las armas salvo láser y torpedo gastan stock.

**Drones** (`1010:2532`, `1010:2232`) `[CONFIRMADO]`: energía = desarrollo entre 500 y 2.000; deciden cada 0,5–4 s; si el objetivo está a menos de 10.000: 3/8 persiguen a velocidad 2, 5/8 lanzan torpedo con adelanto dentro del sector.

## 8. Galaxia
- `[CONFIRMADO]` 64 planetas, 16 por cuadrante; coordenada dentro del sector entre 1.000 y 7.000 (`1000:6ab8`, `1008:3102`).
- `[CONFIRMADO]` 0–3 son las bases, una por cuadrante: recursos 10.000, población 3.000, seis categorías a 30.000, afinidad ±20.000 y tesoro 100.000 (`1008:352c`).
- `[CONFIRMADO]` 4–31 habitados por imperios que no juegan: población 1.000–2.999, categorías 0–7.499, afinidad 0. 32–63 deshabitados (`1008:37dc`).
- `[CONFIRMADO]` Recursos iniciales al azar 0–32.767. Semilla aleatoria por partida (`1008:42de`).
- `[CONFIRMADO]` El jugador empieza con 20.000 créditos, 1 escudo y 5 naves de reserva (`1008:419e`).

## 9. IA rival (`1010:14ca`) `[CONFIRMADO]`
Estados: 0 pausa → 1 espera → 2 elegir meta → 3 elegir destino → 4 viajar (≤ 60 s) → 5 llegar → 6 minar / 7 vender / 8 comprar / 9 combatir.
Metas: 0 minar, 1 vender, 2 comprar, 4 pelear, 5 reabastecer, 6 invertir, 7 colonizar.
- Viaja a su velocidad libre. Destino: el más cercano que cumple la condición; si no, el mejor valorado (`1010:0818`, `1010:0440`).
- Huye a reabastecer si energía < `max(666, máx/3) >> (escudos/2)` (`1010:125c`).
- Contraataca si acumuló > 100 de daño, tiene > 2 escudos y energía suficiente; dura 60–75 s (`1010:14ca`).
- En combate y mismo sector, por paso y sobre 64: mina 1, torpedo 3, láser 6, con adelanto. Fuera de sector se acerca a ±1.200–2.224 (`1010:14ca`).
- Invierte 1/10 de sus créditos si supera 100.000, en este orden: puerto, defensa, educación, fabricación, minería, agricultura (`1010:0c18`, `1010:0b42`).
- Compra equilibrando escudos con módulos de energía, luego bodega y carga, luego munición (`1010:0e14`).
- Coloniza con 1.000 colonos planetas con recursos < 2.000 (`1010:0d5a`).
- Difícil: sin pausa entre decisiones (normal 1–4 s).
- `[CONFIRMADO]` La IA usa la misma lógica para los tres rivales. **No hay personalidades** en las decisiones.

## 10. Fin de partida (`1010:62e6`) `[CONFIRMADO]`
Se evalúa cada 10 s: un bando pierde si se queda sin capitanes o sin planetas afines. Con límite de tiempo gana la mayor puntuación: `Σ población + Σ desarrollo/4 + 2.000 por planeta afín`.

## 11. Lagunas
- `[DESCONOCIDO]` Valores exactos de préstamos en código (la ayuda dice pasos de 100.000 sin interés).
- `[DESCONOCIDO]` Guardado de partida: no hay evidencia de que exista. Falta rastrear las llamadas de archivo.
- `[DESCONOCIDO]` Distancia exacta de órbita (`1000:6ece`): depende de una conversión de pantalla no verificada.
- `[DESCONOCIDO]` Protocolo de red: no se analizó; el remake es de un jugador.
