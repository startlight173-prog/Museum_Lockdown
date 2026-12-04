/*
 * Museum Lockdown - Member 4 动态敌人、阶段与重规划。
 *
 * 本文件决定“什么时候需要新计划”。PDDL 的生成、求解和动作执行仍由
 * museum_planner.pl 负责，世界状态只能由 Member 2 的 apply_effect/1 修改。
 */

:- dynamic
    observed_phase/1,
    last_phase_change/2,
    plan_observation/3,       % 计划版本、生成时的世界版本、相关状态签名
    last_replan_reason/1,
    replan_count/1.


/* -------------------------------------------------------------------------
 * 四个阶段：只从当前事实推导，不另存一份可能过期的 current_phase 事实。
 * ---------------------------------------------------------------------- */

current_phase(recovery) :-
    holder(aurora_mask, agent(magpie)),
    !.

current_phase(endgame) :-
    mask_saved,
    !.

current_phase(interdiction) :-
    holder(aurora_mask, player),
    !.

current_phase(search).

update_phase :-
    current_phase(NewPhase),
    ( observed_phase(OldPhase), OldPhase \== NewPhase
    -> retractall(last_phase_change(_, _)),
       assertz(last_phase_change(OldPhase, NewPhase))
    ; true
    ),
    retractall(observed_phase(_)),
    assertz(observed_phase(NewPhase)).


/* -------------------------------------------------------------------------
 * 每个阶段给出不同的联合 PDDL Goal。
 * ARGUS 已恢复时，不再要求它执行任何敌对动作。
 * ---------------------------------------------------------------------- */

phase_goal(Phase, Goal) :-
    argus_restored,
    !,
    restored_phase_goal(Phase, Goal).

phase_goal(search, Goal) :-
    alarm_strategy_band(high),
    !,
    player_location(Player),
    format(atom(Goal),
           '(and (magpie_has_mask magpie) (spotted ~w))',
           [Player]).
phase_goal(search, '(and (magpie_has_mask magpie) (secured atrium))').

phase_goal(interdiction, Goal) :-
    player_location(Player),
    format(atom(Goal),
           '(and (magpie_has_mask magpie) (spotted ~w) (door_is locked))',
           [Player]).

phase_goal(recovery, '(and (escaped magpie) (secured east_gallery))').

phase_goal(endgame,
           '(and (secured security_office) (at magpie security_office))').

restored_phase_goal(search, '(magpie_has_mask magpie)').
restored_phase_goal(interdiction, Goal) :-
    player_location(Player),
    format(atom(Goal), '(at magpie ~w)', [Player]).
restored_phase_goal(recovery, '(escaped magpie)').
restored_phase_goal(endgame, '(at magpie security_office)').

player_location(Player) :-
    ( player_at(Room) -> Player = Room ; Player = atrium ).

% 警报 3 是巡逻与追踪之间的策略阈值。
alarm_strategy_band(Band) :-
    ( alarm(Level) -> true ; Level = 0 ),
    ( Level >= 3 -> Band = high ; Band = low ).


/* -------------------------------------------------------------------------
 * 计划失效检测。
 *
 * state_version 用来记录观察时的世界版本；是否必须重规划则由下面的相关
 * 状态签名决定。因此普通移动或只扣回合不会造成无条件重规划。
 * ---------------------------------------------------------------------- */

plan_is_obsolete :-
    plan_obsolete_reason(_).

plan_obsolete_reason(malformed_plan(Plan)) :-
    active_plan(Plan),
    \+ is_list(Plan),
    !.

plan_obsolete_reason(invalid_action(Action)) :-
    active_plan([Action|_]),
    \+ valid_planned_action(Action),
    !.

plan_obsolete_reason(Reason) :-
    active_plan([_|_]),
    current_plan_version(PlanVersion),
    ( plan_observation(PlanVersion, _ObservedWorldVersion, OldSignature)
    -> relevant_signature(NewSignature),
       signature_change(OldSignature, NewSignature, Reason)
    ; remember_plan_observation,
      fail
    ).

relevant_signature(signature(Phase, MaskHolder, Door, Restored, AlarmBand)) :-
    current_phase(Phase),
    ( holder(aurora_mask, Holder) -> MaskHolder = Holder ; MaskHolder = none ),
    ( door_state(archive_door, State) -> Door = State ; Door = locked ),
    ( argus_restored -> Restored = true ; Restored = false ),
    alarm_strategy_band(AlarmBand).

signature_change(signature(Old, _, _, _, _), signature(New, _, _, _, _),
                 phase_changed(Old, New)) :-
    Old \== New, !.
signature_change(signature(_, Old, _, _, _), signature(_, New, _, _, _),
                 mask_holder_changed(Old, New)) :-
    Old \== New, !.
