# Cómo entrar al servidor

Necesitas una cuenta de **Minecraft: Java Edition**, unos 8 GB de RAM y los tres datos que te enviará el anfitrión: un enlace de Tailscale, una dirección que termina en `.ts.net` y el archivo `.mrpack`.

Primero envíale tu **nombre exacto de Minecraft Java** para que te autorice.

## 1. Conectarte a la red privada

1. Instala [Tailscale](https://tailscale.com/download) y crea tu propia cuenta gratuita.
2. Abre el enlace del anfitrión y acepta. No lo reenvíes.
3. Deja Tailscale activado mientras juegas. Solo te da acceso al servidor.

## 2. Instalar el modpack

1. Instala [Prism Launcher](https://prismlauncher.org/download/) e inicia sesión con tu cuenta de Microsoft.
2. Pulsa **Añadir instancia > Importar** y elige el archivo `.mrpack`.
3. Clic derecho en la instancia > **Editar > Configuración > Java**: marca la memoria y pon **4096 MB** como máximo. Si tu PC tiene 8 GB, usa 3072 y cierra el navegador.
4. Pulsa **Iniciar**. La primera vez tarda más. Si pide Java 21, acepta que Prism lo descargue.

También funciona con [Modrinth App](https://modrinth.com/app): **Crear instancia > Desde archivo**.

No añadas, quites ni actualices mods: deben ser los mismos que en el servidor.

## 3. Entrar

1. En Minecraft: **Multijugador > Añadir servidor**.
2. Pega la dirección completa, por ejemplo `equipo.nombre-de-red.ts.net`. No hace falta escribir el puerto.
3. Entra.

## Si algo falla

- **«Unknown host» o no conecta:** revisa que Tailscale esté activado, que aceptaste el enlace y que el servidor esté encendido.
- **«You are not whitelisted»:** el anfitrión debe añadir tu nombre exacto.
- **«Failed to verify username»:** cierra sesión en Prism, vuelve a entrar y reinicia el juego.
- **Va lento:** baja la distancia de renderizado a 8 en **Opciones > Vídeo**.
