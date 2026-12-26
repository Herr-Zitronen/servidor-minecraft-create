# Guía del anfitrión

Tu PC ejecutará el servidor. Nadie necesita abrir puertos del router. Mientras esté encendido, evita jugar en ese mismo equipo: el servidor y el juego compiten por la RAM.

**Si tu PC tiene 8 GB:**

- Úsala solo como servidor y juega desde otra. No caben las dos cosas.
- Antes de encender, reiníciala y cierra navegador, Discord y lanzadores. Conéctala a la corriente.
- No desactives el archivo de paginación de Windows.
- Genera el mundo completo antes de jugar (paso 4). Crear terreno durante la partida puede causar tirones.
- Con 8 a 10 jugadores no está garantizado que vaya fluido: lo decide la medición con jugadores. Si no alcanza, amplía a 16 GB o usa otra PC como anfitrión.

## 1. Preparar

1. Descarga `KitServidor-*.zip` desde [Releases](https://github.com/Herr-Zitronen/servidor-minecraft-create/releases/latest). Clic derecho > **Propiedades** > marca **Desbloquear** si aparece, y descomprímelo en una carpeta fija, por ejemplo `Documentos\KitServidor`.
2. Abre `1-Revisar.bat`. No cambia nada: solo indica si la RAM y el disco alcanzan. **Haz una captura y envíala.**

El mundo y los respaldos se guardarán en `C:\MinecraftServer`. La carpeta se cambia en `config.psd1`. La memoria se elige sola según tu RAM; si vas a jugar en esa misma PC, pon `JuegaAqui = $true`.

## 2. Tailscale (red privada)

1. Instala [Tailscale](https://tailscale.com/download) e inicia sesión con tu cuenta.
2. Abre [Access controls](https://login.tailscale.com/admin/acls) y busca `grants`. La regla inicial permite todo a todos, **incluidos los invitados**. Sustitúyela por estas dos:

   ```json
   "grants": [
     { "src": ["autogroup:member"], "dst": ["*"], "ip": ["*"] },
     { "src": ["autogroup:shared"], "dst": ["*"], "ip": ["tcp:25565"] }
   ],
   ```

   Así, tus propios equipos siguen igual y tus amigos solo alcanzan el puerto del juego. Si ves una sección `acls` con una regla `"*:*"`, quítala también. Si ya usabas reglas propias, consúltanos antes de guardar.
3. En [Machines](https://login.tailscale.com/admin/machines), menú `⋯` de tu PC, elige **Disable key expiry**. Si no, Tailscale pedirá iniciar sesión de nuevo cada cierto tiempo.
4. Haz esto **antes** de compartir el equipo.

## 3. Instalar

1. Abre `2-Instalar.bat`. Descarga Java 21, NeoForge y los mods, y comprueba cada archivo. Te pedirá leer y aceptar la licencia de Minecraft.
2. Clic derecho en `3-Firewall (como administrador).bat` > **Ejecutar como administrador**.
3. Si Windows pregunta más adelante si quieres permitir Java en redes públicas o privadas, pulsa **Cancelar** y vuelve a ejecutar el paso 2: avisa si quedó una regla que bloquee la entrada.

## 4. Medir y generar el mundo (antes de jugar)

1. Con el servidor apagado, abre `4-Comparar rendimiento.bat`. Mide sin y con optimizaciones en mundos de prueba. **Envía el archivo** que aparece en `C:\MinecraftServer\mediciones`.
2. Abre `Encender.bat` y espera a que aparezca `Done`.
3. Con el servidor encendido, abre `5-Muestra del mundo.bat`. Estima las horas y los GB necesarios.
4. Si el tiempo te parece bien, abre `6-Pregenerar mundo.bat`. Puedes apagar a la mitad; al repetirlo, salta lo que ya está hecho. Al final indica si la fortaleza y los jefes quedaron dentro del borde.

No añadas ni quites mods después de este paso: podría dañar el mundo.

**Generarlo en otra PC más potente:** instala allí este mismo kit. Si no usa Tailscale, pon `DireccionIP = '127.0.0.1'` en su `config.psd1`. Genera el mundo y apaga. Copia el `.zip` más reciente de `C:\MinecraftServer\respaldos` a la misma carpeta de la PC anfitriona y abre `Restaurar.bat`.

## 5. Autorizar jugadores

En la ventana del servidor, escribe una línea por persona con su nombre exacto de Minecraft Java:

```
whitelist add NombreDelJugador
whitelist list
```

Para darte permisos de administrador: `op TuNombre`.

Después, en [Machines](https://login.tailscale.com/admin/machines), menú `⋯` de tu PC > **Share**. Crea un enlace para cada persona y envíaselo en privado: funciona como una contraseña. **No los agregues como usuarios de tu red**; compartir solo da acceso a este equipo.

Envíales también el nombre completo de tu PC, que termina en `.ts.net`, y el archivo `.mrpack`.

## 6. Uso diario

| Acción | Cómo |
|---|---|
| Encender | `Encender.bat` |
| Apagar | `Apagar.bat`, o escribe `stop` en la ventana del servidor |
| Medir con jugadores | `Medir.bat` mientras juegan |
| Recuperar un mundo | Apaga y abre `Restaurar.bat` |

Al apagar se crea un respaldo comprobado y se conservan los 7 más recientes. **No cierres la ventana con la X**: se perderían el guardado ordenado y el respaldo. Los respaldos están en el mismo disco; copia uno a otro lugar de vez en cuando.

## Cómo leer las mediciones

- **TPS:** actualizaciones por segundo. Lo ideal es 20.
- **MSPT:** milisegundos que tarda cada actualización. Debe quedar por debajo de 50, también en el percentil 95 (`95%ile`).

Si se superan los 50 ms con jugadores, baja de uno en uno `DistanciaSimulacion` y luego `DistanciaVision` en `config.psd1` (quita el `#` inicial). Reinicia y vuelve a medir. No las cambies en `server.properties`: se reescriben al encender.

`Medir.bat` también anota la RAM libre y las **páginas/s** leídas del disco. Si las páginas/s se mantienen altas en varias mediciones mientras hay tirones, probablemente falta RAM.

## Problemas comunes

- **«No hay memoria suficiente»:** el mensaje enumera los programas que más ocupan. Ciérralos o reinicia la PC.
- **«Tailscale no está conectado»:** ábrelo e inicia sesión.
- **Un amigo no puede entrar:** comprueba que aceptó el enlace, que está en la whitelist y que el paso 3.2 no muestra avisos.

## 7. Lista de verificación

Copia esta lista, marca lo que funcione y envíala con las capturas y los archivos de `C:\MinecraftServer\mediciones`. Las capturas pueden mostrar nombres y direcciones: envíalas en privado, no en un *issue* público.

- [ ] `1-Revisar.bat` indica que la RAM y el disco alcanzan.
- [ ] `2-Instalar.bat` termina con «Instalación lista».
- [ ] `3-Firewall` crea la regla y no muestra avisos.
- [ ] `4-Comparar rendimiento.bat` guarda su archivo de resultados.
- [ ] `Encender.bat` llega a `Done`.
- [ ] El mundo se pregeneró y la fortaleza está dentro del borde.
- [ ] Un amigo **autorizado** entra desde otra casa por Tailscale.
- [ ] Una cuenta **sin autorizar** es rechazada con «You are not whitelisted».
- [ ] Con Tailscale desactivado, ese amigo **no** puede entrar.
- [ ] Dentro del juego se ven bien una máquina de Create en movimiento y sus recetas en JEI (tecla `R` sobre un objeto).
- [ ] `Apagar.bat` muestra «Respaldo verificado».
- [ ] `Restaurar.bat` recupera ese respaldo y el servidor vuelve a encender.
- [ ] En la primera sesión con varios jugadores, `Medir.bat` muestra 20 TPS y un MSPT `95%ile` por debajo de 50.
