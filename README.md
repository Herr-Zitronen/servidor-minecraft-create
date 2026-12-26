# Servidor de Minecraft: Create y aventura

Kit para montar en Windows un servidor privado de **NeoForge 1.21.1** para unos 10 amigos. El acceso es solo por Tailscale, sin abrir puertos del router.

## Empieza aquí

| Quién eres | Qué descargar | Guía |
|---|---|---|
| **Anfitrión:** tu PC ejecuta el servidor | `KitServidor-*.zip` | [Guía del anfitrión](docs/ANFITRION.md) |
| **Jugador** | `CreateYAventura-*.mrpack` | [Guía del jugador](docs/JUGADORES.md) |

Ambos archivos están en [Releases](../../releases/latest).

## Qué incluye

- **Contenido:** Create, Terralith, Structory, YUNG's Better Dungeons y Strongholds, L_Ender's Cataclysm y JEI.
- **Rendimiento:** Lithium, FerriteCore y ModernFix en ambos lados; Sodium en los clientes; Chunky y spark en el servidor.
- **Acceso:** cuentas oficiales (`online-mode`) y lista blanca.
- **Respaldo** comprobado del mundo en cada apagado, con restauración.

Las versiones exactas y sus hashes están en [`mods.lock.json`](mods.lock.json). El servidor y el modpack se generan desde ese archivo, así que coinciden. Los mods se descargan de Modrinth; aquí no se redistribuye ninguno.

## Requisitos del anfitrión

Windows 10 u 11 y 15 GB libres en disco. El kit elige la memoria y las distancias según la RAM:

| RAM del equipo | Solo servidor | Servidor y juego en la misma PC |
|---|---|---|
| 8 GB | Perfil `minimo`, sin garantía con 8 a 10 jugadores | No es viable |
| 12 GB | Perfil `completo` | No es viable |
| 16 GB | Perfil `completo` (recomendado) | Perfil `medio` |

Los mods son los mismos en todos los perfiles.

## Qué está comprobado

Cada cambio se prueba en un Windows limpio con [GitHub Actions](../../actions): instalación, arranque con todos los mods, exigencia de cuenta oficial, pregeneración, medición, apagado, respaldo, restauración y cierre brusco.

Eso **no** sustituye la prueba en el equipo real. El rendimiento con 10 jugadores y el acceso por Tailscale se confirman con la [lista de verificación](docs/ANFITRION.md#7-lista-de-verificación).

## Para modificar el kit

`.\empaquetar.ps1` genera el `.zip` y el `.mrpack` en `dist\`. No cambies los mods de un mundo ya creado sin hacer antes un respaldo.
