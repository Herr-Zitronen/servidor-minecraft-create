@{
    # Carpeta del servidor, del mundo y de los respaldos.
    Carpeta           = 'C:\MinecraftServer'

    # Memoria del juego ("heap") en MB. 6144 = 6 GB.
    # Java usa además alrededor de 1,5 GB por fuera de este valor.
    MemoriaMB         = 6144
    MargenJavaMB      = 1536

    # 'auto' = IP de Tailscale de este equipo. Así el juego no escucha en el Wi-Fi.
    DireccionIP       = 'auto'
    Puerto            = 25565

    # Respaldos que se conservan y espacio libre mínimo para encender.
    RespaldosMaximos  = 7
    DiscoLibreMinimoGB = 15

    # Radio del mundo, en bloques desde el centro (0, 0).
    RadioMundo        = 3000
    RadioNether       = 1000
    RadioEnd          = 1000
}
