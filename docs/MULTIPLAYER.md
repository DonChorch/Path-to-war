# Jugar en red
Una persona es el anfitrión: la partida corre en su PC. Entran hasta seis personas; la IA puede ocupar los puestos libres.
Todos necesitan la **misma versión** de Planetbreakers.

## Por internet (Epic)
1. El anfitrión elige **Multijugador → Crear sala** y pulsa **Copiar código**.
2. Cada amigo lo pega en **Tengo un código** y pulsa **Unirse**. No hay que abrir puertos ni instalar nada.
3. Todos necesitan la carpeta completa del juego: el `.exe` y las `.dll` que lo acompañan.

Epic recibe el nombre de piloto y un identificador anónimo del equipo. No hace falta cuenta de Epic.

### Salas públicas
- La sala nace **Privada**. Arriba a la derecha, el anfitrión puede pasarla a **Pública**: aparece en *Salas abiertas* y cada persona espera a que la acepte. Un pedido sin respuesta vence al minuto.
- La lista muestra un nombre armado por el juego, si se creó en PC o en móvil, mapa, duración, modo y lugares. Nunca nombres de piloto.
- Arriba de la lista se busca por nombre de sala y se elige *PC y móvil*, *Solo PC* o *Solo móvil*.
- **Juego cruzado**, arriba en cualquier sala: apagado, solo entran jugadores con el mismo tipo de equipo que el anfitrión. Quien ya entró se queda.
- Al despegar, la sala sale de la lista; al volver de la partida, aparece otra vez.
- Todo pasa por los servidores de Epic para que nadie vea la dirección del otro. Puede sumar demora.

Si Epic no da un código, el botón dice **Copiar invitación**: es un texto largo que se pega en el mismo lugar.

## Anfitrión en red local o virtual
1. *Multijugador* > escribe tu nombre > *Sala en red local o virtual*.
2. Si Windows pregunta por el firewall, permite **redes privadas**. Las públicas solo si esa es tu red.
3. Revisa *Dirección para tus amigos* (tabla de abajo) y pulsa *Copiar invitación*. Envíala por un chat privado.
4. Elige modo, rivales de la IA, dificultad y duración. *Despegar*.

## Amigos
*Multijugador* > nombre > *Pegar* > *Unirse*. El nombre es el de tu piloto: se ve en la sala y sobre tu nave. En la sala elijan raza y pulsen *Estoy listo*; el anfitrión despega cuando todos lo marcaron. Si cambia la partida, hay que marcarlo otra vez.

## Cómo llegar al anfitrión
| Caso | Qué usar |
|---|---|
| Misma casa o wifi | La dirección `192.168.…` o `10.…` de la sala. |
| Por internet, sin tocar el router | Una red virtual gratuita (Tailscale, ZeroTier, Radmin VPN) en todos los equipos, y la dirección que le dé al anfitrión. |
| Por internet, directo | Abrir el puerto **UDP 24680** hacia el PC del anfitrión. El botón *Abrir el puerto en mi router (UPnP)* lo intenta; se cierra al salir de la sala. |

### Red virtual, paso a paso (Radmin VPN)
1. Todos instalan Radmin VPN desde su sitio oficial, `radmin-vpn.com`. Es gratis y no pide cuenta.
2. El anfitrión: *Red > Crear red*, con nombre y contraseña. Los amigos: *Red > Unirse a una red existente*.
3. El anfitrión crea la partida. La sala elige sola la dirección `26.…`; copia la invitación y envíala.
4. Todos ven los equipos de los demás dentro de esa red: compártanla solo con gente de confianza.

### Dos routers en cadena
Si el PC cuelga de un router propio conectado al del proveedor, hay que abrir UDP 24680 **en los dos**: el del proveedor hacia el router propio, y el propio hacia el PC. UPnP no alcanza. En la sala, *Mostrar mi IP pública y usarla* la escribe en la invitación (la consulta a `api.ipify.org`).

Si el proveedor comparte la dirección pública (CGNAT), abrir puertos no sirve: usen la red virtual.

Si un túnel o una redirección cambia el puerto, se escribe `dirección:puerto`.

## Seguridad
- En una sala privada solo entra quien tiene el código o la invitación. Cambian con cada sala: no los publiques.
- En una pública decide el anfitrión, persona por persona.
- *Expulsar* saca a alguien de la sala y anula el código o la invitación anterior. Con la partida empezada no entra nadie nuevo.
- Todo viaja cifrado (DTLS) y el juego de tus amigos comprueba que el anfitrión es quien creó la invitación.
- En salas privadas y de red local, los jugadores pueden averiguar la dirección del otro: es inevitable en una conexión directa.
- Mantén activado el firewall de Windows y permite solo el juego.

## Durante la partida
- *Todos contra todos* o *Cooperativo* (personas contra IA).
- Nadie puede pausar: Esc abre el menú y la nave sigue en juego.
- Si alguien se corta, la IA toma su nave. Al volver desde el mismo equipo la recupera: el menú muestra «Volver a la partida» durante tres horas.
- Quien pierde queda observando. Si se va el anfitrión, la partida termina.

## Problemas
- **«No se pudo conectar»:** dirección equivocada, firewall del anfitrión, puerto cerrado o invitación de una sala anterior.
- **«No hay ninguna sala con ese código»:** la sala cerró o el código cambió. Pide el nuevo.
- **«Tu versión no coincide»:** pasen todos el mismo `.exe`.
