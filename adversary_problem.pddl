;; ============================================================
;;  MUSEUM LOCKDOWN: THE AURORA MASK
;;  [M3] ADVERSARY PDDL PROBLEM  -  DEFAULT OPENING INSTANCE
;;  Owner: Member 3
;;
;;  This is the default Problem generated when the game starts
;;  (Search phase). museum_planner.pl re-serialises a Problem in
;;  exactly this shape from the live Prolog snapshot every time a
;;  new plan is needed; this hand-written copy is the reference
;;  instance required for submission.
;;
;;  Opening world (matches reset_game/0):
;;     player   -> atrium          magpie -> east_gallery
;;     argus    -> archive         mask   -> west_gallery (in the room)
;;     Archive door -> locked
;;
;;  Joint goal (both actors must move, so the plan is collaborative):
;;     - Magpie reaches West Gallery and takes the Aurora Mask;
;;     - ARGUS patrols to the Atrium, the central choke point, to
;;       secure it and cut the player off from the mask. (secured ?r)
;;       can only be achieved by the guard's patrol action, which is
;;       what forces ARGUS to appear in the plan.
;; ============================================================

(define (problem museum_adversary_default)

  (:domain museum_lockdown_adversary)

  (:objects
    archive atrium east_gallery loading_bay restoration_lab security_office west_gallery - room
    magpie argus - agent
    player - person
    open locked - doorstate
  )

  (:init
    ;; --- room graph (undirected; both directions listed) ---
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

    ;; --- adversary and player positions ---
    (at magpie east_gallery)
    (at argus archive)
    (player_at atrium)

    ;; --- the Aurora Mask lies in the West Gallery ---
    (mask_in west_gallery)

    ;; --- Archive door starts locked ---
    (door_is locked)

    ;; --- static role / map knowledge ---
    (thief magpie)
    (guard argus)
    (key_room atrium)
    (key_room east_gallery)
    (key_room security_office)
    (exit_room loading_bay)
  )

  (:goal
    (and
      (magpie_has_mask magpie)
      (secured atrium)
    )
  )
)
