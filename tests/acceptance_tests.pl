/*
 * Member 4 验收测试：阶段、联合目标、计划失效、重规划与端到端行为。
 *
 * 在项目根目录运行：
 *   swipl -q -f tests/acceptance_tests.pl -t halt
 */

:- use_module(library(plunit)).

m4_tests_load :-
    source_file(m4_tests_load, File),
    absolute_file_name(File, AbsoluteFile),
    file_directory_name(AbsoluteFile, TestsDir),
    file_directory_name(TestsDir, RootDir),
    atomic_list_concat([RootDir, '/', 'museum_lockdown.pl'], Entry),
    ensure_loaded(Entry),
    quiet_planner.

:- initialization(m4_tests_load, now).


/* ---------------------------- 测试辅助 ---------------------------- */

m4_fresh :-
    reset_game,
    reset_adversaries.

m4_set_alarm(Level) :-
    apply_effect(add_alarm(Level)).

m4_install_plan(Actions) :-
    retractall(active_plan(_)),
    assertz(active_plan(Actions)),
    retractall(plan_context(_, _)),
    retractall(plan_version(_)),
    assertz(plan_version(1)),
    remember_plan_observation.

m4_scenario(search) :-
    m4_fresh.
m4_scenario(interdiction) :-
    m4_fresh,
    apply_effect(set_holder(aurora_mask, player)).
m4_scenario(recovery) :-
    m4_fresh,
    apply_effect(set_holder(aurora_mask, agent(magpie))).
m4_scenario(endgame) :-
    m4_fresh,
    apply_effect(set_holder(aurora_mask, room(archive))),
    apply_effect(set_mask_saved).

m4_magpie_ready :-
    debug_set_turn_left(30).

m4_plan_actors(Plan, Actors) :-
    findall(Agent,
            ( member(Action, Plan), arg(1, Action, Agent) ),
            RawActors),
    sort(RawActors, Actors).


/* ---------------------------- 四阶段与目标 ---------------------------- */

:- begin_tests(m4_phases_and_goals).

test(initial_world_is_search) :-
    m4_fresh,
    assertion(current_phase(search)).

test(player_mask_causes_interdiction) :-
    m4_fresh,
    apply_effect(set_holder(aurora_mask, player)),
    assertion(current_phase(interdiction)).

test(magpie_mask_causes_recovery) :-
    m4_fresh,
    apply_effect(set_holder(aurora_mask, agent(magpie))),
    assertion(current_phase(recovery)).

test(saved_mask_causes_endgame) :-
    m4_scenario(endgame),
    assertion(current_phase(endgame)).

test(update_phase_records_a_real_transition) :-
    m4_fresh,
    apply_effect(set_holder(aurora_mask, player)),
    update_phase,
    assertion(observed_phase(interdiction)),
    assertion(last_phase_change(search, interdiction)).

test(each_phase_has_a_distinct_goal) :-
    m4_fresh,
    findall(Goal,
            ( member(Phase, [search, interdiction, recovery, endgame]),
              phase_goal(Phase, Goal)
            ),
            Goals),
    sort(Goals, Unique),
    assertion(length(Goals, 4)),
    assertion(length(Unique, 4)).

test(interdiction_goal_tracks_the_current_player_room) :-
    m4_scenario(interdiction),
    apply_effect(set_player_at(security_office)),
    phase_goal(interdiction, Goal),
    assertion(sub_atom(Goal, _, _, _, '(spotted security_office)')),
    assertion(sub_atom(Goal, _, _, _, '(magpie_has_mask magpie)')).

test(high_alarm_changes_search_from_patrol_to_tracking) :-
    m4_fresh,
    phase_goal(search, LowGoal),
    assertion(sub_atom(LowGoal, _, _, _, '(secured atrium)')),
    m4_set_alarm(3),
    phase_goal(search, HighGoal),
    assertion(sub_atom(HighGoal, _, _, _, '(spotted atrium)')),
    assertion(LowGoal \== HighGoal).

