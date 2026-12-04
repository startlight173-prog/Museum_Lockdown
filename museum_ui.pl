/* ============================================================
   [M1] TEXT USER INTERFACE
   Owner: Member 1

   Everything in this file only reads game state and prints
   text. It never asserts or retracts dynamic facts.

   The state predicates below (player_at/1, holder/2,
   door_state/2, turn_left/1, alarm/1, game_status/1, ...) are
   supplied by Member 2. Until museum_state.pl exists, the
   entry file loads dev/state_stub.pl so Member 1 can test.
   ============================================================ */

/* Intro and instructions ---------------------------------------- */

intro_banner :-
    nl,
    write('========================================================'), nl,
    write('  MUSEUM LOCKDOWN: THE AURORA MASK'), nl,
    write('  Restore the mask. Remove the override. Escape the AI.'), nl,
    write('========================================================'), nl.

instructions :-
    nl,
    write('Enter commands using standard Prolog syntax.'), nl,
    nl,
    write('Available commands:'), nl,
    write('  start.              -- start or restart the game.'), nl,
    write('  start_with_seed(N). -- start with a fixed random seed.'), nl,
    write('  look.               -- look around you again.'), nl,
    write('  map.                -- show the museum map.'), nl,
    write('  n.  s.  e.  w.      -- go in that direction.'), nl,
    write('  take(Item).         -- pick up an object.'), nl,
    write('  drop(Item).         -- put down an object.'), nl,
    write('  use(Item).          -- use an object.'), nl,
    write('  inventory.          -- show what you are carrying.'), nl,
    write('  status.             -- show turns, alarm and phase.'), nl,
    write('  wait.               -- do nothing for one turn.'), nl,
    write('  instructions.       -- show this message again.'), nl,
    write('  quit.               -- end this game session.'), nl,
    nl,
    write('Items:'), nl,
    write('  access_card, uv_lamp, stabiliser, aurora_mask, override_chip.'), nl,
    nl.

/* Room view ------------------------------------------------------ */

show_room :-
    player_at(Room),
    room_label(Room, Label),
    nl,
    format('-- ~w --~n', [Label]),
    describe_room(Room),
    nl,
    list_exits(Room),
    list_items_here(Room),
    show_nearby_threats,
    nl,
    !.

show_room :-
    write('You are not in the museum yet. Use start. to begin.'), nl.

list_exits(Room) :-
    exits(Room, Directions),
    write('Exits: '),
    write_exit_list(Directions, Room).

write_exit_list([], _) :-
    nl.

write_exit_list([Direction|Rest], Room) :-
    path(Room, Direction, NextRoom),
    room_label(NextRoom, NextLabel),
    direction_name(Direction, DirectionLabel),
    gate_note(Room, NextRoom, Note),
    format('~w (~w~w)', [DirectionLabel, NextLabel, Note]),
    ( Rest = [] -> nl ; write(', ') ),
    write_exit_list(Rest, Room).

gate_note(FromRoom, ToRoom, Note) :-
    ( gated_link(FromRoom, ToRoom)
    -> ( door_state(archive_door, open)
       -> Note = ''
       ; door_state(archive_door, locked)
       -> Note = ', LOCKED'
       ; Note = ', UNKNOWN'
       )
    ; Note = ''
    ).

/* Items visible in the current room ------------------------------ */

list_items_here(Room) :-
    findall(Item, visible_item_here(Item, Room), Items),
    ( Items = []
    -> write('You see nothing useful here.'), nl
    ; write('You can see: '),
      write_item_list(Items),
      nl
    ).

visible_item_here(Item, Room) :-
    holder(Item, room(Room)),
    \+ hidden_item(Item).

hidden_item(override_chip) :-
    \+ chip_visible(true).

write_item_list([]).
write_item_list([Item]) :-
    item_label(Item, Label),
    write(Label).
write_item_list([Item|Rest]) :-
    item_label(Item, Label),
    write(Label),
    write(', '),
    write_item_list(Rest).

item_label(access_card, 'Access Card').
item_label(uv_lamp, 'UV Lamp').
item_label(stabiliser, 'Stabiliser').
item_label(aurora_mask, 'Aurora Mask').
item_label(override_chip, 'Override Chip').
item_label(Item, Item).

