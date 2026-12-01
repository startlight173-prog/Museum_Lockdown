/*
 * Member 2 rule tests for take, drop, recover and use.
 * Run from the project root:
 *   swipl -q -f tests/rule_tests.pl -t halt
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

run_rule_tests :-
    run_test(take_from_same_room, test_take_from_same_room),
    run_test(take_from_wrong_room_fails, test_take_from_wrong_room_fails),
    run_test(take_over_capacity_fails, test_take_over_capacity_fails),
    run_test(drop_returns_item_to_room, test_drop_returns_item_to_room),
    run_test(recover_mask_from_magpie, test_recover_mask_from_magpie),
    run_test(access_card_unlocks_archive, test_access_card_unlocks_archive).

run_test(Name, Goal) :-
    ( Goal
    -> format('PASS: ~w~n', [Name])
    ;  format('FAIL: ~w~n', [Name])
    ).

test_take_from_same_room :-
    reset_game,
    apply_effect(set_player_at(west_gallery)),
    apply_player_action(take(aurora_mask)),
    holding(aurora_mask),
    \+ item_at(aurora_mask, west_gallery).

test_take_from_wrong_room_fails :-
    reset_game,
    \+ apply_player_action(take(access_card)),
    \+ holding(access_card).

test_take_over_capacity_fails :-
    reset_game,
    apply_effect(set_holder(access_card, player)),
    apply_effect(set_holder(uv_lamp, player)),
    apply_effect(set_holder(stabiliser, player)),
    apply_effect(set_holder(override_chip, player)),
    apply_effect(set_player_at(west_gallery)),
    \+ apply_player_action(take(aurora_mask)),
    \+ holding(aurora_mask).

test_drop_returns_item_to_room :-
    reset_game,
    apply_effect(set_player_at(security_office)),
    apply_player_action(take(access_card)),
    apply_player_action(drop(access_card)),
    item_at(access_card, security_office),
    \+ holding(access_card).

test_recover_mask_from_magpie :-
    reset_game,
    apply_effect(set_holder(aurora_mask, agent(magpie))),
    apply_effect(set_adversary_at(magpie, east_gallery)),
    apply_effect(set_player_at(east_gallery)),
    apply_player_action(take(aurora_mask)),
    holding(aurora_mask),
    \+ agent_inventory(magpie, [aurora_mask|_]).

test_access_card_unlocks_archive :-
    reset_game,
    apply_effect(set_player_at(security_office)),
    apply_effect(set_holder(access_card, player)),
    apply_player_action(use(access_card)),
    door_state(archive_door, open).