test(restored_argus_is_not_given_a_hostile_goal) :-
    m4_fresh,
    apply_effect(set_argus_restored),
    phase_goal(search, Goal),
    assertion(Goal == '(magpie_has_mask magpie)').

test(restored_interdiction_does_not_force_magpie_to_steal) :-
    m4_scenario(interdiction),
    apply_effect(set_player_at(security_office)),
    apply_effect(set_argus_restored),
    phase_goal(interdiction, Goal),
    assertion(sub_atom(Goal, _, _, _, '(at magpie security_office)')),
    assertion(\+ sub_atom(Goal, _, _, _, '(magpie_has_mask magpie)')).

:- end_tests(m4_phases_and_goals).


/* ---------------------------- 计划失效与重规划 ---------------------------- */

:- begin_tests(m4_obsolescence).

test(ordinary_player_move_does_not_force_replanning) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    apply_effect(set_player_at(security_office)),
    assertion(\+ plan_is_obsolete).

test(phase_change_invalidates_the_plan) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    apply_effect(set_holder(aurora_mask, player)),
    assertion(plan_obsolete_reason(phase_changed(search, interdiction))).

test(mask_move_within_search_invalidates_the_plan) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    apply_effect(set_holder(aurora_mask, room(east_gallery))),
    assertion(plan_obsolete_reason(
        mask_holder_changed(room(west_gallery), room(east_gallery)))).

test(archive_door_change_invalidates_the_plan) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    apply_effect(set_door_state(archive_door, open)),
    assertion(plan_obsolete_reason(door_changed(locked, open))).

test(crossing_alarm_threshold_invalidates_the_plan) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    m4_set_alarm(3),
    assertion(plan_obsolete_reason(alarm_threshold_crossed(low, high))).

test(alarm_change_within_the_same_band_does_not_replan) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    m4_set_alarm(1),
    assertion(\+ plan_is_obsolete).

test(argus_restoration_invalidates_the_plan) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    apply_effect(set_argus_restored),
    assertion(plan_obsolete_reason(argus_restoration_changed(false, true))).

test(illegal_next_action_invalidates_the_plan) :-
    m4_fresh,
    Action = take_mask_from_room(magpie, west_gallery),
    m4_install_plan([Action]),
    assertion(plan_obsolete_reason(invalid_action(Action))).

test(request_replan_discards_plan_and_records_reason) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    request_replan(test_reason),
    assertion(\+ active_plan(_)),
    assertion(last_replan_reason(test_reason)),
    assertion(replan_count(1)).

:- end_tests(m4_obsolescence).


/* ---------------------------- 敌人回合与端到端行为 ---------------------------- */

:- begin_tests(m4_integration).

test(advance_executes_exactly_one_plan_action) :-
    m4_fresh,
    m4_magpie_ready,
    Move = move(magpie, loading_bay, east_gallery),
    m4_install_plan([Move, wait(magpie)]),
    advance_adversaries,
    assertion(adversary_at(magpie, east_gallery)),
    assertion(active_plan([wait(magpie)])).

test(no_solution_uses_a_legal_fallback,
     [setup(disable_planner), cleanup(enable_planner)]) :-
    m4_fresh,
    m4_magpie_ready,
    advance_adversaries,
    assertion(last_replan_reason(no_solution_or_empty_plan)),
    assertion(adversary_at(magpie, east_gallery)),
    assertion(game_status(playing)).

test(terminal_state_freezes_planning_and_execution) :-
    m4_fresh,
    m4_install_plan([wait(magpie)]),
    apply_effect(set_mask_saved),
    apply_effect(set_argus_restored),
    check_end,
    assertion(game_status(won)),
    advance_adversaries,
    assertion(active_plan([wait(magpie)])),
    assertion(\+ replan_count(_)).

