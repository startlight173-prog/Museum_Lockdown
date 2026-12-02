/* ============================================================
   MUSEUM LOCKDOWN: THE AURORA MASK
   [M3] PDDL / PLANNER BRIDGE, ACTION VALIDATION AND EXECUTION
   Owner: Member 3

   This module owns "how a plan is correctly generated and run".
   It does NOT decide when the game should switch plans (that is
   Member 4's phase logic); it only reacts to the phase/goal it is
   given and to a plan becoming empty or illegal.

   Public interface (see Museum_Lockdown_Team_Roles_Final.md §7):
     enemy_phase/0        standalone M3 compatibility entry
                          (Member 1's main loop calls M4 advance_adversaries/0)
     build_problem/3      (+Snapshot, +GoalPDDL, -ProblemPath)
     request_plan/2       (+ProblemPath, -Actions)
     validate_action/1    (+Action)  runtime legality check
     execute_action/1     (+Action)  applies via apply_effect/1
     fallback_action/2    (+Agent, -Action)  legal backup move
     next_plan_action/1   (-Action)  peek for Member 4's own loop
     invalidate_plan/0    drop the cached plan (Member 4 hook)

   ------------------------------------------------------------
   COORDINATION CONTRACTS (frozen by Member 3)
   ------------------------------------------------------------
   * Member 2 (state):
       - state facts are read directly here (player_at/1,
         adversary_at/2, holder/2, door_state/2, alarm/1,
         current_phase/1, state_version/1).
       - Effects are handed to Member 2's apply_effect/1 using
         Member 2's own vocabulary (verified against museum_state.pl):
             set_adversary_at(Agent, Room)
             set_holder(aurora_mask, Holder) % room(R)|player|agent(magpie)
             set_door_state(archive_door, State)
             set_last_known_player(Room)
             set_flag(Name)
         If apply_effect/1 is absent or fails, a clearly-marked
         DEVELOPMENT FALLBACK (m3_dev_apply/1) applies the effect
         so the game still runs before Member 2 delivers. It is
         bypassed automatically once apply_effect/1 works.
   * Member 4 (dynamics):
       - phase_goal/2 is used for the goal when present, else a
         built-in default goal per phase is used.
       - plan_is_obsolete/0 forces a re-plan when present.
       - current_phase/1 supplies the phase (also stubbed by M1).

   The planner never crashes the turn loop: every external call is
   guarded, and if Pyperplan is missing / times out / finds no
   solution, a legal fallback action is executed instead.
   ============================================================ */

:- use_module(library(lists)).
:- use_module(library(apply)).
:- use_module(library(time)).        % time_out/3 (planner timeout)

/* ---------- Member 3 dynamic facts (plan cache + config) ----- */
:- dynamic
    active_plan/1,        % list of remaining planner actions
    plan_version/1,       % increments on every re-plan
    plan_context/2,       % (Phase, MaskHolder) the plan was built for
    planner_executable/1, % 'auto' or an explicit path
    planner_timeout_ms/1,
    planner_enabled/1,
    planner_verbose/1.

/* ---------- Shared world facts (owned by Member 2) -----------
   Declared dynamic here only so that reading them never raises an
   existence error even if this file is consulted on its own. The
   real owner is Member 2; re-declaring dynamic is harmless.       */
:- dynamic
    player_at/1,
    adversary_at/2,
    holder/2,
    door_state/2,
    turn_left/1,
    alarm/1,
    chip_visible/1,
    last_known_player/1,
    event_flag/1,
    state_version/1,
    game_status/1,
    mask_saved/0,
    argus_restored/0,
    argus_contact/0.

/* Static map knowledge used only by the planner's own reasoning. */
:- dynamic key_room/1, exit_room/1, static_edge/2.

key_room(atrium).
key_room(east_gallery).
key_room(security_office).

exit_room(loading_bay).

/* Undirected museum graph, mirrored from museum_world.pl path/3.
   Used as a safety net when path/3 is not loaded.                 */
