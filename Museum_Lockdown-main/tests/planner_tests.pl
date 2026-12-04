/* ============================================================
   [M3] PLANNER BRIDGE TESTS
   Owner: Member 3

   Run from the project root:

       swipl -q -f tests/planner_tests.pl -t halt
   or, inside a running SWI-Prolog:

       ?- [tests/planner_tests].

   These tests exercise Member 3's own deliverables in isolation:
     * problem serialisation   (build_problem/3)
     * runtime action checks    (validate_action/1)
     * effect execution         (execute_action/1)
     * legal backup moves       (fallback_action/2)
     * robustness / no-solution (request_plan/2)
     * real Pyperplan planning  (skipped automatically when no
                                 pyperplan executable is detected)

   The world and authoritative state/rules layers are loaded so these
   tests exercise the same snapshot and effect interfaces as the game.
   ============================================================ */

:- use_module(library(plunit)).

/* ---------- dependency loading ---------------------------------- */

planner_tests_load :-
    source_file(planner_tests_load, File),
    absolute_file_name(File, AbsoluteFile),
    file_directory_name(AbsoluteFile, TestsDir),
    file_directory_name(TestsDir, RootDir),
    pt_join(RootDir, 'museum_world.pl',   WorldFile),
    pt_join(RootDir, 'museum_state.pl',   StateFile),
    pt_join(RootDir, 'museum_rules.pl',   RulesFile),
    pt_join(RootDir, 'museum_planner.pl', PlannerFile),
    ensure_loaded(WorldFile),
    ensure_loaded(StateFile),
    ensure_loaded(RulesFile),
    ensure_loaded(PlannerFile),
    quiet_planner,                 % keep test output clean
    pt_ensure_planner_executable.  /* try to find pyperplan so the
                                      conditional planning suite can run */

pt_join(Dir, Name, Path) :- atomic_list_concat([Dir, '/', Name], Path).

/* Try the automatic detection first; if that fails, probe a few common
   conda/pip install locations. Purely a convenience for running the
   suite locally - the conditional suite simply skips when nothing is
   found, so the tests never fail because Pyperplan is missing.        */
pt_ensure_planner_executable :-
    ( user:planner_available -> true
    ; pt_try_executables ).
pt_try_executables :-
    pt_candidate_executables(Cands),
    member(Exe, Cands),
    exists_file(Exe),
    user:set_planner_executable(Exe),
    user:planner_available, !.
pt_try_executables :- true.

pt_candidate_executables([
    'D:/Desktop/miniconda3/Scripts/pyperplan.exe',
    'C:/ProgramData/anaconda3/Scripts/pyperplan.exe',
    'C:/ProgramData/miniconda3/Scripts/pyperplan.exe',
    'C:/Users/Public/anaconda3/Scripts/pyperplan.exe'
]).

:- initialization(planner_tests_load, now).

/* ---------- shared world setup helpers --------------------------- */

% Put the world into a known configuration.
% Mask is one of: room(R) | player | agent(magpie)
pt_set_world(Player, Magpie, Argus, Mask, Door) :-
    retractall(player_at(_)),
    retractall(adversary_at(_, _)),
    retractall(holder(aurora_mask, _)),
    retractall(door_state(_, _)),
    retractall(event_flag(_)),
    retractall(last_known_player(_)),
    assert(player_at(Player)),
    assert(adversary_at(magpie, Magpie)),
    assert(adversary_at(argus, Argus)),
    assert(holder(aurora_mask, Mask)),
    assert(door_state(archive_door, Door)),
    ( alarm(_) -> true ; assert(alarm(0)) ),
    ( state_version(_) -> true ; assert(state_version(0)) ).

% Distinct agent names that appear as arg 1 of a planned action.
pt_plan_actors(Plan, Actors) :-
    findall(Ag, (member(A, Plan), arg(1, A, Ag)), Raw),
    sort(Raw, Actors).

% Read a whole file into a string (used to inspect serialised output).
pt_read_file(Path, Text) :-
    read_file_to_string(Path, Text, [encoding(utf8)]).

/* ============================================================
   1. SERIALISATION  (build_problem/3)
   ============================================================ */

:- begin_tests(serialisation).

