/* ============================================================
   TEMPORARY STATE STUB FOR MEMBER 1'S VERTICAL SLICE

   This file is NOT part of the final submission. It exists so
   Member 1 can load museum_lockdown.pl and test movement, look,
   map, inventory and status before Member 2 delivers the real
   museum_state.pl / museum_rules.pl pair.

   As soon as Member 2 creates museum_state.pl in the project
   root, the entry file automatically loads that file instead
   of this stub. Delete this stub after the first integration.

   Only Member 2 should own the final versions of these
   predicates. Everything here is a deliberate simplification.
   ============================================================ */

:- dynamic
    player_at/1,
    adversary_at/2,
    holder/2,
    door_state/2,
    turn_left/1,
    alarm/1,
    chip_visible/1,
    mask_saved/0,
    argus_restored/0,
    argus_contact/0,
    last_known_player/1,
    event_flag/1,
    state_version/1,
    game_status/1.

/* Static item weights (final owner: Member 2) -------------------- */

item_weight(access_card, 1).
item_weight(uv_lamp, 1).
item_weight(stabiliser, 2).
item_weight(aurora_mask, 2).
item_weight(override_chip, 0).

/* Reset and initial state ---------------------------------------- */

reset_game :-
    retractall(player_at(_)),
    retractall(adversary_at(_, _)),
    retractall(holder(_, _)),
    retractall(door_state(_, _)),
    retractall(turn_left(_)),
    retractall(alarm(_)),
    retractall(chip_visible(_)),
    retractall(mask_saved),
    retractall(argus_restored),
    retractall(argus_contact),
    retractall(last_known_player(_)),
    retractall(event_flag(_)),
    retractall(state_version(_)),
    retractall(game_status(_)),
    assert(player_at(atrium)),
    assert(adversary_at(magpie, east_gallery)),
    assert(adversary_at(argus, archive)),
    assert(holder(access_card, room(security_office))),
    assert(holder(uv_lamp, room(restoration_lab))),
    assert(holder(stabiliser, room(restoration_lab))),
    assert(holder(aurora_mask, room(west_gallery))),
    assert(holder(override_chip, room(security_office))),
    assert(door_state(archive_door, locked)),
    assert(turn_left(40)),
    assert(alarm(0)),
    assert(chip_visible(false)),
    assert(last_known_player(atrium)),
    assert(state_version(0)),
    assert(game_status(playing)),
    true.

/* Seed handling is only stubbed; Member 2 owns real randomness --- */

set_seed(_) :-
    write('(stub) Random seed fixed for this session.'), nl.

/* Player action application (simplified movement only) ------------ */

apply_player_action(move(Direction)) :-
    player_at(Here),
    ( path(Here, Direction, There)
    -> ( passage_open(Here, There)
       -> retract(player_at(Here)),
          assert(player_at(There)),
          direction_name(Direction, DirectionLabel),
          room_label(There, ThereLabel),
          format('You move ~w to ~w.~n', [DirectionLabel, ThereLabel]),
          !
       ; room_label(Here, HereLabel),
         format('The way out of ~w is locked.~n', [HereLabel]),
         fail
       )
    ; format('You can''t go that way.~n', []),
      fail
    ).

apply_player_action(wait) :-
    write('You wait and listen for a moment.'), nl.

apply_player_action(_) :-
    write('That action is owned by Member 2 and is not in the M1 stub yet.'), nl,
    fail.

passage_open(From, To) :-
    gated_link(From, To),
    !,
    door_state(archive_door, open).

passage_open(_, _).

/* Turn bookkeeping ------------------------------------------------ */

debug_set_turn_left(N) :-
    retractall(turn_left(_)),
    assert(turn_left(N)).

consume_turn :-
    retract(turn_left(N)),
    N1 is N - 1,
    assert(turn_left(N1)).

random_event.

update_phase.

enemy_phase.

/* Phases are derived, as in the final roles document -------------- */

current_phase(recovery) :-
    holder(aurora_mask, agent(magpie)),
    !.

current_phase(endgame) :-
    mask_saved,
    \+ argus_restored,
    !.

current_phase(interdiction) :-
    holder(aurora_mask, player),
    !.

current_phase(search).

/* End conditions --------------------------------------------------- */

check_end :-
    game_status(playing),
    !,
    ( mask_saved, argus_restored
    -> terminal(won,
                'The mask is safe and ARGUS is restored. You win!')
    ; capture_condition
    -> terminal(lost(capture),
                'ARGUS has captured you. The lockdown wins.')
    ; magpie_escaped
    -> terminal(lost(escape),
                'Magpie escaped with the Aurora Mask. You lose.')
    ; turn_left(T), T =< 0
    -> terminal(lost(power),
                'The backup power failed. You lose.')
    ; true
    ).

check_end.

capture_condition :-
    player_at(Room),
    adversary_at(argus, Room),
    alarm(Level),
    Level >= 4,
    \+ argus_restored.

magpie_escaped :-
    holder(aurora_mask, agent(magpie)),
    adversary_at(magpie, loading_bay).

terminal(Status, Message) :-
    retractall(game_status(_)),
    assert(game_status(Status)),
    nl,
    write('*** '),
    write(Message),
    write(' ***'),
    nl.

/* Bring the stub to a defined state when it is consulted ----------- */

:- reset_game.