test(magpie_steal_player_recovery_and_escape_are_reproducible, [nondet]) :-
    m4_fresh,
    apply_effect(set_adversary_at(magpie, atrium)),
    apply_effect(set_holder(aurora_mask, player)),
    execute_action(steal_mask_from_player(magpie, player, atrium)),
    assertion(current_phase(recovery)),
    recover_mask(player, magpie, atrium),
    assertion(holder(aurora_mask, player)),
    assertion(current_phase(interdiction)),
    execute_action(steal_mask_from_player(magpie, player, atrium)),
    execute_action(move(magpie, atrium, east_gallery)),
    execute_action(move(magpie, east_gallery, loading_bay)),
    check_end,
    assertion(game_status(lost(escape))).

test(argus_tracking_can_trigger_capture, [nondet]) :-
    m4_fresh,
    apply_effect(set_player_at(security_office)),
    apply_effect(set_adversary_at(argus, atrium)),
    m4_set_alarm(4),
    execute_action(track_player(argus, atrium, security_office)),
    assertion(last_known_player(security_office)),
    check_end,
    assertion(game_status(lost(capture))).

:- end_tests(m4_integration).


/* 有 Pyperplan 时才运行：四个阶段都必须给出真实、可解的双敌人计划。 */

:- begin_tests(m4_real_planning, [condition(user:planner_available)]).

test(all_four_phase_plans_are_solvable_and_joint) :-
    forall(member(Phase, [search, interdiction, recovery, endgame]),
           ( m4_scenario(Phase),
             planner_snapshot(Snapshot),
             phase_goal(Phase, Goal),
             build_problem(Snapshot, Goal, ProblemPath),
             request_plan(ProblemPath, Plan),
             assertion(Plan \== []),
             m4_plan_actors(Plan, Actors),
             assertion(memberchk(magpie, Actors)),
             assertion(memberchk(argus, Actors))
           )).

test(replanning_increments_the_plan_version, [nondet]) :-
    m4_fresh,
    next_plan_action(_),
    assertion(plan_version(1)),
    apply_effect(set_holder(aurora_mask, player)),
    request_replan(phase_changed(search, interdiction)),
    next_plan_action(_),
    assertion(plan_version(2)).

:- end_tests(m4_real_planning).

/* 四种真实终局都通过完整 take_turn/1 回合控制器和真实 Planner。 */

:- begin_tests(m4_end_to_end, [condition(user:planner_available)]).

test(complete_game_wins_with_real_planner) :-
    start_with_seed(11),
    m4_run_actions([
        move(n),
        take(access_card),
        use(access_card),
        move(w),
        take(uv_lamp),
        take(stabiliser),
        move(e),
        use(uv_lamp),
        take(override_chip),
        use(override_chip),
        drop(uv_lamp),
        move(w),
        move(s),
        take(aurora_mask),
        move(e),
        move(e),
        move(n),
        use(stabiliser)
    ]),
    assertion(game_status(won)).

test(capture_end_to_end) :-
    m4_fresh,
    set_seed(1),
    apply_effect(set_adversary_at(argus, atrium)),
    apply_effect(set_player_at(atrium)),
    m4_set_alarm(4),
    take_turn(wait),
    assertion(game_status(lost(capture))),
    assertion(\+ take_turn(wait)).

test(escape_end_to_end) :-
    m4_fresh,
    set_seed(1),
    apply_effect(set_holder(aurora_mask, agent(magpie))),
    apply_effect(set_adversary_at(magpie, loading_bay)),
    take_turn(wait),
    assertion(game_status(lost(escape))),
    assertion(\+ take_turn(wait)).

test(power_failure_end_to_end) :-
    m4_fresh,
    set_seed(1),
    debug_set_turn_left(1),
    take_turn(wait),
    assertion(game_status(lost(power))),
    assertion(\+ take_turn(wait)).

:- end_tests(m4_end_to_end).

m4_run_actions([]).
m4_run_actions([Action|Rest]) :-
    take_turn(Action),
    m4_run_actions(Rest).

:- run_tests.
