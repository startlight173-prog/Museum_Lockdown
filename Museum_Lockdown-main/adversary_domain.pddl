;; ============================================================
;;  MUSEUM LOCKDOWN: THE AURORA MASK
;;  [M3] ADVERSARY PDDL DOMAIN  (shared by Magpie and ARGUS)
;;  Owner: Member 3
;;
;;  Design notes (see report / Museum_Lockdown_Team_Roles_Final.md):
;;   * STRIPS level only. Requirements are :strips and :typing so
;;     that Pyperplan can ground and solve the domain.
;;   * NO negative preconditions. Every precondition is a positive
;;     atom. Mutually exclusive world situations (where the mask is,
;;     whether the door is open or locked) are modelled with separate
;;     positive predicates, so we never need (not ...) in a precondition.
;;     Delete effects (not ...) inside :effect ARE used - that is
;;     plain STRIPS and is supported by Pyperplan.
;;   * Two adversarial actors share one domain:
;;       - magpie  (a thief):  steals the mask and escapes;
;;       - argus   (a guard):  locks the Archive and tracks the player.
;;     Static predicates (thief ?a) / (guard ?a) restrict which actor
;;     may perform which action, so a single joint plan can drive both.
;;   * The human player is NOT an actor here. The player's room is an
;;     exogenous input (player_at) that the planner reads but never
;;     changes; a new Problem is generated whenever the world shifts.
;;   * ARGUS "capture" is deliberately NOT a PDDL action: it is a
;;     Prolog endgame rule owned by Member 2 (alarm >= 4 + same room).
;; ============================================================

(define (domain museum_lockdown_adversary)

  (:requirements :strips :typing)

  (:types
    room agent person doorstate - object
  )

  (:predicates
    ;; --- dynamic world state (serialised from the Prolog snapshot) ---
    (conn ?r1 - room ?r2 - room)        ;; undirected room graph (both ways listed)
    (at ?a - agent ?r - room)           ;; an adversary stands in a room
    (player_at ?r - room)               ;; the human player's room (exogenous)
    (mask_in ?r - room)                 ;; the Aurora Mask lies in a room
    (magpie_has_mask ?a - agent)        ;; Magpie carries the mask
    (player_has_mask ?p - person)       ;; the player carries the mask
    (door_is ?s - doorstate)            ;; Archive door: open | locked
    (secured ?r - room)                 ;; ARGUS established a blocking presence at r
    (spotted ?r - room)                 ;; ARGUS pinned the player's location in r

    ;; --- static knowledge ---
    (thief ?a - agent)                  ;; only magpie may steal / escape
    (guard ?a - agent)                  ;; only argus may lock / track
    (key_room ?r - room)                ;; choke points used by patrol
    (exit_room ?r - room)               ;; the Loading Bay (escape exit)

    ;; --- adversary success marker ---
    (escaped ?a - agent)                ;; magpie fled with the mask
  )

  ;; 1. Generic relocation of an adversary along a connected edge.
  ;;    Actor: magpie or argus. Used in every phase.
  (:action move
    :parameters (?a - agent ?from - room ?to - room)
    :precondition (and
      (at ?a ?from)
      (conn ?from ?to)
    )
    :effect (and
      (not (at ?a ?from))
      (at ?a ?to)
    )
  )

  ;; 2. Magpie picks the Aurora Mask up from the room she stands in.
  ;;    Illegal once the player already holds the mask (mask_in fails).
  (:action take_mask_from_room
    :parameters (?a - agent ?r - room)
    :precondition (and
      (thief ?a)
      (at ?a ?r)
      (mask_in ?r)
    )
    :effect (and
      (not (mask_in ?r))
      (magpie_has_mask ?a)
    )
  )

  ;; 3. Magpie snatches the mask straight from the player's hands.
  ;;    Requires both to be in the same room and the player to hold it.
  (:action steal_mask_from_player
    :parameters (?a - agent ?p - person ?r - room)
    :precondition (and
      (thief ?a)
      (at ?a ?r)
      (player_at ?r)
      (player_has_mask ?p)
    )
    :effect (and
      (not (player_has_mask ?p))
      (magpie_has_mask ?a)
    )
  )

  ;; 4. ARGUS locks the Archive door to block the player's route.
  ;;    Only applicable while the door is currently open.
  (:action lock_archive
    :parameters (?a - agent)
    :precondition (and
      (guard ?a)
      (door_is open)
    )
    :effect (and
      (not (door_is open))
      (door_is locked)
    )
  )

  ;; 5. ARGUS steps into the player's room to close in on them.
  ;;    Distinct from move: it demands the player actually be in ?to
  ;;    and it is the ONLY way to achieve (spotted ?to), which the
  ;;    Interdiction goal requires.
  (:action track_player
    :parameters (?a - agent ?from - room ?to - room)
    :precondition (and
      (guard ?a)
      (at ?a ?from)
      (conn ?from ?to)
      (player_at ?to)
    )
    :effect (and
      (not (at ?a ?from))
      (at ?a ?to)
      (spotted ?to)
    )
  )

  ;; 6. ARGUS patrols to a key room (a choke point) to cut off the
  ;;    player. Distinct from move: the destination must be a key_room
  ;;    and it is the ONLY way to achieve (secured ?to), which the
  ;;    Search / Recovery / Endgame goals require. Restricted to the
  ;;    guard so a joint plan always needs both actors.
  (:action patrol
    :parameters (?a - agent ?from - room ?to - room)
    :precondition (and
      (guard ?a)
      (at ?a ?from)
      (conn ?from ?to)
      (key_room ?to)
    )
    :effect (and
      (not (at ?a ?from))
      (at ?a ?to)
      (secured ?to)
    )
  )

  ;; 7. Magpie escapes through the Loading Bay while carrying the mask.
  ;;    This is the adversaries' terminal winning move.
  (:action escape
    :parameters (?a - agent ?r - room)
    :precondition (and
      (thief ?a)
      (at ?a ?r)
      (exit_room ?r)
      (magpie_has_mask ?a)
    )
    :effect (and
      (escaped ?a)
    )
  )
)