signature_change(signature(_, _, Old, _, _), signature(_, _, New, _, _),
                 door_changed(Old, New)) :-
    Old \== New, !.
signature_change(signature(_, _, _, Old, _), signature(_, _, _, New, _),
                 argus_restoration_changed(Old, New)) :-
    Old \== New, !.
signature_change(signature(_, _, _, _, Old), signature(_, _, _, _, New),
                 alarm_threshold_crossed(Old, New)) :-
    Old \== New.

remember_plan_observation :-
    current_plan_version(PlanVersion),
    ( state_version(WorldVersion) -> true ; WorldVersion = 0 ),
    relevant_signature(Signature),
    retractall(plan_observation(_, _, _)),
    assertz(plan_observation(PlanVersion, WorldVersion, Signature)).

current_plan_version(Version) :-
    ( plan_version(Current) -> Version = Current ; Version = 0 ).

valid_planned_action(Action) :-
    catch(validate_action(Action), _, fail).


/* -------------------------------------------------------------------------
 * 重规划与敌人回合。每次调用最多执行一个联合计划动作。
 * ---------------------------------------------------------------------- */

request_replan(Reason) :-
    ( current_predicate(invalidate_plan/0) -> invalidate_plan ; true ),
    retractall(plan_observation(_, _, _)),
    record_replan_reason(Reason),
    ( replan_count(Count) -> true ; Count = 0 ),
    NextCount is Count + 1,
    retractall(replan_count(_)),
    assertz(replan_count(NextCount)).

record_replan_reason(Reason) :-
    retractall(last_replan_reason(_)),
    assertz(last_replan_reason(Reason)).

advance_adversaries :-
    game_status(playing),
    !,
    ( catch(advance_adversaries_body, Error, handle_adversary_error(Error))
    -> true
    ; handle_adversary_error(unexpected_failure)
    ).
advance_adversaries.

advance_adversaries_body :-
    update_phase,
    ( plan_obsolete_reason(Reason) -> request_replan(Reason) ; true ),
    ( next_plan_action(Action)
    -> remember_plan_observation,
       ( valid_planned_action(Action)
       -> ( actor_ready_for_action(Action)
          -> pop_plan_action(Action),
             execute_action(Action)
          ; action_actor(Action, Actor),
            execute_action(wait(Actor))
          )
       ; request_replan(invalid_action(Action)),
         perform_fallback
       )
    ; record_replan_reason(no_solution_or_empty_plan),
      perform_fallback
    ).

pop_plan_action(Action) :-
    active_plan([Action|Rest]),
    !,
    retractall(active_plan(_)),
    assertz(active_plan(Rest)).

perform_fallback :-
    current_phase(Phase),
    primary_fallback_agent(Phase, Agent),
    ( actor_ready_for_agent(Agent),
      catch(fallback_action(Agent, Action), _, fail),
      valid_planned_action(Action)
    -> execute_action(Action)
    ; execute_action(wait(Agent))
    ).

action_actor(Action, Actor) :-
    functor(Action, _, 1),
    !,
    arg(1, Action, Actor).
action_actor(Action, Actor) :-
    arg(1, Action, Actor).

actor_ready_for_action(Action) :-
    action_actor(Action, Actor),
    actor_ready_for_agent(Actor).

actor_ready_for_agent(argus).
actor_ready_for_agent(magpie) :-
    current_phase(interdiction),
    turn_left(T),
    0 is T mod 3.
actor_ready_for_agent(magpie) :-
    current_phase(recovery),
    turn_left(T),
    0 is T mod 2.
actor_ready_for_agent(magpie) :-
    turn_left(T),
    0 is T mod 3.

primary_fallback_agent(interdiction, argus).
primary_fallback_agent(endgame, argus).
primary_fallback_agent(_, magpie).

handle_adversary_error(Error) :-
    record_replan_reason(planner_error(Error)),
    catch(perform_fallback, _, true).


/* -------------------------------------------------------------------------
 * 重置与展示辅助。
 * ---------------------------------------------------------------------- */

reset_adversaries :-
    ( current_predicate(planner_reset/0) -> planner_reset ; true ),
    retractall(observed_phase(_)),
    retractall(last_phase_change(_, _)),
    retractall(plan_observation(_, _, _)),
    retractall(last_replan_reason(_)),
    retractall(replan_count(_)),
    update_phase.

show_adversary_dynamics :-
    current_phase(Phase),
    phase_goal(Phase, Goal),
    current_plan_version(Version),
    format('Phase: ~w~nGoal: ~w~nPlan version: ~w~n', [Phase, Goal, Version]),
    ( active_plan(Actions) -> format('Remaining plan: ~q~n', [Actions])
    ; write('Remaining plan: <none>'), nl
    ),
    ( last_replan_reason(Reason) -> format('Last replan reason: ~q~n', [Reason])
    ; true
    ).