static_edge(atrium, security_office).
static_edge(security_office, atrium).
static_edge(atrium, west_gallery).
static_edge(west_gallery, atrium).
static_edge(atrium, east_gallery).
static_edge(east_gallery, atrium).
static_edge(east_gallery, loading_bay).
static_edge(loading_bay, east_gallery).
static_edge(east_gallery, archive).
static_edge(archive, east_gallery).
static_edge(west_gallery, restoration_lab).
static_edge(restoration_lab, west_gallery).
static_edge(restoration_lab, security_office).
static_edge(security_office, restoration_lab).
static_edge(security_office, archive).
static_edge(archive, security_office).

/* ============================================================
   0. CONFIGURATION
   ============================================================ */

:- ( planner_executable(_) -> true ; assert(planner_executable(auto)) ).
:- ( planner_timeout_ms(_) -> true ; assert(planner_timeout_ms(8000)) ).
:- ( planner_enabled(_)   -> true ; assert(planner_enabled(true)) ).
:- ( planner_verbose(_)   -> true ; assert(planner_verbose(true)) ).

%% set_planner_executable(+PathOrAuto)
%  Point the bridge at a pyperplan executable, e.g.
%  ?- set_planner_executable('C:/ProgramData/anaconda3/Scripts/pyperplan.exe').
set_planner_executable(Path) :-
    retractall(planner_executable(_)),
    assert(planner_executable(Path)).

set_planner_timeout(Ms) :-
    retractall(planner_timeout_ms(_)),
    assert(planner_timeout_ms(Ms)).

enable_planner  :- retractall(planner_enabled(_)), assert(planner_enabled(true)).
disable_planner :- retractall(planner_enabled(_)), assert(planner_enabled(false)).
verbose_planner :- retractall(planner_verbose(_)), assert(planner_verbose(true)).
quiet_planner   :- retractall(planner_verbose(_)), assert(planner_verbose(false)).

/* Resolve this file's own directory so the bridge works no matter
   which working directory SWI-Prolog was started from.            */
planner_dir(Dir) :-
    source_file(m3_anchor, File),
    absolute_file_name(File, Abs),
    file_directory_name(Abs, Dir).
m3_anchor.

join(Dir, Name, Path) :- atomic_list_concat([Dir, '/', Name], Path).

domain_path(P)           :- planner_dir(D), join(D, 'adversary_domain.pddl', P).
default_problem_path(P)  :- planner_dir(D), join(D, 'adversary_problem.pddl', P).
generated_problem_path(P):- planner_dir(D), join(D, 'adversary_problem_generated.pddl', P).

/* Candidate executables, most specific first. */
candidate_planner_executables(Cands) :-
    ( getenv('USERPROFILE', UP)
    -> atom_concat(UP, '/anaconda3/Scripts/pyperplan.exe', UserConda),
       atom_concat(UP, '/AppData/Local/Programs/Python/Scripts/pyperplan.exe', UserPy)
    ; UserConda = '', UserPy = '' ),
    Raw = [ 'pyperplan',
            'pyperplan.exe',
            'C:/ProgramData/anaconda3/Scripts/pyperplan.exe',
            'C:/ProgramData/miniconda3/Scripts/pyperplan.exe',
            UserConda,
            UserPy ],
    exclude(empty_atom_, Raw, Cands).
empty_atom_('').

planner_executable_path(Exe) :-
    planner_executable(E), E \== auto, !,
    resolve_exe_(E, Exe).
planner_executable_path(Exe) :-
    candidate_planner_executables(Cands),
    ( first_existing_executable(Cands, Found) -> resolve_exe_(Found, Exe)
    ; find_on_path('pyperplan', Full)        -> Exe = Full
    ; Exe = 'pyperplan' ).

resolve_exe_(E, Exe) :-
    ( exists_file(E)            -> Exe = E
    ; find_on_path(E, Full)     -> Exe = Full
    ; Exe = E ).

