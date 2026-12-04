/*
 * Museum Lockdown - Member 2 player-rule layer.
 *
 * Owns item weights, inventory capacity, player actions, random events and
 * temporary placeholders for the M3/M4 enemy layer.
 */

item_weight(access_card, 1).
item_weight(uv_lamp, 1).
item_weight(stabiliser, 2).
item_weight(aurora_mask, 2).
item_weight(override_chip, 0).

carry_limit(5).

inventory_weight(Total) :-
    inventory(Items),
    item_list_weight(Items, Total).

item_list_weight([], 0).
item_list_weight([Item|Rest], Total) :-
    item_weight(Item, Weight),
    item_list_weight(Rest, RestWeight),
    Total is Weight + RestWeight.

can_carry(Item) :-
    item_weight(Item, ItemWeight),
    inventory_weight(CurrentWeight),
    carry_limit(Limit),
    NewWeight is CurrentWeight + ItemWeight,
    NewWeight =< Limit.


/* -------------------------------------------------------------------------
 * Player actions. These only change state; take_turn/1 controls the turn.
 * ---------------------------------------------------------------------- */

apply_player_action(move(Direction)) :-
    game_status(playing),
    player_at(Here),
    path(Here, Direction, There),
    passage_open(Here, There),
    apply_effect(set_player_at(There)),
    apply_effect(set_last_known_player(There)),
    !.

apply_player_action(take(Item)) :-
    game_status(playing),
    holder(Item, room(Room)),
    player_at(Room),
    item_can_be_taken_now(Item),
    can_carry(Item),
    apply_effect(set_holder(Item, player)),
    announce_pickup(Item),
    take_side_effect(Item),
    !.

apply_player_action(take(aurora_mask)) :-
    game_status(playing),
    holder(aurora_mask, agent(magpie)),
    player_at(Room),
    adversary_at(magpie, Room),
    can_carry(aurora_mask),
    apply_effect(set_holder(aurora_mask, player)),
    announce_pickup(aurora_mask),
    raise_alarm('The struggle raises the alarm.'),
    !.

apply_player_action(drop(Item)) :-
    game_status(playing),
    holder(Item, player),
    player_at(Room),
    apply_effect(set_holder(Item, room(Room))),
    !.

apply_player_action(use(access_card)) :-
    game_status(playing),
    holder(access_card, player),
    player_at(Room),
    access_card_location(Room),
    door_state(archive_door, locked),
    apply_effect(set_door_state(archive_door, open)),
    raise_alarm('The Archive lock clicks open.'),
    !.

apply_player_action(use(uv_lamp)) :-
    game_status(playing),
    holder(uv_lamp, player),
    player_at(security_office),
    \+ chip_visible(true),
    apply_effect(set_chip_visible(true)),
    raise_alarm('Ultraviolet light reveals the override slot.'),
    !.

apply_player_action(use(stabiliser)) :-
    game_status(playing),
    player_at(archive),
    door_state(archive_door, open),
    holder(stabiliser, player),
    holder(aurora_mask, player),
    apply_effect(remove_item(stabiliser)),
    apply_effect(set_holder(aurora_mask, room(archive))),
    apply_effect(set_mask_saved),
    !.

apply_player_action(use(override_chip)) :-
    game_status(playing),
    player_at(security_office),
    holder(override_chip, player),
    chip_visible(true),
    apply_effect(remove_item(override_chip)),
    apply_effect(set_argus_restored),
    !.

apply_player_action(wait) :-
    game_status(playing),
    !.

apply_player_action(move(_)) :-
    write('You cannot go that way.'), nl,
    fail.

apply_player_action(take(Item)) :-
    format('You cannot take ~w right now.~n', [Item]),
    fail.

apply_player_action(drop(Item)) :-
    format('You are not carrying ~w.~n', [Item]),
    fail.

apply_player_action(use(access_card)) :-
    ( holder(access_card, player),
      player_at(Room),
      access_card_location(Room),
      door_state(archive_door, open)
    -> write('The archive is already unlocked.'), nl
    ;  write('You need the Access Card and must be at the Security Office or Archive.'), nl
    ),
    fail.

apply_player_action(use(uv_lamp)) :-
    ( holder(uv_lamp, player),
      player_at(security_office),
      chip_visible(true)
    -> write('The override slot has already been revealed.'), nl
    ;  write('You need the UV Lamp in the Security Office.'), nl
    ),
    fail.

apply_player_action(use(stabiliser)) :-
    ( player_at(archive),
      door_state(archive_door, open),
      holder(stabiliser, player),
      holder(aurora_mask, player),
      mask_saved
    -> write('The Aurora Mask is already secured.'), nl
    ;  write('You need the Aurora Mask and Stabiliser inside the open Archive.'), nl
    ),
    fail.

apply_player_action(use(override_chip)) :-
    ( player_at(security_office),
      holder(override_chip, player),
      chip_visible(true),
      argus_restored
    -> write('ARGUS has already been restored.'), nl
    ;  write('You need the exposed Override Chip in the Security Office.'), nl
    ),
    fail.

apply_player_action(use(Item)) :-
    format('You cannot use ~w here.~n', [Item]),
    fail.

recover_mask(player, magpie, Room) :-
    game_status(playing),
    holder(aurora_mask, agent(magpie)),
    player_at(Room),
    adversary_at(magpie, Room),
    can_carry(aurora_mask),
    apply_effect(set_holder(aurora_mask, player)),
    raise_alarm('The struggle raises the alarm.'),
    !.

recover_mask(_, _, _) :-
    write('You cannot recover the mask right now.'), nl,
    fail.

access_card_location(security_office).
access_card_location(archive).

passage_open(From, To) :-
    gated_link(From, To),
    !,
    door_state(archive_door, open).

passage_open(_, _).

item_can_be_taken_now(override_chip) :-
    chip_visible(true),
    !.
item_can_be_taken_now(aurora_mask) :-
    mask_saved,
    !,
    fail.
item_can_be_taken_now(aurora_mask) :-
    !.
item_can_be_taken_now(_).

take_side_effect(aurora_mask) :-
    raise_alarm('The display sensor detects the mask moving.').
take_side_effect(_).

raise_alarm(Message) :-
    apply_effect(add_alarm(1)),
    alarm(Level),
    format('~w Alert level is now ~w/5.~n', [Message, Level]).

announce_pickup(Item) :-
    item_weight(Item, Weight),
    format('You take ~w. Weight: ~w.~n', [Item, Weight]).


/* -------------------------------------------------------------------------
 * Randomness. M3/M4 placeholders have been replaced by their real modules.
 * ---------------------------------------------------------------------- */

random_event :-
    game_status(playing),
    !,
    random_between(1, 6, Event),
    ( Event =:= 1
    -> apply_effect(add_alarm(1)),
       write('The gallery lights flicker and the alert level rises.'), nl
    ; Event =:= 2
    -> apply_effect(add_alarm(-1)),
       write('A sensor blind spot gives you a moment to breathe.'), nl
    ;  true
    ).

random_event.
