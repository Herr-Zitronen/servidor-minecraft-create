@{
    # Carpeta del servidor, del mundo y de los respaldos.
    Carpeta           = 'C:\MinecraftServer'

    # Memoria del juego ("heap") en MB, o 'auto' para elegir un perfil según la RAM total:
    #   perfil     heap   fuera del heap  visión  simulación
    #   completo   6144   1536            8       6
    #   medio      4096   1536            7       5
    #   minimo     3072   1280            6       4
    # A eso se suman 3 GB para Windows y, si se juega en esta PC, 5,5 GB para el juego.
    MemoriaMB         = 'auto'
    JuegaAqui         = $false     # $true si el juego se abre en la misma PC que el servidor

    # Opcionales:
    # Perfil              = 'minimo'   # fuerza un perfil
    # DistanciaVision     = 6
    # DistanciaSimulacion = 4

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