first_existing_executable([E|_], E) :- executable_present(E), !.
first_existing_executable([_|Rest], E) :- first_existing_executable(Rest, E).

executable_present(E) :- atom(E), E \== '', exists_file(E), !.
executable_present(E) :- atom(E), E \== '', find_on_path(E, _).

/* Search the OS PATH for a bare command name (Windows ';' / Unix ':'). */
find_on_path(Name, Full) :-
    atom(Name), \+ sub_atom(Name, _, _, _, '/'),
    getenv('PATH', PathVar),
    path_sep_(Sep),
    atomic_list_concat(Dirs, Sep, PathVar),
    member(Dir, Dirs),
    Dir \== '',
    atom_concat(Dir, '/', Base),
    ( atom_concat(Base, Name, Cand), exists_file(Cand) -> Full = Cand
    ; atom_concat(Base, Name, Cand0), atom_concat(Cand0, '.exe', CandExe),
      exists_file(CandExe) -> Full = CandExe
    ), !.
find_on_path(_, _) :- fail.

path_sep_(Sep) :-
    ( current_prolog_flag(unix, true) -> Sep = ':' ; Sep = ';' ).

%% planner_available is semidet.
%  True when a real planning run is possible (runner + domain + exe).
planner_available :-
    planner_enabled(true),
    ensure_runner_loaded,
    current_predicate(run_pyperplan_soln/4),
    domain_path(D), exists_file(D),
    planner_executable_path(Exe),
    executable_present(Exe).

ensure_runner_loaded :-
    current_predicate(run_pyperplan_soln/4), !.
ensure_runner_loaded :-
    planner_dir(D),
    join(D, 'pyperplan_runner.pl', Runner),
    ( exists_file(Runner)
    -> catch(use_module(Runner), E, report_planner_error(runner_load(E)))
    ; report_planner_error(runner_missing) ).

/* ============================================================
   1. WORLD SNAPSHOT  (read-only; equivalent to Member 2's
      state_snapshot/1 and swappable with it)
   ============================================================ */

%% planner_snapshot(-Snapshot)
%  Snapshot = state(Player, Magpie, Argus, MaskHolder, Door, Alarm, Phase, Version)
planner_snapshot(state(Player, Magpie, Argus, Mask, Door, Alarm, Phase, Version)) :-
    ( player_at(P)              -> Player  = P ; Player  = atrium ),
    ( adversary_at(magpie, M)   -> Magpie  = M ; Magpie  = east_gallery ),
    ( adversary_at(argus, A)    -> Argus   = A ; Argus   = archive ),
    ( holder(aurora_mask, H)    -> Mask    = H ; Mask    = room(west_gallery) ),
    ( door_state(archive_door, D) -> Door  = D ; Door    = locked ),
    ( alarm(L)                  -> Alarm   = L ; Alarm   = 0 ),
    current_phase_hook(Phase),
    ( state_version(V)          -> Version = V ; Version = 0 ).

current_phase_hook(Phase) :-
    ( current_predicate(current_phase/1), current_phase(P0) -> Phase = P0
    ; Phase = search ).

mask_holder_now(K) :-
    ( holder(aurora_mask, H) -> K = H ; K = none ).

/* ============================================================
   2. GOALS  (Member 4 owns phase_goal/2; M3 provides defaults)
   ============================================================ */

planner_goal(Phase, Snap, Goal) :-
    ( current_predicate(phase_goal/2),
      catch(phase_goal(Phase, Goal0), _, fail),
      nonvar(Goal0)
    -> Goal = Goal0
    ; default_phase_goal(Phase, Snap, Goal) ).

/* Each default goal forces BOTH actors and, across the four phases,
   exercises all seven PDDL actions:
     search       -> move, patrol(secured), take_mask_from_room
     interdiction -> move, track_player(spotted), lock_archive,
                     steal_mask_from_player
     recovery     -> move, patrol(secured), escape
     endgame      -> move, patrol(secured)
   (secured ?r) is only achievable by the guard's patrol and
   (spotted ?r) only by the guard's track_player, which is what makes
   ARGUS indispensable in the joint plan (dual-actor guarantee).     */
