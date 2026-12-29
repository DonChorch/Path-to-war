# Plan: salas (lobbys)

Plan del 2026-12-26 sobre la versión 1.7.2. **Alternativa B aprobada por el dueño.** **Etapas 0 a 3 hechas el 2026-12-26 para la 1.8.0.** Falta probar entre dos casas antes de publicar. Lo que cambió respecto del plan está en §9.

**En una frase:** cambiar la invitación larga por un código de 8 letras y, después, sumar una lista de salas públicas donde el anfitrión acepta a cada persona. Toda sala nace privada.

## 1. Qué hay hoy

| Tema | Cómo funciona | Dónde |
|---|---|---|
| Crear | Por internet (Epic P2P) o por dirección (ENet cifrado, UDP 24680). El anfitrión simula todo. | `Net.host_epic`, `Net.host` |
| Entrar | Pegando una invitación `PLANETBREAKERS:…`. Por Epic lleva identificador del anfitrión, secreto y canal; por dirección, dirección, secreto y certificado. | `Net.invite`, `read_invite` |
| Control de entrada | El anfitrión revisa versión, secreto y lugar. Quien no se presenta en 6 s queda fuera. | `Net._hello`, `_on_peer_connected` |
| Sala | Hasta 6 personas. Cada una elige raza y marca «listo»; si cambia la partida, se desmarcan todas. | `_pick`, `_mark`, `_share_lobby` |
| Opciones | Modo, rivales de la IA, dificultad, duración y mapa. Solo las cambia el anfitrión. | `Net.options` |
| Expulsar | Saca a la persona y cambia el secreto: la invitación vieja deja de servir. | `Net.kick` |
| Reconexión | Durante la partida la IA toma la nave. Se vuelve al mismo puesto con la ficha secreta del equipo. | `_hello`, `_hand_to_ai` |
| Fin de partida | Se vuelve a la misma sala. Si se va el anfitrión, termina para todos. | `Net.reopen` |

Lo que falta: no hay código corto, ni lista de salas, ni forma de aceptar a alguien antes de que entre. El complemento de Epic ya trae las salas (`heos/hlobbies.gd`, versión 3.1.0), pero el juego no las usa.

## 2. Qué permite Epic

Fuentes al final. «Complemento» es el código que ya está en `addons/`.

| Tema | Respuesta | Fuente |
|---|---|---|
| Costo | Gratis, sin cargo por alojamiento ni límite de jugadores. No obliga a publicar en su tienda. | [1] [2] |
| Cuenta | Exige un jugador identificado con Connect. La sesión anónima actual es de ese tipo. | [3] |
| Crear y buscar | Sí. Se busca por sala, por jugador o por datos. Una sala nueva tarda hasta 3 s en aparecer. | [4] |
| Tipos de sala | Pública: cualquiera la encuentra. Por presencia: no se busca, entra quien sepa su identificador. Solo invitación: no se busca. | [4] [5] |
| Código corto | No hay uno propio. Se puede **elegir el identificador de la sala** y permitir entrar con él (`LobbyId`, `bEnableJoinById`). | [6] [7] |
| Invitaciones | Sí, hacia un identificador de jugador ya conocido. No sirven para un amigo del que no sabemos nada. | [4] |
| Expulsar | Sí. Se puede pedir invitación para volver, pero solo reconoce el identificador anónimo, que se puede renovar. | [6], `tests/epic_play.gd` |
| Cambio de anfitrión | Epic pasa la **sala** a otro, no la partida. Se puede desactivar. | [6] [8] |
| Límites | 64 personas y 64 datos por sala, textos de 1000 letras, 200 resultados por búsqueda. | [4] |
| Ritmo por usuario | 30 por minuto para crear, entrar o buscar; 100 por minuto para actualizar datos. | [4] |
| Ocultar direcciones | «Forzar relé» (`ForceRelays`) oculta la IP entre jugadores y suma demora. | [9] |

**Dato clave de seguridad:** los datos públicos de una sala pública los ve cualquiera, esté o no adentro. Los datos de un *miembro* solo se ven desde adentro [4]. Epic avisa que una sala pública puede exponer IP e identificadores de jugadores [5].

### Permiso en el portal
La función se llama **Lobbies** y va en la política del cliente [10] [11]. Depende de qué política tenga hoy el juego, dato que no miré porque es tu cuenta:

