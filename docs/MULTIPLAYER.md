# Jugar en red
Una persona es el anfitrión: la partida corre en su PC. Entran hasta seis personas; la IA puede ocupar los puestos libres.
Todos necesitan la **misma versión** de `warpath_modern_red.exe`.

## Anfitrión
1. *Multijugador* > escribe tu nombre y, si juegan por internet, una clave > *Crear partida en este equipo*.
2. Si Windows pregunta por el firewall, permite **redes privadas**. Las públicas solo si esa es tu red.
3. Pasa a tus amigos una de las direcciones que muestra la sala, y la clave.
4. Elige modo, rivales de la IA, dificultad y duración. *Despegar*.

## Amigos
*Multijugador* > nombre, clave y dirección del anfitrión > *Unirse*. Eligen raza en la sala.

## Cómo llegar al anfitrión
| Caso | Qué usar |
|---|---|
| Misma casa o wifi | La dirección `192.168.…` o `10.…` de la sala. |
| Por internet, sin tocar el router | Una red virtual gratuita (Tailscale, ZeroTier, Radmin VPN) en todos los equipos, y la dirección que le dé al anfitrión. |
| Por internet, directo | Abrir el puerto **UDP 24680** hacia el PC del anfitrión. El botón *Abrir el puerto en mi router (UPnP)* lo intenta; se cierra al salir de la sala. |

Si el proveedor comparte la dirección pública (CGNAT), abrir el puerto no sirve: usen la red virtual.

## Durante la partida
- *Todos contra todos* o *Cooperativo* (personas contra IA).
- Nadie puede pausar: Esc abre el menú y la nave sigue en juego.
- Si alguien se corta, la IA toma su nave. Al volver a unirse desde el mismo equipo la recupera.
- Quien pierde queda observando. Si se va el anfitrión, la partida termina.

## Problemas
- **«No se pudo conectar»:** dirección equivocada, firewall del anfitrión o puerto cerrado.
- **«Tu versión no coincide»:** pasen todos el mismo `.exe`.
- La conexión no va cifrada: no reutilicen como clave una contraseña personal.