default_phase_goal(search, _, '(and (magpie_has_mask magpie) (secured atrium))').
default_phase_goal(interdiction, state(Player, _, _, _, _, _, _, _), Goal) :-
    format(atom(Goal),
           '(and (magpie_has_mask magpie) (spotted ~w) (door_is locked))',
           [Player]).
default_phase_goal(recovery, _, '(and (escaped magpie) (secured east_gallery))').
default_phase_goal(endgame, _, '(and (secured security_office) (at magpie security_office))').
default_phase_goal(_, _, '(and (magpie_has_mask magpie) (secured atrium))').

/* ============================================================
   3. PROBLEM SERIALISATION   build_problem/3
   ============================================================ */

%% build_problem(+Snapshot, +GoalPDDL, -ProblemPath)
build_problem(Snapshot, Goal, ProblemPath) :-
    generated_problem_path(ProblemPath),
    serialize_problem(Snapshot, Goal, Text),
    write_text_file(ProblemPath, Text).

serialize_problem(state(Player, Magpie, Argus, Mask, Door, _Alarm, _Phase, _V), Goal, Text) :-
    room_objects(Rooms),
    atomic_list_concat(Rooms, ' ', RoomsStr),
    format(atom(RoomsLine), '    ~w - room', [RoomsStr]),
    conn_pairs(Pairs),
    maplist(conn_line, Pairs, ConnLines),
    mask_init_lines(Mask, MaskLines),
    door_init_line(Door, DoorLine),
    format(atom(MagpieLine), '    (at magpie ~w)', [Magpie]),
    format(atom(ArgusLine),  '    (at argus ~w)',  [Argus]),
    format(atom(PlayerLine), '    (player_at ~w)', [Player]),
    format(atom(GoalLine),   '    ~w', [Goal]),
    StaticLines = [ '    (thief magpie)',
                    '    (guard argus)',
                    '    (key_room atrium)',
                    '    (key_room east_gallery)',
                    '    (key_room security_office)',
                    '    (exit_room loading_bay)' ],
    append([
        ['(define (problem museum_adversary_generated)', '',
         '  (:domain museum_lockdown_adversary)', '',
         '  (:objects', RoomsLine,
         '    magpie argus - agent',
         '    player - person',
         '    open locked - doorstate',
         '  )', '',
         '  (:init'],
        ConnLines,
        ['', MagpieLine, ArgusLine, PlayerLine, ''],
        MaskLines,
        ['', DoorLine, ''],
        StaticLines,
        ['  )', '', '  (:goal', GoalLine, '  )', ')']
    ], AllLines),
    atomic_list_concat(AllLines, '\n', Text).

room_objects(Rooms) :-
    ( current_predicate(room/1) -> setof(R, room(R), Rooms)
    ; Rooms = [archive, atrium, east_gallery, loading_bay,
               restoration_lab, security_office, west_gallery] ).

conn_pairs(Pairs) :-
    ( current_predicate(path/3)
    -> findall([A, B], path(A, _, B), P0)
    ; findall([A, B], static_edge(A, B), P0) ),
    sort(P0, Pairs).

conn_line([A, B], Line) :- format(atom(Line), '    (conn ~w ~w)', [A, B]).

mask_init_lines(room(R), [L])      :- format(atom(L), '    (mask_in ~w)', [R]).
mask_init_lines(player, [L])       :- L = '    (player_has_mask player)'.
mask_init_lines(agent(magpie), [L]):- L = '    (magpie_has_mask magpie)'.
mask_init_lines(_, [L])            :- L = '    (mask_in west_gallery)'.

door_init_line(open,   '    (door_is open)').
door_init_line(locked, '    (door_is locked)').
door_init_line(_,      '    (door_is locked)').