- **GameClient:** ya viene activada. No hay que hacer nada.
- **Peer2Peer:** la documentación no dice si la incluye. Las políticas prearmadas no se editan; si falta, hay que crear una propia.
- **Propia (custom):** se activa el interruptor *Lobbies*. Acciones: `connect` y `readLobby` para el código; `findLobbies` solo para la lista pública.

**Comprobado en la etapa 0:** la política actual ya permite crear, buscar, entrar y guardar datos. No hay que tocar el portal.

**Cuidado:** esa página no lista ningún permiso para P2P. Si hubiera que cambiar de política, se prueba primero con un cliente aparte, para no cortarles la conexión a quienes ya juegan.

### Sin confirmar
Los miembros de una sala pública: [4] dice que no se ven al buscar, [5] que pueden quedar expuestos. En la prueba, la búsqueda mostró uno: el anfitrión. Se planea para el peor caso.

El nombre de piloto que mandamos a Epic no les llega a otros jugadores anónimos, según el complemento (`hlobbymember.gd`); no se probó.

## 3. Alternativas

| | A. Código corto | B. Código + lista pública | C. Emparejamiento |
|---|---|---|---|
| **Qué ve el jugador** | `K7QM-4XWP` en vez del texto largo | Lo de A, más una lista de salas abiertas y «Pedir entrar» | Un botón «Buscar partida» |
| **Archivos** | `epic.gd`, `net.gd`, `lobby.gd`, pruebas y guías | Los mismos, más mensajes de red y un ícono | Los de B, más cola, espera y criterios |
| **Riesgos** | Adivinar el código (§6) | Desconocidos, nombres ofensivos, salas fantasma | Los de B sin que nadie elija. Con pocos jugadores, la espera no termina |
| **Queda afuera** | Conocer gente nueva | Amigos, chat, rangos | — |
| **Tamaño** | Chico | Mediano | Grande |

**Recomendada: B, por etapas y empezando por A.** El código resuelve lo que más molesta y no abre la puerta a nadie nuevo. La lista llega después, apagada salvo que el anfitrión la elija, y con permiso para cada entrada. Si A alcanza, se para ahí y no se pierde nada.

C no conviene: necesita mucha gente conectada a la vez.

## 4. Cómo sería (B)

### Entrada

```
┌─ Multijugador ───────────────────────────┐
│ Piloto        [ Ana            ]         │
│ [ Crear sala ]   [ Red local ]           │
│ Código        [ ____-____ ]  [ Unirse ]  │
│                                          │
│ Salas abiertas                     [ ↻ ] │   ← etapa 3
│ (retrato) Cometa Rojo  ◎36  ◷20  2/6  ➜  │
│ (retrato) Lanza Azul   ◎64  ◷40  5/6  ➜  │
└──────────────────────────────────────────┘
```

- El campo acepta el código **o** la invitación larga: las salas por dirección siguen igual.
- La lista se carga al abrir la pantalla y con ↻, que espera 5 s entre usos. No se actualiza sola.
- Cada ícono tiene texto emergente: «Mapa: 36 mundos», «Duración: 20 minutos», «Personas: 2 de 6».
- Todo se maneja con teclado; la sala llena se marca con «6/6» y el botón apagado, no solo con color.

### Sala

- Arriba, para el anfitrión: `K7QM-4XWP` y **Copiar**. Reemplaza a «Copiar invitación» en salas por internet.
- Selector **Privada / Pública** (etapa 3). Texto emergente de Pública: «Cualquiera la ve en la lista. Tú aceptas a cada persona».
- Siempre empieza en Privada; no recuerda la elección anterior.
- Pedido de entrada: `Beto quiere entrar  [✓] [✕]`, con el sonido de aviso que ya existe.
- Quien espera ve «Esperando al anfitrión…» y **Cancelar**.

### Por dentro
La sala de Epic sirve solo como **buzón**: guarda la invitación que el juego ya sabe leer. La sala real sigue siendo la de `Net`, sin duplicar listas de personas.

1. El anfitrión llama a `Net.host_epic` como hoy. Luego crea la sala de Epic con el código como identificador, solo invitación, entrada por identificador activada y cambio de anfitrión desactivado.
2. Guarda `Net.link.invite("")` como dato **de miembro**, nunca como dato de la sala.
3. El invitado entra con el código, lee la invitación, comprueba que el identificador del anfitrión sea el del dueño de la sala, **sale del buzón** y llama a `Net.join_epic`, que valida como siempre.
4. La invitación leída queda en `Settings.last_invite`. Así volver a una partida empezada funciona igual que hoy.

