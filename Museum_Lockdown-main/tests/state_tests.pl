/*
 * Member 2 state-invariant tests.
 * Run from the project root:
 *   swipl -q -f tests/state_tests.pl -t halt
 */

load_dependencies :-
    source_file(load_dependencies, File),
    absolute_file_name(File, AbsoluteFile),
    file_directory_name(AbsoluteFile, TestsDir),
    file_directory_name(TestsDir, RootDir),
    tests_join_path(RootDir, 'museum_lockdown.pl', MainFile),
    ensure_loaded(MainFile).

tests_join_path(Dir, Name, Path) :-
    atomic_list_concat([Dir, '/', Name], Path).

:- initialization(load_dependencies, now).

run_state_tests :-
    run_test(reset_state_is_fresh, test_reset_state_is_fresh),
    run_test(each_item_has_one_holder, test_each_item_has_one_holder),
    run_test(take_removes_room_position, test_take_removes_room_position),
    run_test(snapshot_after_reset, test_snapshot_after_reset).

run_test(Name, Goal) :-
    ( Goal
    -> format('PASS: ~w~n', [Name])
    ;  format('FAIL: ~w~n', [Name])
    ).

test_reset_state_is_fresh :-
    reset_game,
    player_at(atrium),
    adversary_at(argus, archive),
    game_status(playing),
    turn_left(40),
    alarm(0),
    holder(aurora_mask, room(west_gallery)).

test_each_item_has_one_holder :-
    reset_game,
    findall(Item, holder(Item, _), Items),
    length(Items, 5),
    sort(Items, Sorted),
    length(Sorted, 5).

test_take_removes_room_position :-
    reset_game,
    apply_effect(set_player_at(west_gallery)),
    apply_player_action(take(aurora_mask)),
    holding(aurora_mask),
    \+ item_at(aurora_mask, west_gallery),
    state_version(Version),
    Version > 0.

test_snapshot_after_reset :-
    reset_game,
    state_snapshot(snapshot(
        atrium,
        east_gallery,
        archive,
        room(west_gallery),
        locked,
        0,
        40,
        false,
        false,
        false,
        search,
        playing,
        0
    )).

:- run_state_tests.