test(build_problem_writes_a_file, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    assertion(exists_file(Path)).

test(serialised_problem_declares_the_domain, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    pt_read_file(Path, Text),
    assertion(sub_string(Text, _, _, _, '(:domain museum_lockdown_adversary)')),
    assertion(sub_string(Text, _, _, _, '(at magpie east_gallery)')),
    assertion(sub_string(Text, _, _, _, '(mask_in west_gallery)')),
    assertion(sub_string(Text, _, _, _, '(door_is locked)')).

test(conn_is_derived_from_the_real_map, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    pt_read_file(Path, Text),
    forall(user:path(A, _, B),
           ( format(atom(Edge), '(conn ~w ~w)', [A, B]),
             assertion(sub_string(Text, _, _, _, Edge)) )).

test(goal_is_written_verbatim, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    Goal = '(and (magpie_has_mask magpie) (secured atrium))',
    user:build_problem(Snap, Goal, Path),
    pt_read_file(Path, Text),
    assertion(sub_string(Text, _, _, _, '(magpie_has_mask magpie)')),
    assertion(sub_string(Text, _, _, _, '(secured atrium)')).

test(player_holder_serialises_as_player_has_mask, [nondet]) :-
    pt_set_world(west_gallery, east_gallery, archive, player, open),
    user:planner_snapshot(Snap),
    user:planner_goal(interdiction, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    pt_read_file(Path, Text),
    assertion(sub_string(Text, _, _, _, '(player_has_mask player)')),
    assertion(sub_string(Text, _, _, _, '(door_is open)')).

:- end_tests(serialisation).

/* ============================================================
   2. ACTION VALIDATION  (validate_action/1)
   ============================================================ */

:- begin_tests(validation).

test(move_is_legal_between_adjacent_rooms) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    assertion(user:validate_action(move(magpie, east_gallery, atrium))).

test(move_is_illegal_between_distant_rooms) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    assertion(\+ user:validate_action(move(magpie, east_gallery, west_gallery))).

test(move_is_illegal_when_agent_is_elsewhere) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    assertion(\+ user:validate_action(move(magpie, archive, security_office))).

test(take_is_legal_when_mask_in_the_same_room) :-
    pt_set_world(atrium, west_gallery, archive, room(west_gallery), locked),
    assertion(user:validate_action(take_mask_from_room(magpie, west_gallery))).

test(take_is_rejected_once_the_player_holds_the_mask) :-
    pt_set_world(atrium, west_gallery, archive, player, locked),
    assertion(\+ user:validate_action(take_mask_from_room(magpie, west_gallery))).

test(steal_is_legal_when_magpie_shares_the_players_room) :-
    pt_set_world(atrium, atrium, archive, player, locked),
    assertion(user:validate_action(steal_mask_from_player(magpie, player, atrium))).

test(steal_is_illegal_when_the_player_has_left) :-
    pt_set_world(security_office, atrium, archive, player, locked),
    assertion(\+ user:validate_action(steal_mask_from_player(magpie, player, atrium))).

test(lock_archive_only_when_the_door_is_open) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), open),
    assertion(user:validate_action(lock_archive(argus))),
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    assertion(\+ user:validate_action(lock_archive(argus))).

test(track_player_requires_the_player_in_the_target_room) :-
    pt_set_world(security_office, east_gallery, atrium, player, locked),
    assertion(user:validate_action(track_player(argus, atrium, security_office))),
    assertion(\+ user:validate_action(track_player(argus, atrium, west_gallery))).

test(patrol_requires_a_key_room_destination) :-
    pt_set_world(atrium, east_gallery, atrium, room(west_gallery), locked),
    assertion(user:validate_action(patrol(argus, atrium, east_gallery))),
    assertion(\+ user:validate_action(patrol(argus, atrium, west_gallery))).

test(escape_requires_the_exit_and_the_mask) :-
    pt_set_world(atrium, loading_bay, archive, agent(magpie), locked),
    assertion(user:validate_action(escape(magpie, loading_bay))),
    pt_set_world(atrium, loading_bay, archive, room(west_gallery), locked),
    assertion(\+ user:validate_action(escape(magpie, loading_bay))).

test(wait_is_always_legal) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    assertion(user:validate_action(wait(magpie))),
    assertion(user:validate_action(wait(argus))).

:- end_tests(validation).

/* ============================================================
   3. EXECUTION  (execute_action/1)
   Verified through Member 2's apply_effect/1 when present, else the
   development fallback. Either way the observable world must change.
   ============================================================ */

:- begin_tests(execution).

test(execute_move_relocates_the_agent, [nondet, Magpie == atrium]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:execute_action(move(magpie, east_gallery, atrium)),
    adversary_at(magpie, Magpie).

test(execute_take_gives_magpie_the_mask, [nondet, Holder == agent(magpie)]) :-
    pt_set_world(atrium, west_gallery, archive, room(west_gallery), locked),
    user:execute_action(take_mask_from_room(magpie, west_gallery)),
    holder(aurora_mask, Holder).

test(execute_steal_takes_the_mask_from_the_player, [nondet, Holder == agent(magpie)]) :-
    pt_set_world(atrium, atrium, archive, player, locked),
    user:execute_action(steal_mask_from_player(magpie, player, atrium)),
    holder(aurora_mask, Holder).

test(execute_lock_archive_locks_the_door, [nondet, Door == locked]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), open),
    user:execute_action(lock_archive(argus)),
    door_state(archive_door, Door).

test(execute_track_moves_argus_and_records_the_player, [nondet]) :-
    pt_set_world(security_office, east_gallery, archive, player, locked),
    user:execute_action(track_player(argus, archive, security_office)),
    assertion(adversary_at(argus, security_office)),
    assertion(last_known_player(security_office)).

test(execute_escape_raises_the_escape_event, [nondet]) :-
    pt_set_world(atrium, loading_bay, archive, agent(magpie), locked),
    user:execute_action(escape(magpie, loading_bay)),
    assertion(event_flag(magpie_escaped)).

:- end_tests(execution).

/* ============================================================
   4. FALLBACK  (fallback_action/2)
   A backup action must always be produced and must be legal.
   ============================================================ */

:- begin_tests(fallback).

test(fallback_moves_toward_the_mask) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:fallback_action(magpie, Action),
    assertion(user:validate_action(Action)),
    assertion(Action = move(magpie, east_gallery, _)).

test(fallback_waits_when_already_at_the_target) :-
    pt_set_world(atrium, west_gallery, archive, room(west_gallery), locked),
    user:fallback_action(magpie, Action),
    assertion(Action == wait(magpie)).

test(fallback_chases_the_player_when_they_hold_the_mask) :-
    pt_set_world(security_office, east_gallery, archive, player, locked),
    user:fallback_action(magpie, Action),
    assertion(user:validate_action(Action)).

test(argus_fallback_is_always_legal) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:fallback_action(argus, Action),
    assertion(user:validate_action(Action)).

:- end_tests(fallback).

/* ============================================================
   5. ROBUSTNESS  (request_plan/2 never crashes)
   ============================================================ */

:- begin_tests(robustness).

test(request_plan_on_a_missing_file_is_empty, Plan == []) :-
    user:request_plan('/no/such/problem.pddl', Plan).

test(request_plan_when_disabled_is_empty, [nondet, Plan == []]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    user:disable_planner,
    user:request_plan(Path, Plan),
    user:enable_planner.

test(enemy_phase_performs_a_legal_step_without_crashing) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    retractall(game_status(_)),
    assert(game_status(playing)),
    user:invalidate_plan,
    assertion(catch(user:enemy_phase, _, fail)).

:- end_tests(robustness).

/* ============================================================
   6. REAL PLANNING  (conditional: skipped if no pyperplan)
   ============================================================ */

:- begin_tests(planning, [condition(user:planner_available)]).

test(default_problem_is_solvable) :-
    user:plan_from_default(Plan),
    assertion(is_list(Plan)),
    assertion(Plan \== []),
    length(Plan, N),
    assertion(N > 0).

test(plan_only_uses_known_actions) :-
    user:plan_from_default(Plan),
    forall(member(A, Plan),
           ( functor(A, Name, Arity),
             assertion(Arity >= 1),
             assertion(user:known_action_name(Name)) )).

test(search_plan_uses_both_actors, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    user:request_plan(Path, Plan),
    assertion(Plan \== []),
    pt_plan_actors(Plan, Actors),
    assertion(memberchk(magpie, Actors)),
    assertion(memberchk(argus, Actors)).

test(planned_actions_validate_at_the_start_of_the_plan, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    user:request_plan(Path, [First|_]),
    assertion(user:validate_action(First)).

test(unsolvable_problem_never_reuses_stale_solution, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:build_problem(Snap, '(secured atrium)', Path),
    user:request_plan(Path, FirstPlan),
    assertion(FirstPlan \== []),
    user:build_problem(Snap, '(and (door_is locked) (door_is open))', Path),
    user:request_plan(Path, SecondPlan),
    assertion(SecondPlan == []).

test(repeated_requests_are_reproducible, [nondet]) :-
    pt_set_world(atrium, east_gallery, archive, room(west_gallery), locked),
    user:planner_snapshot(Snap),
    user:planner_goal(search, Snap, Goal),
    user:build_problem(Snap, Goal, Path),
    findall(Plan,
            ( between(1, 4, _), user:request_plan(Path, Plan) ),
            Plans),
    sort(Plans, UniquePlans),
    assertion(UniquePlans = [_]).

:- end_tests(planning).

:- run_tests.
