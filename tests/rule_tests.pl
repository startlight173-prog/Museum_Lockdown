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
    run_test(duplicate_take_fails, test_duplicate_take_fails),
    run_test(capacity_at_five_rejects_extra, test_capacity_at_five_rejects_extra),
    run_test(drop_returns_item_to_room, test_drop_returns_item_to_room),
    run_test(recover_mask_from_magpie, test_recover_mask_from_magpie),
    run_test(access_card_unlocks_archive, test_access_card_unlocks_archive),
    run_test(uv_lamp_reveals_chip, test_uv_lamp_reveals_chip),
    run_test(stabiliser_secures_mask, test_stabiliser_secures_mask),
    run_test(override_chip_restores_argus, test_override_chip_restores_argus),
    run_test(complete_action_route_can_win, test_complete_action_route_can_win),
    run_test(partial_state_keeps_playing, test_partial_state_keeps_playing),
    run_test(full_win_requires_both, test_full_win_requires_both),
    run_test(saved_mask_cannot_be_taken_again, test_saved_mask_cannot_be_taken_again),
    run_test(capture_loss, test_capture_loss),
    run_test(escape_loss, test_escape_loss).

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

test_duplicate_take_fails :-
    reset_game,
    apply_effect(set_player_at(security_office)),
    apply_player_action(take(access_card)),
    \+ apply_player_action(take(access_card)),
    inventory(Items),
    length(Items, 1).

test_capacity_at_five_rejects_extra :-
    reset_game,
    apply_effect(set_holder(stabiliser, player)),
    apply_effect(set_holder(aurora_mask, player)),
    apply_effect(set_holder(access_card, player)),
    inventory_weight(5),
    \+ can_carry(uv_lamp).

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

test_uv_lamp_reveals_chip :-
    reset_game,
    apply_effect(set_player_at(security_office)),
    apply_effect(set_holder(uv_lamp, player)),
    apply_player_action(use(uv_lamp)),
    chip_visible(true).

test_stabiliser_secures_mask :-
    reset_game,
    apply_effect(set_door_state(archive_door, open)),
    apply_effect(set_player_at(archive)),
    apply_effect(set_holder(stabiliser, player)),
    apply_effect(set_holder(aurora_mask, player)),
    apply_player_action(use(stabiliser)),
    mask_saved,
    holder(aurora_mask, room(archive)),
    \+ holder(stabiliser, _).

test_override_chip_restores_argus :-
    reset_game,
    apply_effect(set_chip_visible(true)),
    apply_effect(set_player_at(security_office)),
    apply_effect(set_holder(override_chip, player)),
    apply_player_action(use(override_chip)),
    argus_restored,
    \+ holder(override_chip, _).

test_complete_action_route_can_win :-
    reset_game,
    maplist(apply_player_action,
            [ move(n), take(access_card), use(access_card), drop(access_card),
              move(w), take(uv_lamp), take(stabiliser), move(e),
              use(uv_lamp), take(override_chip), use(override_chip)
            ]),
    check_end,
    game_status(playing),
    maplist(apply_player_action,
            [ move(s), move(w), take(aurora_mask),
              move(n), move(e), move(e), use(stabiliser)
            ]),
    check_end,
    game_status(won).

test_partial_state_keeps_playing :-
    reset_game,
    apply_effect(set_mask_saved),
    check_end,
    game_status(playing).

test_full_win_requires_both :-
    reset_game,
    apply_effect(set_mask_saved),
    apply_effect(set_argus_restored),
    check_end,
    game_status(won).

test_saved_mask_cannot_be_taken_again :-
    reset_game,
    apply_effect(set_mask_saved),
    apply_effect(set_player_at(archive)),
    apply_effect(set_holder(aurora_mask, room(archive))),
    \+ apply_player_action(take(aurora_mask)),
    holder(aurora_mask, room(archive)).

test_capture_loss :-
    reset_game,
    apply_effect(set_player_at(archive)),
    apply_effect(set_adversary_at(argus, archive)),
    apply_effect(add_alarm(4)),
    check_end,
    game_status(lost(capture)).

test_escape_loss :-
    reset_game,
    apply_effect(set_holder(aurora_mask, agent(magpie))),
    apply_effect(set_adversary_at(magpie, loading_bay)),
    check_end,
    game_status(lost(escape)).

:- run_rule_tests.
