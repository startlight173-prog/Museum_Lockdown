(define (problem museum_adversary_generated)

  (:domain museum_lockdown_adversary)

  (:objects
    archive atrium east_gallery loading_bay restoration_lab security_office west_gallery - room
    magpie argus - agent
    player - person
    open locked - doorstate
  )

  (:init
    (conn archive east_gallery)
    (conn archive security_office)
    (conn atrium east_gallery)
    (conn atrium security_office)
    (conn atrium west_gallery)
    (conn east_gallery archive)
    (conn east_gallery atrium)
    (conn east_gallery loading_bay)
    (conn loading_bay east_gallery)
    (conn restoration_lab security_office)
    (conn restoration_lab west_gallery)
    (conn security_office archive)
    (conn security_office atrium)
    (conn security_office restoration_lab)
    (conn west_gallery atrium)
    (conn west_gallery restoration_lab)

    (at magpie east_gallery)
    (at argus archive)
    (player_at atrium)

    (player_has_mask player)

    (door_is open)

    (thief magpie)
    (guard argus)
    (key_room atrium)
    (key_room east_gallery)
    (key_room security_office)
    (exit_room loading_bay)
  )

  (:goal
    (and (magpie_has_mask magpie) (spotted atrium) (door_is locked))
  )
)