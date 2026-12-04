/* ============================================================
   [M1] TURN AND MAP TESTS
   Owner: Member 1

   Run from the project root:

       ?- [tests/turn_tests].

   Loading the entry file also loads the current state source
   (museum_state.pl when Member 2 delivers it, otherwise the
   temporary dev/state_stub.pl).
   ============================================================ */

load_dependencies :-
    source_file(load_dependencies, File),
    absolute_file_name(File, AbsoluteFile),
    file_directory_name(AbsoluteFile, TestsDir),
    file_directory_name(TestsDir, RootDir),
    tests_join_path(RootDir, 'museum_world.pl', WorldFile),
    tests_join_path(RootDir, 'museum_lockdown.pl', MainFile),
    ensure_loaded(WorldFile),
    ensure_loaded(MainFile).

tests_join_path(Dir, Name, Path) :-
    atomic_list_concat([Dir, '/', Name], Path).

:- initialization(load_dependencies, now).

/* Static map invariants ------------------------------------------- */

:- begin_tests(world_map).

test(seven_rooms, Rooms ==
     [archive, atrium, east_gallery, loading_bay,
      restoration_lab, security_office, west_gallery]) :-
    setof(Room, user:room(Room), Rooms).

test(path_symmetry) :-
    forall((user:path(A, Direction, B),
            user:opposite(Direction, Back)),
           user:path(B, Back, A)).

test(archive_has_two_entrances) :-
    user:path(security_office, e, archive),
    user:path(east_gallery, n, archive).

test(archive_entrances_are_gated) :-
    user:gated_link(security_office, archive),
    user:gated_link(east_gallery, archive).

test(every_room_has_an_exit) :-
    forall(user:room(Room), user:path(Room, _, _)).

test(design_route_edges_exist) :-
    user:path(atrium, n, security_office),
    user:path(security_office, w, restoration_lab),
    user:path(restoration_lab, s, west_gallery),
    user:path(west_gallery, e, atrium),
    user:path(atrium, e, east_gallery),
    user:path(east_gallery, n, archive),
    user:path(archive, w, security_office).

:- end_tests(world_map).

/* Central turn loop with the temporary state stub ------------------ */

:- begin_tests(turn_loop).

test(start_then_north_moves_player, Room == security_office) :-
    user:reset_game,
    user:n,
    user:player_at(Room).

test(successful_move_consumes_one_turn, Turns == 39) :-
    user:reset_game,
    user:n,
    user:turn_left(Turns).

test(failed_move_consumes_no_turn, Turns == 40) :-
    user:reset_game,
    \+ user:take_turn(move(s)),
    user:turn_left(Turns).

test(three_starts_leave_identical_state) :-
    user:reset_game,
    user:reset_game,
    user:reset_game,
    user:player_at(atrium),
    user:turn_left(40),
    user:alarm(0).

test(fixed_seed_reproduces_world_and_plan_after_enemy_turn) :-
    with_output_to(string(_),
                   ( user:start_with_seed(42),
                     user:quiet_planner,
                     user:take_turn(move(w))
                   )),
    user:state_snapshot(FirstState),
    user:active_plan(FirstPlan),
    with_output_to(string(_),
                   ( user:start_with_seed(42),
                     user:quiet_planner,
                     user:take_turn(move(w))
                   )),
    user:state_snapshot(SecondState),
    user:active_plan(SecondPlan),
    assertion(SecondState == FirstState),
    assertion(SecondPlan == FirstPlan).

test(terminal_state_blocks_actions) :-
    user:reset_game,
    user:debug_set_turn_left(1),
    user:n,
    user:game_status(lost(power)),
    \+ user:take_turn(move(s)).

:- end_tests(turn_loop).

:- run_tests.