/* Map ------------------------------------------------------------ */

print_map :-
    nl,
    write('    Restoration Lab --- Security Office --- Archive'), nl,
    write('          |                   |            |'), nl,
    write('    West Gallery -------- Atrium -------- East Gallery'), nl,
    write('                                          |'), nl,
    write('                                     Loading Bay'), nl,
    ( door_state(archive_door, open)
    -> write('Archive doors: OPEN'), nl
    ; door_state(archive_door, locked)
    -> write('Archive doors: LOCKED'), nl
    ; write('Archive doors: unknown'), nl
    ),
    nl,
    write('You are at:'),
    nl,
    room_display_order(Order),
    write_room_markers(Order),
    nl.

room_display_order(
    [atrium, west_gallery, east_gallery,
     restoration_lab, security_office, archive, loading_bay]).

write_room_markers([]).
write_room_markers([Room|Rest]) :-
    print_room_marker(Room),
    write_room_markers(Rest).

print_room_marker(Room) :-
    room_label(Room, Label),
    ( player_at(Room)
    -> format('  * ~w (you are here)~n', [Label])
    ; format('    ~w~n', [Label])
    ).

/* Inventory ------------------------------------------------------- */

show_inventory :-
    findall(Item, holder(Item, player), Items),
    ( Items = []
    -> nl, write('Your backpack is empty.'), nl
    ; nl,
      write('You are carrying:'), nl,
      write_held_items(Items),
      bag_weight(Total),
      format('  Total weight: ~w / 5~n', [Total])
    ),
    nl.

write_held_items([]).
write_held_items([Item|Rest]) :-
    item_label(Item, Label),
    ( item_weight(Item, Weight)
    -> format('  ~w (weight ~w)~n', [Label, Weight])
    ; format('  ~w (weight unknown)~n', [Label])
    ),
    write_held_items(Rest).

bag_weight(Total) :-
    findall(Weight,
            ( holder(Item, player),
              item_weight(Item, Weight)
            ),
            Weights),
    sum_weights(Weights, Total).

sum_weights([], 0).
sum_weights([W|Rest], Total) :-
    sum_weights(Rest, RestTotal),
    Total is RestTotal + W.

/* Status ---------------------------------------------------------- */

show_status :-
    nl,
    ( turn_left(T)
    -> format('Power remaining: ~w turns (of 30)~n', [T])
    ; write('Power remaining: unknown (state module missing)~n')
    ),
    ( alarm(A)
    -> format('Alarm level: ~w (range 0-5)~n', [A])
    ; write('Alarm level: unknown~n')
    ),
    ( current_phase(Phase)
    -> format('Enemy phase: ~w~n', [Phase])
    ; write('Enemy phase: unknown~n')
    ),
    ( bag_weight(Weight)
    -> format('Backpack weight: ~w / 5~n', [Weight])
    ; write('Backpack weight: unknown~n')
    ),
    nl.

/* Nearby adversaries ---------------------------------------------- */

show_nearby_threats :-
    player_at(PlayerRoom),
    ( argus_restored
    -> write('ARGUS systems are restored and silent.'), nl
    ; report_adversary(argus, PlayerRoom)
    ),
    report_adversary(magpie, PlayerRoom),
    !.

show_nearby_threats.

report_adversary(Agent, PlayerRoom) :-
    adversary_at(Agent, AgentRoom),
    ( AgentRoom = PlayerRoom
    -> agent_name(Agent, Name),
       format('~w is here with you!~n', [Name])
    ; path(PlayerRoom, Direction, AgentRoom)
    -> agent_name(Agent, Name),
       direction_name(Direction, DirectionLabel),
       format('You hear ~w movement to the ~w.~n',
              [Name, DirectionLabel])
    ; path(AgentRoom, Direction2, PlayerRoom)
    -> agent_name(Agent, Name),
       opposite(Direction2, BackDirection),
       direction_name(BackDirection, DirectionLabel),
       format('You hear ~w movement to the ~w.~n',
              [Name, DirectionLabel])
    ; true
    ).

agent_name(argus, 'ARGUS').
agent_name(magpie, 'Magpie').