Detalles que ya se sabe que hacen falta:
- `HLobbies` se suma a `Epic.NODES`, después de `HAuth`.
- `create_lobby_async` con un `Dictionary` no acepta identificador propio: hay que pasarle un `EOS.Lobby.CreateLobbyOptions` y agregar los datos después con `update_async`.
- Epic pide no mezclar salas con identificador propio y automático [7]: las públicas también usan uno propio.
- El buzón admite 16 personas. El anfitrión saca a quien se quede más de 10 s, para que nadie lo llene.

### Datos de una sala pública

| Dato | Valor | Para qué |
|---|---|---|
| Grupo (`bucket`) | `ptw-` + `Net.VERSION` | Solo se listan salas compatibles |
| `NAME` | Número de 0 a 255 | Nombre armado con dos listas de 16 palabras propias |
| `RACE` | Índice | Retrato del anfitrión |
| `MAP`, `MINUTES`, `MODE` | Los de `Net.options` | Mostrar la partida |
| `HUMANS` | 1 a 6 | Lugares |
| `PLATFORM` | 0 PC, 1 móvil | Tipo de equipo del anfitrión |
| `CROSS` | 0 o 1 | Juego cruzado: con 0 solo entra el mismo tipo de equipo |

Una sala privada publica solo la versión, visible para quien ya tiene el código. Los datos se mandan juntos y solo si cambiaron, para no pasar el límite por minuto. Quien los recibe revisa tipo y rango; una fila rara no se muestra.

### Estados y errores

| Situación | Qué se ve | Qué pasa |
|---|---|---|
| Código mal escrito | «Revisa el código: son 8 letras o números.» | No se consulta a Epic |
| No existe o la sala cerró | «No hay ninguna sala con ese código.» | Vuelve a la entrada |
| Sala llena | «La sala está llena.» | Ya existe en `_hello` |
| Versión distinta | «Tu versión del juego no coincide con la del anfitrión.» | Se avisa antes de conectar; `_hello` lo repite |
| Partida empezada | «La partida ya empezó.» | Ya existe. La sala pública sale de la lista al despegar y vuelve al terminar |
| Rechazo o 60 s sin respuesta | «El anfitrión no aceptó la entrada.» | Mismo texto en los dos casos |
| Anfitrión caído en la sala | «Se cortó la conexión con el anfitrión.» | Ya existe. La partida no pasa a otra persona: corre en el PC del anfitrión |
| Sala fantasma en la lista | «No se pudo conectar…» | Ya existe; vence a los 30 s |
| Sin internet o Epic caído | «No se pudo entrar a Epic… Revisa tu conexión.» | Ya existe. La red local sigue disponible |
| Falla solo el buzón | «Sin código por ahora.» | La sala queda abierta con la invitación larga |
| Sin salas públicas | «No hay salas abiertas. Crea una.» | — |

## 5. Etapas

Cada una se entrega sola y se puede parar después de cualquiera. En todas: `run_tests.ps1`, y `-Epic` para lo que toca a Epic.

### Etapa 0. Comprobar con Epic (no llega al jugador) — cerrada el 2026-12-26
Una prueba corta, en `tests/epic_lobby.gd` (`run_tests.ps1 -Epic`), con las claves actuales y dos identidades: crear sala con identificador propio, entrar con él, leer el dato de miembro y salir.

| Pregunta | Resultado |
|---|---|
| ¿Está activado el permiso? | Sí |
| ¿Sirve un identificador propio de 8 signos? | Sí |
| ¿Se entra con él a una sala de solo invitación? | Sí. Uno falso da `NotFound` |
| ¿La privada aparece al buscar por grupo o por anfitrión? | No. La pública de control sí aparece |
| ¿Se encuentra buscando por su identificador exacto? | Sí, como se esperaba: es el código |
| ¿El invitado lee el dato de miembro? | Sí, en 0,1 s, con la condición de abajo |
| ¿Cuánto vive la sala si el anfitrión se cae? | 12 s |

**Condición encontrada:** el dato de miembro solo llega si en el mismo envío va también un dato de la sala. Sin él, Epic responde que salió bien y el dato se pierde. Alcanza con mandar siempre la versión.