write_text_file(Path, Text) :-
    setup_call_cleanup(
        open(Path, write, Out, [encoding(utf8)]),
        write(Out, Text),
        close(Out)).

/* ============================================================
   4. PLANNER INVOCATION   request_plan/2
   ============================================================ */

%% request_plan(+ProblemPath, -Actions)
%  Always succeeds. Actions = [] on any failure (no runner, no exe,
%  domain/problem missing, timeout, or no solution).
request_plan(ProblemPath, Actions) :-
    ( catch(request_plan_guarded(ProblemPath, Actions0), Error,
            (report_planner_error(Error), Actions0 = []))
    -> ( nonvar(Actions0) -> Actions = Actions0 ; Actions = [] )
    ; Actions = [] ).

request_plan_guarded(_, Actions) :-
    \+ planner_enabled(true), !,
    Actions = [].
request_plan_guarded(ProblemPath, Actions) :-
    ensure_runner_loaded,
    domain_path(Domain),
    ( \+ current_predicate(run_pyperplan_soln/4)
    -> report_planner_error(runner_missing), Actions = []
    ; \+ exists_file(Domain)
    -> report_planner_error(domain_missing(Domain)), Actions = []
    ; \+ exists_file(ProblemPath)
    -> report_planner_error(problem_missing(ProblemPath)), Actions = []
    ; planner_executable_path(Exe),
      planner_timeout_ms(Tmo),
      Tsec is max(1, Tmo // 1000),
      ( catch(call_with_time_limit(Tsec,
                                   run_pyperplan_soln(Exe, Domain, ProblemPath, Raw)),
              Error,
              (report_planner_error(Error), fail))
      -> sanitize_plan(Raw, Actions)
      ; Actions = [] )
    ).

sanitize_plan(Raw, Actions) :-
    ( is_list(Raw) -> include(is_planner_action, Raw, Actions) ; Actions = [] ).

is_planner_action(T) :-
    compound(T), T \= [_|_],
    functor(T, Name, Arity), Arity >= 1,
    known_action_name(Name).

known_action_name(move).
known_action_name(take_mask_from_room).
known_action_name(steal_mask_from_player).
known_action_name(lock_archive).
known_action_name(track_player).
known_action_name(patrol).
known_action_name(escape).

/* ============================================================
   5. PLAN CACHE + ENEMY TURN   enemy_phase/0
   ============================================================ */

%% enemy_phase
%  Standalone compatibility entry for M3's own tests. The integrated game
%  uses Member 4's advance_adversaries/0 as its single enemy-turn entry.
%  It (re)generates a plan only when needed, then performs exactly
%  ONE validated adversary action (or a legal fallback).
enemy_phase :-
    ( catch(enemy_phase_body, Error, report_planner_error(Error)) -> true ; true ).

enemy_phase_body :-
    game_status(playing), !,
    ( needs_new_plan -> discard_plan, generate_plan ; true ),
    step_one_action.
enemy_phase_body :-
    \+ game_status(playing).

needs_new_plan :- \+ active_plan([_|_]).
needs_new_plan :-
    current_predicate(plan_is_obsolete/0),
    catch(plan_is_obsolete, _, fail).
needs_new_plan :- plan_context_stale.

plan_context_stale :-
    active_plan([_|_]),
    plan_context(Phase0, Mask0),
    ( \+ current_phase_hook(Phase0)
    ; mask_holder_now(Mask1), Mask1 \== Mask0 ).

discard_plan :- retractall(active_plan(_)).

invalidate_plan :- discard_plan, retractall(plan_context(_,_)).
planner_reset   :- invalidate_plan, retractall(plan_version(_)).

generate_plan :-
    planner_snapshot(Snap),
    current_phase_hook(Phase),
    planner_goal(Phase, Snap, Goal),
    build_problem(Snap, Goal, ProblemPath),
    request_plan(ProblemPath, Actions),
    retractall(active_plan(_)),
    assert(active_plan(Actions)),
    retractall(plan_context(_,_)),
    mask_holder_now(MaskNow),
    assert(plan_context(Phase, MaskNow)),
    bump_plan_version,
    announce_plan(Actions).

bump_plan_version :-
    ( plan_version(N0) -> true ; N0 = 0 ),
    N1 is N0 + 1,
    retractall(plan_version(_)),
    assert(plan_version(N1)).

step_one_action :-
    active_plan([Action|Rest]), !,
    retractall(active_plan(_)),
    assert(active_plan(Rest)),
    ( validate_action(Action)
    -> execute_action(Action)
    ; handle_illegal_action(Action) ).
step_one_action :-
    execute_fallback.

handle_illegal_action(Action) :-
    log_illegal_action(Action),
    retractall(active_plan(_)),
    assert(active_plan([])),          % forces a re-plan next enemy turn
    execute_fallback.                 % still perform one legal action now

execute_fallback :-
    current_phase_hook(Phase),
    primary_agent(Phase, Agent),
    fallback_action(Agent, Action),
    ( validate_action(Action) -> execute_action(Action)
    ; execute_action(wait(Agent)) ).

primary_agent(interdiction, argus).
primary_agent(endgame,      argus).
primary_agent(_,            magpie).

%% next_plan_action(-Action)
%  Peek (and lazily generate) the next planned action without running
%  it. Provided so Member 4 can drive advance_adversaries/0 if the
%  group decides to route the enemy turn through Member 4 instead.
next_plan_action(Action) :-
    ( needs_new_plan -> discard_plan, generate_plan ; true ),
    active_plan([Action|_]).

/* ============================================================
   6. FALLBACK ACTION   fallback_action/2
   ============================================================ */

%% fallback_action(+Agent, -Action)
%  A single legal backup action: one step along the shortest path
%  toward the agent's current objective, or wait(Agent) if none.
fallback_action(Agent, Action) :-
    ( adversary_at(Agent, Here), fallback_target(Agent, Target)
    -> ( Here == Target
       -> Action = wait(Agent)
       ; ( next_step(Here, Target, Step),
           validate_action(move(Agent, Here, Step))
         -> Action = move(Agent, Here, Step)
         ; Action = wait(Agent) ) )
    ; Action = wait(Agent) ).

fallback_target(magpie, Target) :-
    ( holder(aurora_mask, room(R))        -> Target = R
    ; holder(aurora_mask, player), player_at(P) -> Target = P
    ; holder(aurora_mask, agent(magpie))  -> Target = loading_bay
    ; Target = west_gallery ).
fallback_target(argus, Target) :-
    ( hostile_ok(argus), player_at(P)     -> Target = P
    ; adversary_at(argus, A)              -> Target = A
    ; Target = atrium ).

%% next_step(+From, +To, -Step)  first hop of a shortest path.
next_step(From, To, Step) :-
    bfs_path(From, To, Path),
    ( Path = [_From, Step|_] -> true ; Step = To ).

bfs_path(Start, Goal, Path) :-
    bfs([[Start]], Goal, RevPath),
    reverse(RevPath, Path).

bfs([Path|_], Goal, Path) :- Path = [Goal|_], !.
bfs([Path|Queue], Goal, Result) :-
    Path = [Node|_],
    findall(Next, (rooms_connected(Node, Next), \+ member(Next, Path)), Nbrs),
    maplist(extend(Path), Nbrs, NewPaths),
    append(Queue, NewPaths, Queue2),
    bfs(Queue2, Goal, Result).
extend(Path, Node, [Node|Path]).

rooms_connected(From, To) :-
    current_predicate(path/3), !,
    path(From, _, To).
rooms_connected(From, To) :-
    static_edge(From, To).

/* ============================================================
   7. ACTION VALIDATION   validate_action/1
   Runtime legality against the CURRENT world. "The planner once
   suggested it" never replaces this check.
   ============================================================ */

valid_actor(magpie).
valid_actor(argus).

hostile_ok(magpie).
hostile_ok(argus) :-
    ( current_predicate(argus_restored/0) -> \+ argus_restored ; true ).

validate_action(move(Agent, From, To)) :-
    valid_actor(Agent), hostile_ok(Agent),
    adversary_at(Agent, From), rooms_connected(From, To).

validate_action(take_mask_from_room(magpie, Room)) :-
    adversary_at(magpie, Room),
    holder(aurora_mask, room(Room)).

validate_action(steal_mask_from_player(magpie, player, Room)) :-
    adversary_at(magpie, Room),
    player_at(Room),
    holder(aurora_mask, player).

validate_action(lock_archive(argus)) :-
    hostile_ok(argus),
    door_state(archive_door, open).

validate_action(track_player(argus, From, To)) :-
    hostile_ok(argus),
    adversary_at(argus, From),
    player_at(To),
    rooms_connected(From, To).

validate_action(patrol(Agent, From, To)) :-
    valid_actor(Agent), hostile_ok(Agent),
    adversary_at(Agent, From),
    rooms_connected(From, To), key_room(To).

validate_action(escape(magpie, loading_bay)) :-
    adversary_at(magpie, loading_bay),
    holder(aurora_mask, agent(magpie)).

validate_action(wait(_)).

/* ============================================================
   8. EXECUTION   execute_action/1  (via apply_effect/1)
   ============================================================ */

execute_action(move(Agent, _From, To)) :-
    apply_plan_effect(set_adversary_at(Agent, To)),
    announce_move(Agent, To).
execute_action(take_mask_from_room(magpie, _Room)) :-
    apply_plan_effect(set_holder(aurora_mask, agent(magpie))),
    announce('~nMagpie snatches up the Aurora Mask!~n').
execute_action(steal_mask_from_player(magpie, player, _Room)) :-
    apply_plan_effect(set_holder(aurora_mask, agent(magpie))),
    announce('~nMagpie tears the Aurora Mask out of your hands!~n').
execute_action(lock_archive(argus)) :-
    apply_plan_effect(set_door_state(archive_door, locked)),
    announce('~nThe Archive door slams shut - ARGUS has locked it.~n').
execute_action(track_player(argus, _From, To)) :-
    apply_plan_effect(set_adversary_at(argus, To)),
    apply_plan_effect(set_last_known_player(To)),
    announce_room('~nARGUS closes in, tracking you into the ', To).
execute_action(patrol(Agent, _From, To)) :-
    apply_plan_effect(set_adversary_at(Agent, To)),
    announce_move(Agent, To).
execute_action(escape(magpie, _Room)) :-
    apply_plan_effect(set_flag(magpie_escaped)),
    announce('~nMagpie slips out through the Loading Bay with the mask!~n').
execute_action(wait(Agent)) :-
    announce_agent('~w waits and watches.~n', Agent).
execute_action(_).

/* Route every effect through Member 2's apply_effect/1 when it works;
   otherwise use the clearly-marked development fallback.           */
apply_plan_effect(Effect) :-
    ( current_predicate(apply_effect/1),
      catch(apply_effect(Effect), _, fail)
    -> true
    ; m3_dev_apply(Effect) ).

/* DEVELOPMENT FALLBACK ONLY. Bypassed once Member 2's apply_effect/1
   accepts the effect vocabulary above. Idempotent (retractall+assert). */
m3_dev_apply(set_adversary_at(Agent, To)) :-
    retractall(adversary_at(Agent, _)), assert(adversary_at(Agent, To)),
    m3_bump_state_version.
m3_dev_apply(set_holder(aurora_mask, Holder)) :-
    retractall(holder(aurora_mask, _)), assert(holder(aurora_mask, Holder)),
    m3_bump_state_version.
m3_dev_apply(set_door_state(Door, State)) :-
    retractall(door_state(Door, _)), assert(door_state(Door, State)),
    m3_bump_state_version.
m3_dev_apply(set_last_known_player(Room)) :-
    retractall(last_known_player(_)), assert(last_known_player(Room)).
m3_dev_apply(set_flag(Name)) :-
    ( event_flag(Name) -> true ; assert(event_flag(Name)) ),
    m3_bump_state_version.
m3_dev_apply(_).

/* M3-private version bump used ONLY by the development fallback above,
   so it never clashes with Member 2's own bump_state_version/0.       */
m3_bump_state_version :-
    ( current_predicate(state_version/1), state_version(V0) -> V1 is V0 + 1 ; V1 = 1 ),
    retractall(state_version(_)),
    assert(state_version(V1)).

/* ============================================================
   9. USER-FACING MESSAGES / LOGGING
   ============================================================ */

announce(Fmt) :- planner_verbose(true), !, format(Fmt).
announce(_).
announce_agent(Fmt, Agent) :-
    planner_verbose(true), !, agent_label(Agent, Name), format(Fmt, [Name]).
announce_agent(_, _).
announce_room(Prefix, Room) :-
    planner_verbose(true), !, room_name(Room, RName), format('~w~w.~n', [Prefix, RName]).
announce_room(_, _).
announce_move(Agent, To) :-
    planner_verbose(true), !,
    agent_label(Agent, Name), room_name(To, RName),
    format('~n~w moves to the ~w.~n', [Name, RName]).
announce_move(_, _).

agent_label(magpie, 'Magpie').
agent_label(argus, 'ARGUS').
agent_label(A, A).

room_name(Room, Label) :-
    ( current_predicate(room_label/2), room_label(Room, L) -> Label = L
    ; Label = Room ).

announce_plan(Actions) :-
    planner_verbose(true), is_list(Actions), Actions \== [], !,
    length(Actions, N),
    format('~n(A new adversary plan with ~w step(s) is generated.)~n', [N]).
announce_plan(_).

log_illegal_action(Action) :-
    format(user_error, '[M3] Rejected illegal planned action: ~q~n', [Action]),
    ( current_predicate(event_flag/1) -> assert(event_flag(illegal_plan_action)) ; true ).

report_planner_error(Error) :-
    format(user_error, '[M3 planner] handled: ~q~n', [Error]).

/* ============================================================
   10. DEMO / SELF-CHECK HELPERS (for testing and presentation)
   ============================================================ */

%% show_plan
%  Print the currently cached adversary plan and its version.
show_plan :-
    ( plan_version(V) -> format('Plan version: ~w~n', [V]) ; true ),
    ( active_plan(Actions)
    -> ( Actions == []
       -> write('Active plan: <empty> (next enemy turn will re-plan).'), nl
       ; write('Active plan:'), nl,
         forall(member(A, Actions), format('   ~q~n', [A])) )
    ; write('No plan generated yet.'), nl ).

%% planner_self_check
%  Print configuration and prove the bridge can serialise a problem.
planner_self_check :-
    planner_executable_path(Exe),
    domain_path(Domain),
    default_problem_path(DefaultProblem),
    flag_(Domain, DomainFlag),
    flag_(DefaultProblem, ProblemFlag),
    ( planner_available -> Avail = 'AVAILABLE'
    ; Avail = 'not detected (fallback actions will be used)' ),
    planner_snapshot(Snap),
    format('--- M3 planner self-check ---~n', []),
    format('executable : ~w~n', [Exe]),
    format('domain     : ~w  (~w)~n', [Domain, DomainFlag]),
    format('default pb : ~w  (~w)~n', [DefaultProblem, ProblemFlag]),
    format('snapshot   : ~w~n', [Snap]),
    format('pyperplan  : ~w~n', [Avail]).

flag_(Path, exists)    :- exists_file(Path), !.
flag_(_, missing).

%% plan_from_default(-Actions)
%  Run the planner on the submitted default problem and return the plan.
plan_from_default(Actions) :-
    default_problem_path(P),
    request_plan(P, Actions).
