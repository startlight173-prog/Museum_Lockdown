/*
 * Museum Lockdown - Member 2 state layer.
 *
 * This is an ordinary Prolog file, not a module, because Member 1's entry
 * point currently loads it with consult/1. It owns dynamic facts, reset,
 * unique item holders, atomic effects, snapshots and terminal checks.
 */

:- dynamic
    holder/2,
    player_at/1,
    adversary_at/2,
    door_state/2,
    turn_left/1,
    alarm/1,
    chip_visible/1,
    mask_saved/0,
    argus_restored/0,
    argus_contact/0,
    last_known_player/1,
    event_flag/1,
    game_status/1,
    state_version/1.


/* -------------------------------------------------------------------------
 * Reset and initial state
 * ---------------------------------------------------------------------- */

reset_game :-
    clear_dynamic_state,
    assertz(player_at(atrium)),
    assertz(adversary_at(magpie, loading_bay)),
    assertz(adversary_at(argus, archive)),
    assertz(door_state(archive_door, locked)),
    assertz(turn_left(40)),
    assertz(alarm(0)),
    assertz(chip_visible(false)),
    assertz(last_known_player(atrium)),
    assertz(game_status(playing)),
    assertz(state_version(0)),
    assertz(holder(access_card, room(security_office))),
    assertz(holder(uv_lamp, room(restoration_lab))),
    assertz(holder(stabiliser, room(restoration_lab))),
    assertz(holder(aurora_mask, room(west_gallery))),
    assertz(holder(override_chip, room(security_office))).

clear_dynamic_state :-
    retractall(holder(_, _)),
    retractall(player_at(_)),
    retractall(adversary_at(_, _)),
    retractall(door_state(_, _)),
    retractall(turn_left(_)),
    retractall(alarm(_)),
    retractall(chip_visible(_)),
    retractall(mask_saved),
    retractall(argus_restored),
    retractall(argus_contact),
    retractall(last_known_player(_)),
    retractall(event_flag(_)),
    retractall(game_status(_)),
    retractall(state_version(_)).


/* -------------------------------------------------------------------------
 * Unique holder and derived views
 * ---------------------------------------------------------------------- */

move_item(Item, NewHolder) :-
    retractall(holder(Item, _)),
    assertz(holder(Item, NewHolder)),
    bump_state_version.

item_at(Item, Room) :-
    holder(Item, room(Room)).

holding(Item) :-
    holder(Item, player).

inventory(Items) :-
    findall(Item, holder(Item, player), Items).

agent_inventory(Agent, Items) :-
    findall(Item, holder(Item, agent(Agent)), Items).


/* -------------------------------------------------------------------------
 * Atomic effects. Only Member 2 code should implement these with
 * assert/retract. Other modules call apply_effect/1.
 * ---------------------------------------------------------------------- */

apply_effect(set_holder(Item, Holder)) :-
    move_item(Item, Holder).

apply_effect(set_player_at(Room)) :-
    retractall(player_at(_)),
    assertz(player_at(Room)),
    bump_state_version.

apply_effect(set_adversary_at(Agent, Room)) :-
    retractall(adversary_at(Agent, _)),
    assertz(adversary_at(Agent, Room)),
    bump_state_version.

apply_effect(set_door_state(Door, State)) :-
    retractall(door_state(Door, _)),
    assertz(door_state(Door, State)),
    bump_state_version.

apply_effect(add_alarm(Delta)) :-
    alarm(Current),
    Raw is Current + Delta,
    Next is max(0, min(5, Raw)),
    retractall(alarm(_)),
    assertz(alarm(Next)),
    bump_state_version.

apply_effect(set_chip_visible(Boolean)) :-
    retractall(chip_visible(_)),
    assertz(chip_visible(Boolean)),
    bump_state_version.

apply_effect(set_mask_saved) :-
    retractall(mask_saved),
    assertz(mask_saved),
    bump_state_version.

apply_effect(set_argus_restored) :-
    retractall(argus_restored),
    assertz(argus_restored),
    bump_state_version.

apply_effect(set_last_known_player(Room)) :-
    retractall(last_known_player(_)),
    assertz(last_known_player(Room)),
    bump_state_version.

apply_effect(set_flag(Name)) :-
    retractall(event_flag(Name)),
    assertz(event_flag(Name)),
    bump_state_version.

apply_effect(clear_flag(Name)) :-
    retractall(event_flag(Name)),
    bump_state_version.

apply_effect(remove_item(Item)) :-
    retractall(holder(Item, _)),
    bump_state_version.

consume_turn :-
    turn_left(Current),
    Next is Current - 1,
    retractall(turn_left(_)),
    assertz(turn_left(Next)).

debug_set_turn_left(N) :-
    retractall(turn_left(_)),
    assertz(turn_left(N)).

set_seed(Seed) :-
    set_random(seed(Seed)).

bump_state_version :-
    state_version(Current),
    Next is Current + 1,
    retractall(state_version(_)),
    assertz(state_version(Next)).


/* -------------------------------------------------------------------------
 * Read-only world snapshot for M3 and M4
 * ---------------------------------------------------------------------- */

state_snapshot(snapshot(
    PlayerRoom,
    MagpieRoom,
    ArgusRoom,
    MaskHolder,
    DoorState,
    AlarmLevel,
    Turns,
    ChipVisible,
    MaskSaved,
    ArgusRestored,
    CurrentPhase,
    Status,
    Version
)) :-
    player_at(PlayerRoom),
    adversary_at(magpie, MagpieRoom),
    adversary_at(argus, ArgusRoom),
    ( holder(aurora_mask, MaskHolder) -> true ; MaskHolder = none ),
    door_state(archive_door, DoorState),
    alarm(AlarmLevel),
    ( turn_left(Turns) -> true ; Turns = 40 ),
    ( chip_visible(ChipVisible) -> true ; ChipVisible = false ),
    flag_value(mask_saved, MaskSaved),
    flag_value(argus_restored, ArgusRestored),
    ( catch(current_phase(CurrentPhase), _, fail) -> true ; CurrentPhase = search ),
    ( game_status(Status) -> true ; Status = playing ),
    ( state_version(Version) -> true ; Version = 0 ).

flag_value(Name, true) :-
    call(Name),
    !.
flag_value(_, false).


/* -------------------------------------------------------------------------
 * Terminal checks. The order is part of the contract: win before losses.
 * ---------------------------------------------------------------------- */

check_end :-
    game_status(playing),
    !,
    ( mask_saved, argus_restored
    -> terminal(won, 'The mask is safe and ARGUS is restored. You win!')
    ; capture_condition
    -> terminal(lost(capture), 'ARGUS has captured you. The lockdown wins.')
    ; magpie_escaped
    -> terminal(lost(escape), 'Magpie escaped with the Aurora Mask. You lose.')
    ; turn_left(T), T =< 0
    -> terminal(lost(power), 'The backup power failed. You lose.')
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
    assertz(game_status(Status)),
    nl,
    write('*** '),
    write(Message),
    write(' ***'),
    nl,
    bump_state_version.