### Etapa 1. Código corto (alternativa A)
- `epic.gd`: abrir, cerrar y leer el buzón. `net.gd`: generar el código y renovarlo al expulsar. `lobby.gd`: campo y botón.
- **Pruebas sin red** (`test_net.gd`): el código sale bien formado, acepta minúsculas, espacios y guion, y rechaza basura; una invitación cuyo anfitrión no es el dueño de la sala se rechaza.
- **Prueba real** (`epic_play.gd`): entrar con código y jugar; tras expulsar, el código viejo no sirve y el nuevo sí; con el buzón cerrado, la invitación larga sigue andando.
- No cambia mensajes de red: no sube `Net.VERSION`.

### Etapa 2. Permiso para entrar
- `net.gd`: lista de espera, aceptar, rechazar, y un mensaje «espera» para que el invitado no se rinda a los 30 s. **Sube `Net.VERSION`.**
- Quien espera no ocupa puesto y no recibe ningún dato de la sala. No se lo echa a los 6 s, sino a los 60. Máximo 3 en espera.
- Sirve también en salas privadas, como opción «Pedir permiso».
- **Pruebas** (`net_play.gd`, un cliente más): en espera no puede marcar listo, elegir raza ni mandar órdenes; rechazado, sale con motivo; aceptado, entra; quien vuelve a su partida no pide permiso; al despegar, los que esperan quedan fuera.

### Etapa 3. Lista pública
- `epic.gd`: publicar y buscar. `lobby.gd`: lista y selector Privada / Pública. Relé forzado en los dos extremos.
- Pasar de privada a pública, o al revés, abre un buzón con identificador y secreto nuevos: el código privado nunca queda a la vista.
- **Pruebas sin red:** filas con datos faltantes, de otro tipo o fuera de rango no se muestran ni rompen la lista.
- **Prueba real:** la sala pública aparece, desaparece al despegar y vuelve al terminar; la privada no aparece nunca; nadie entra sin permiso; se juega con relé forzado y se mide la demora.
- Antes de publicarla: una partida con otra persona, en otra casa.

Cada etapa actualiza `MULTIPLAYER.md`, `NOVEDADES.md` y `PROJECT_STATE.md`. Publicar en `main` sigue necesitando tu permiso.

## 6. Seguridad

**Punto de partida:** las claves de Epic viajan dentro del juego. Hay que suponer que alguien puede hacer un programa propio que hable con Epic. Por eso nada depende de que el juego del otro se porte bien.

### Quién entra
- **Privada:** quien tenga el código. No aparece en búsquedas. Con «Pedir permiso», además, a quien aceptes.
- **Pública:** solo a quien aceptes, uno por uno. Conocer la sala no alcanza.
- **Código:** 8 signos al azar (`Crypto`) de un alfabeto de 30, sin 0/O, 1/I/L ni U: unas 656.000 millones de combinaciones. Con los límites de Epic, cien identidades probando contra diez salas abiertas tardarían en promedio más de diez años en acertar una.
- El código vale mientras dura la sala. Cambia al expulsar y al cambiar entre privada y pública.

### Qué se publica y qué nunca

| Se publica (solo salas públicas) | Nunca |
|---|---|
| Nombre de lista, raza, mapa, duración, modo, personas, tipo de equipo, juego cruzado y versión | Direcciones de red |
| Identificador anónimo del anfitrión: lo agrega Epic | Secreto, canal o invitación como dato público |
| | Ficha del jugador (`Settings.token`) |
| | Nombres de piloto, los de invitados incluidos |

- En salas públicas, quien entra al buzón puede leer la invitación. No alcanza para entrar: decide el anfitrión.
- El relé forzado oculta las direcciones entre desconocidos. Entre amigos, en sala privada, sigue la conexión directa, más rápida: ahí cada uno puede averiguar la dirección del otro, como hoy.
- El código, el secreto y la invitación no se escriben en registros.

### Expulsión
- **Privada:** código y secreto nuevos, como hoy con la invitación.
- **Pública:** además se recuerda su identificador hasta cerrar la sala y sus pedidos se rechazan solos. Puede volver con otra identidad, así que el control real es aceptar a mano.

