/* ============================================================
   MUSEUM LOCKDOWN: THE AURORA MASK
   [M1] ENTRY POINT, PLAYER COMMANDS AND CENTRAL TURN LOOP
   Owner: Member 1

   Consult this file in SWI-Prolog to start the game:

       ?- [museum_lockdown].
       ?- start.

   The entry point resolves its own directory, so it also works
   when SWI-Prolog is started in another working directory.

   Interface contract (see Museum_Lockdown_Team_Roles_Final.md):
     - apply_player_action/1   Member 2
     - consume_turn/0          Member 2
     - random_event/0          Member 2
     - check_end/0             Member 2
     - update_phase/0          Member 4
     - advance_adversaries/0   Member 4
     - reset_adversaries/0     Member 4

   Until Member 2 delivers museum_state.pl, the entry file loads
   dev/state_stub.pl so movement and the UI can be tested.
   ============================================================ */

:- initialization(museum_lockdown_init).

/* Load the Member 1 static files and whatever state source exists. */

museum_lockdown_init :-
    entry_directory(Dir),
    join_path(Dir, 'museum_world.pl', WorldFile),
    ensure_loaded(WorldFile),
    join_path(Dir, 'museum_ui.pl', UiFile),
    ensure_loaded(UiFile),
    load_state_source(Dir),
    load_planner_source(Dir),
    load_adversary_source(Dir).        % [M4] phases, obsolescence and replanning

entry_directory(Dir) :-
    ( source_file(museum_lockdown_init, File)
    -> absolute_file_name(File, AbsoluteFile),
       file_directory_name(AbsoluteFile, Dir)
    ; Dir = '.'
    ).

load_state_source(Dir) :-
    join_path(Dir, 'museum_state.pl', StateFile),
    join_path(Dir, 'museum_rules.pl', RulesFile),
    join_path(Dir, 'dev/state_stub.pl', StubFile),
    ( exists_file(StateFile)
    -> consult(StateFile)
    ; exists_file(StubFile)
    -> consult(StubFile)
    ; format(user_error,
             'WARNING: museum_state.pl not found; game state is unavailable.~n',
             [])
    ),
    ( exists_file(RulesFile)
    -> consult(RulesFile)
    ; true
    ).

join_path(Dir, Name, Path) :-
    atomic_list_concat([Dir, '/', Name], Path).

/* [M3] Load the planner bridge (build_problem/3, request_plan/2,
   validate_action/1, execute_action/1 and fallback_action/2).       */
load_planner_source(Dir) :-
    join_path(Dir, 'museum_planner.pl', PlannerFile),
    ( exists_file(PlannerFile)
    -> consult(PlannerFile)
    ; true
    ).

/* [M4] Load phase goals and the adversary turn controller after M3. */
load_adversary_source(Dir) :-
    join_path(Dir, 'museum_adversaries.pl', AdversaryFile),
    ( exists_file(AdversaryFile)
    -> consult(AdversaryFile)
    ; true
    ).

/* Game session ------------------------------------------------------ */

start :-
    ( current_predicate(reset_game/0)
    -> reset_game,
       call_if_available(reset_adversaries),
       intro_banner,
       instructions,
       show_status,
       show_room
    ; write('Game state is not available yet.'), nl,
      write('Member 2 must deliver museum_state.pl before the game can start.'), nl
    ).

start_with_seed(Seed) :-
    call_if_available(set_seed(Seed)),
    start.

call_if_available(Goal) :-
    functor(Goal, Name, Arity),
    ( current_predicate(Name/Arity)
    -> call(Goal)
    ; format(user_error, 'WARNING: ~q is not available yet.~n', [Goal])
    ).

quit :-
    nl,
    write('This game session has ended.'), nl,
    write('Use start. to play again or halt. to leave SWI-Prolog.'), nl.

/* Movement commands -------------------------------------------------- */

n :- go(n).
s :- go(s).
e :- go(e).
w :- go(w).

go(Direction) :-
    take_turn(move(Direction)),
    ( game_status(playing)
    -> show_room
    ; true
    ).

/* Item and waiting commands ------------------------------------------ */

take(Item) :-
    take_turn(take(Item)).

drop(Item) :-
    take_turn(drop(Item)).

use(Item) :-
    take_turn(use(Item)).

wait :-
    take_turn(wait).

/* Lookup commands (never consume a turn) ------------------------------ */

look :-
    show_room.

map :-
    print_map.

inventory :-
    show_inventory.

status :-
    show_status.

/* Central turn controller ----------------------------------------------

   This is the single place where a complete player turn happens.
   The order matches Section 8.1 of Museum_Lockdown_Team_Roles_Final.md.
   No world-changing command may bypass take_turn/1.
   ---------------------------------------------------------------------- */

take_turn(Action) :-
    game_status(playing),
    apply_player_action(Action),
    update_phase,
    check_end,
    run_post_action_phase,
    !.

take_turn(_) :-
    game_status(Status),
    Status \= playing,
    !,
    write('The game has already ended. Use start. to play again.'), nl,
    fail.

run_post_action_phase :-
    ( game_status(playing)
    -> consume_turn,
       random_event,
       check_end,
       ( game_status(playing)
       -> advance_adversaries,
          update_phase,
          check_end
       ; true
       )
    ; true
    ).