### Nombres ofensivos
- El nombre de la sala no se escribe: sale de palabras nuestras y viaja como número. Un juego modificado no puede poner otra cosa.
- El nombre de piloto sí es libre. En la lista no se muestra; el anfitrión lo ve al recibir el pedido y puede rechazarlo.
- Quien entra puede ver un nombre feo del anfitrión y salir. No se planea un filtro de palabras: se esquiva fácil y castiga nombres normales.

### El anfitrión sigue mandando
- `_hello` conserva todos sus controles: versión, secreto, lugar y partida empezada. Epic solo ayuda a encontrarse.
- Los lugares y la versión del buzón son informativos; decide el anfitrión.
- Órdenes, mandos y datos de partida se validan igual que hoy.
- Un anfitrión con el juego modificado puede hacer trampa: es propio de este diseño, y pesa más entre desconocidos.

## 7. Qué queda afuera
Emparejamiento, lista de amigos, chat y voz, rangos, denuncias, lista de bloqueados permanente, espectadores, pasar la partida a otro anfitrión, código para salas por dirección y salas con contraseña (el código ya cumple ese papel).

## 8. Decisiones del dueño
1. **Alternativa:** B por etapas. Aprobada el 2026-12-26.
2. **Portal de Epic:** nada que hacer; el permiso ya está.
3. **Salas públicas:** pedidas por el dueño el 2026-12-26 («que haya un interface donde se listen las salas»).

## 9. Qué cambió al hacerlo
- **Sin «Pedir permiso» en salas privadas:** el código ya decide quién entra. En las públicas el permiso es obligatorio.
- **Código oculto en la sala pública:** no alcanza para entrar, así que mostrarlo confundía.
- **El permiso se prueba con Epic real** (`epic_play.gd`), no en `net_play.gd`: solo existe en salas públicas.
- **Juego cruzado y filtros (1.20.0, 2026-12-29):** el saludo lleva el tipo de equipo (`Net.mobile`) y el anfitrión decide con `Net._admits`. El tipo lo declara cada juego: uno modificado puede mentir, así que ordena la sala, no la protege. Se busca por nombre y equipo entre las salas ya recibidas, sin otra consulta; por eso se piden 200, el tope de Epic. El nombre sigue saliendo de nuestras palabras: nadie escribe texto libre en la lista.
- **Sin medir:** la demora con relé y que la sala vuelva a la lista al terminar una partida.

## Fuentes
Consultadas el 2026-12-26.

1. [Epic: licencias](https://onlineservices.epicgames.com/licensing)
2. [Epic: resumen de servicios](https://onlineservices.epicgames.com/llms.txt)
3. [Guía de salas: introducción](https://dev.epicgames.com/docs/epic-online-services/multiplayer/lobbies-and-sessions/lobby-interface/lobbies-guide/lobbies-guide-intro)
4. [Referencia de salas](https://dev.epicgames.com/docs/epic-online-services/multiplayer/lobbies-and-sessions/lobby-interface/lobby-interface-reference)
5. [Consideraciones de seguridad](https://dev.epicgames.com/docs/epic-online-services/multiplayer/lobbies-and-sessions/security-considerations)
6. [Guía de salas: crear y cerrar](https://dev.epicgames.com/docs/epic-online-services/multiplayer/lobbies-and-sessions/lobby-interface/lobbies-guide/create-and-destroy-lobbies)
7. [`EOS_Lobby_CreateLobbyOptions`](https://dev.epicgames.com/docs/api-ref/structs/eos-lobby-create-lobby-options)
8. [Salas y sesiones: introducción](https://dev.epicgames.com/docs/epic-online-services/multiplayer/lobbies-and-sessions/lobbies-and-sessions-introduction)
9. [`EOS_ERelayControl`](https://dev.epicgames.com/docs/api-ref/enums/eos-e-relay-control)
10. [Guía de salas: activarlas en el portal](https://dev.epicgames.com/docs/epic-online-services/multiplayer/lobbies-and-sessions/lobby-interface/lobbies-guide/setup-lobbies)
11. [Referencia de políticas de cliente](https://dev.epicgames.com/docs/epic-online-services/eos-fundamentals/client-and-client-policy/client-policy-reference)
12. [`EOS_Lobby_JoinLobbyById`](https://dev.epicgames.com/docs/api-ref/functions/eos-lobby-join-lobby-by-id)
13. [`EOS_LobbySearch_SetTargetUserId`](https://dev.epicgames.com/docs/api-ref/functions/eos-lobby-search-set-target-user-id)
