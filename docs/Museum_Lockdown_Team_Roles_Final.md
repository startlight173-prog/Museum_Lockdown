# Museum Lockdown 最终四人分工与协作接口

## 1. 版本与适用说明

| 项目 | 内容 |
|---|---|
| 文档版本 | 3.0 |
| 状态 | 最终实施版，待四人签字确认 |
| 游戏 | Museum Lockdown: The Aurora Mask |
| 技术栈 | SWI-Prolog、PDDL、Pyperplan |
| 机制基线 | `Museum_Lockdown_Game_Mechanics_and_Story.md` |
| 参考代码 | `museum_lockdown.pl` |
| 替代文档 | 本文件取代此前 1.x 和 2.0 分工稿 |

本文件在 2.0 版基础上保留工程管理内容，同时吸收 1.x 版中更严格的回合控制器和物品 Holder 设计。

## 2. 文档优先级

出现冲突时按以下顺序处理：

1. 课程 PDF 的评分和提交要求；
2. 已确认的游戏机制基线；
3. 本文件的代码所有权和接口契约；
4. 成员口头约定，不作为最终依据。

如果机制基线还未冻结，四人必须先确认机制，再开始按本文件开发。

## 3. 核心分工原则

- 每个核心功能只有一个主负责人；
- 每个人都能独立开发自己的模块；
- 接口边界允许成员并行工作；
- Member 3 和 Member 4 能并行开发，但不维护两套 PDDL 格式；
- 每个人都要参与代码、报告、测试和展示；
- 最终程序必须在另一台电脑上运行；
- 提交文件必须覆盖 Prolog、PDDL、Transcript 和 Report。

一句话分工：

```text
M1 负责一回合完整发生
M2 负责世界状态和玩家规则
M3 负责计划怎样正确生成和执行
M4 负责什么时候需要新计划
```

## 4. 相对前两版的取舍

| 内容 | 1.x 版 | 2.0 版 | 本版处理 |
|---|---|---|---|
| 物品位置 | 多套事实并存 | 单一 Holder，但示例不一致 | 统一使用 `holder(Item, Holder)`，Holder 只能使用标准形式 |
| 回合控制 | 有 `take_turn/1`，较简洁 | 有 `advance_turn/1` 和流水线，更完整 | 采用完整回合流水线，并明确终局优先级 |
| PDDL 边界 | M4 生成 Problem | M3 序列化、M4 提供 Goal | 保留 M3 序列化、M4 提供 Goal |
| 玩家夺回面具 | 未定义 | 只提一句，无接口 | 增加 `recover_mask/3` 玩家动作 |
| 敌人窃取 | `steal` 与 `snatch` 混用 | 使用两个动作，边界清楚 | 保留 `take_mask_from_room` 和 `steal_mask_from_player` |
| 交付管理 | 较少 | 有 DoR、DoD 和里程碑 | 保留并补齐测试与验收责任 |
| 文件结构 | 倾向单文件 | 采用多模块 | 最终提交以单入口为准，开发期间允许模块，但必须通过打包测试 |

## 5. 推荐文件结构与所有权

### 5.1 最终提交文件

```text
museum_lockdown.pl          % 唯一入口，加载或合并所有代码
adversary_domain.pddl
adversary_problem.pddl
transcript.txt
report.pdf
```

最终提交优先采用单一入口。若开发期间拆分模块，最终必须确认所有模块都会被打包。

### 5.2 开发期间可选模块

```text
museum_lockdown.pl
museum_world.pl
museum_ui.pl
museum_state.pl
museum_rules.pl
museum_planner.pl
museum_adversaries.pl
tests/
  turn_tests.pl
  state_tests.pl
  rule_tests.pl
  planner_tests.pl
  acceptance_tests.pl
```

| 文件或组件 | 主负责人 | 说明 |
|---|---|---|
| `museum_lockdown.pl` | Member 1 | 入口、模块加载、回合总控制 |
| `museum_world.pl` | Member 1 | 地图、方向和静态描述 |
| `museum_ui.pl` | Member 1 | 命令、ASCII 地图、状态显示 |
| `museum_state.pl` | Member 2 | 动态事实、统一效果和重置 |
| `museum_rules.pl` | Member 2 | 物品、时间、警报、随机和胜负 |
| `museum_planner.pl` | Member 3 | Problem 生成、Planner 调用、验证和执行 |
| `museum_adversaries.pl` | Member 4 | 阶段、目标、计划失效和敌人回合 |
| `adversary_domain.pddl` | Member 3 | 共享 Domain |
| `adversary_problem.pddl` | Member 3 | 默认开局 Problem |
| `tests/turn_tests.pl` | Member 1 | 回合顺序和统一推进 |
| `tests/state_tests.pl` | Member 2 | 状态不变量和重置 |
| `tests/rule_tests.pl` | Member 2 | 物品、时间和胜负 |
| `tests/planner_tests.pl` | Member 3 | PDDL、解析和非法计划 |
| `tests/acceptance_tests.pl` | Member 4 | 阶段、重规划和端到端 |
| `transcript.txt` | Member 2 + 4 | 成功通关记录 |
| `report.pdf` | Member 1 汇总 | 全员提供技术章节 |

成员修改其他文件的小问题时，必须先通知主负责人。大规模重构只能由主负责人或主负责人授权的人执行。

## 6. 共享状态契约

### 6.1 唯一物品 Holder

物品位置只使用一份动态事实：

```prolog
holder(Item, Holder).
```

Holder 只能使用以下三种标准形式：

```prolog
room(Room).        % 物品在房间 Room 中
player.            % 物品由玩家携带
agent(Agent).      % 物品由 Magpie 或 ARGUS 携带
```

禁止同时使用裸房间名。例如 Archive 必须写为：

```prolog
holder(mask, room(archive)).
```

不能写成：

```prolog
holder(mask, archive).
```

以下谓词只作为派生查询：

```prolog
item_at(Item, Room) :-
    holder(Item, room(Room)).

holding(Item) :-
    holder(Item, player).

inventory(Items) :-
    findall(Item, holder(Item, player), Items).

agent_inventory(Agent, Items) :-
    findall(Item, holder(Item, agent(Agent)), Items).
```

所有物品转移只调用：

```prolog
move_item(Item, NewHolder).
```

`move_item/2` 必须先删除旧 holder，再写入新 holder。任何调用者不能直接对 `holder/2` 执行 `retract` 或 `assert`。

### 6.2 其他动态事实

```prolog
player_at(Room).
adversary_at(Agent, Room).
door_state(archive_door, State).
turn_left(N).
alarm(Level).
chip_visible(Boolean).
mask_saved.
argus_restored.
argus_contact.
last_known_player(Room).
event_flag(Name).
game_status(Status).
state_version(Version).
active_plan(Actions).
plan_version(Version).
```

`state_version/1` 只在以下内容变化时递增：

- 物品 Holder；
- 玩家或敌人位置；
- 门状态；
- 警报跨越敌人策略阈值；
- 阶段切换；
- `mask_saved`、`argus_restored` 或 `argus_contact`；
- 与计划有关的 event flag。

单纯扣除回合不直接递增 `state_version/1`。

### 6.3 状态快照

Member 2 提供只读快照：

```prolog
state_snapshot(Snapshot).
```

快照至少包含：

- 玩家位置；
- Magpie 和 ARGUS 位置；
- Mask Holder；
- Archive 门状态；
- 警报和剩余回合；
- `mask_saved`、`argus_restored`、`argus_contact`；
- 当前阶段；
- 当前 `state_version/1`。

快照是只读数据。调用者不能通过快照反向修改动态事实。

## 7. 共享接口总表

| 接口 | 主负责人 | 调用者 | 责任 |
|---|---|---|---|
| `take_turn/1` | Member 1 | 所有世界命令 | 控制一次完整玩家回合 |
| `reset_game/0` | Member 2 | Member 1 | 恢复完整初始状态 |
| `apply_effect/1` | Member 2 | M1、M3、M4 | 原子应用一个状态效果 |
| `apply_player_action/1` | Member 2 | Member 1 | 验证并应用玩家动作，不推进敌人 |
| `consume_turn/0` | Member 2 | Member 1 | 只扣除一个有效行动回合 |
| `random_event/0` | Member 2 | Member 1 | 至多触发一个随机环境事件 |
| `state_snapshot/1` | Member 2 | M3、M4 | 提供只读世界快照 |
| `check_end/0` | Member 2 | M1、M3、M4 | 判断胜利、失败和终局冻结 |
| `recover_mask/3` | Member 2 | Member 1 | 玩家从 Magpie 手中夺回面具 |
| `update_phase/0` | Member 4 | M2、M3 | 根据快照计算阶段 |
| `phase_goal/2` | Member 4 | Member 3 | 提供阶段 PDDL Goal |
| `plan_is_obsolete/0` | Member 4 | Member 4 | 判断当前计划是否应被丢弃 |
| `request_replan/1` | Member 4 | Member 4 | 丢弃旧计划并请求重新生成 |
| `advance_adversaries/0` | Member 4 | Member 1 | 让敌人执行一个计划动作 |
| `reset_adversaries/0` | Member 4 | Member 1 | 重开游戏时清空旧计划与 M4 观察记录 |
| `build_problem/3` | Member 3 | Member 4 | 由快照和 Goal 生成 Problem 路径 |
| `request_plan/2` | Member 3 | Member 4 | 调用 Planner 并返回动作列表 |
| `validate_action/1` | Member 3 | Member 4 | 对照当前世界检查计划动作 |
| `execute_action/1` | Member 3 | Member 4 | 验证后通过 `apply_effect/1` 执行 |
| `fallback_action/2` | Member 3 | Member 4 | 返回合法后备动作 |
| `enemy_phase/0` | Member 3 | 独立测试 | 保留的 M3 独立兼容入口；主回合使用 `advance_adversaries/0` |

接口名称可以在 M0 微调，但参数顺序、返回方式和行为不能由个人私自改变。

## 8. 中央回合控制器

所有会改变世界的玩家命令必须经过：

```prolog
take_turn(Action).
```

`look`、`map`、`inventory`、`status` 不调用 `take_turn/1`。

### 8.1 推荐顺序

```prolog
take_turn(Action) :-
    game_status(playing),
    apply_player_action(Action),
    update_phase,
    check_end,
    run_post_action_phase.

run_post_action_phase :-
    game_status(playing),
    consume_turn,
    random_event,
    check_end,
    game_status(playing),
    advance_adversaries,
    update_phase,
    check_end.
```

### 8.2 失败动作规则

`apply_player_action/1` 失败时：

- 不扣回合；
- 不触发随机事件；
- 不推进敌人；
- 返回明确错误信息；
- 不改变任何状态。

### 8.3 终局优先级

`check_end/0` 必须按以下固定顺序判断：

1. `mask_saved` 且 `argus_restored`：胜利；
2. ARGUS 与玩家同房且满足捕获条件：失败；
3. Magpie 带面具到达 Loading Bay：失败；
4. `turn_left` 小于等于 0：失败。

玩家在最后一个回合完成最终条件时，先判定胜利，不会因为回合数归零而失败。

### 8.4 敌人阶段节奏

- 每个成功玩家行动只进入一次 `advance_adversaries/0`；
- 敌人阶段只执行一个经过验证的计划动作；
- 计划顺序由 Planner 给出，不额外让两个敌人各行动一次；
- 动作非法时，Member 4 丢弃剩余计划并请求 Member 3 重规划；
- 计划执行完时重新规划；
- No Solution 时执行一个合法后备动作；
- 敌人动作后再次调用 `check_end/0`。

## 9. 关键动作语义

必须区分以下动作：

```prolog
take_mask_from_room(magpie, Room).         % Magpie 从房间取得面具
steal_mask_from_player(magpie, player, Room). % Magpie 从玩家手中窃取面具
recover_mask(player, magpie, Room).         % 玩家从 Magpie 手中夺回面具
```

### 9.1 规则

- `take_mask_from_room` 要求 `holder(mask, room(Room))`；
- `steal_mask_from_player` 要求 `holder(mask, player)` 且双方同房；
- `recover_mask` 要求 `holder(mask, agent(magpie))` 且双方同房；
- 玩家拿下面具后，旧的 `take_mask_from_room` 非法；
- Magpie 拿下面具后，`recover_mask` 成为玩家合法动作；
- 所有转移都通过 `move_item/2`。

### 9.2 ARGUS 捕获

ARGUS 捕获是一个 Prolog 终局规则，不写成 PDDL 动作：

```prolog
capture_condition :-
    player_at(Room),
    adversary_at(argus, Room),
    alarm(Level),
    Level >= 4.
```

当该条件成立，`check_end/0` 判定玩家被抓。这样 PDDL 只负责敌人如何移动和追踪，而捕获时机由 Member 2 的规则统一决定。

## 10. Member 1：入口、世界、UI 与回合总控

### 主要文件

- `museum_lockdown.pl`
- `museum_world.pl`
- `museum_ui.pl`
- `tests/turn_tests.pl`

### 核心职责

- 七个房间、方向和双向连接；
- `start/0`、`instructions/0`、`look/0`、`map/0`；
- `n/0`、`s/0`、`e/0`、`w/0`、`go/1`；
- `take_turn/1` 统一回合控制；
- 玩家命令入口；
- ASCII 地图和状态显示；
- 同房敌人和相邻房间提示；
- 终局后停止接受改变世界的命令；
- 模块加载和最终入口兼容性；
- 报告中的 Game Overview、Architecture、Map/UI；
- 报告格式、页眉页脚和最终 PDF 汇总。

### 交付

- 完整地图和 ASCII 地图；
- `start/0` 打印全部命令；
- 无路可走或门被锁时给出提示；
- 失败动作不扣回合、不推进敌人；
- 成功动作只扣一个回合并执行一次敌人阶段；
- 查询命令不消耗回合；
- 连续三次 `start/0` 后状态一致；
- 从另一个工作目录也能加载入口；
- 游戏结束后不能继续移动或修改状态。

### 验收标准

- `path/3` 与 ASCII 地图一致；
- 每个方向都有正确返回路线；
- `take_turn/1` 覆盖移动、拿取、放下、使用和等待；
- 任意世界行动只触发一次敌人阶段；
- 终局后所有改变世界的命令均被拒绝；
- UI 不直接调用 `assert/retract`。

## 11. Member 2：状态、物品、规则与胜负

Member 2 是唯一能够直接修改动态游戏事实的成员。

### 主要文件

- `museum_state.pl`
- `museum_rules.pl`
- `tests/state_tests.pl`
- `tests/rule_tests.pl`

### 核心职责

- 动态事实和完整初始化；
- `reset_game/0`；
- 状态不变量；
- 唯一 `holder/2`；
- 背包重量和容量；
- `take/1`、`drop/1`、`use/1`；
- `recover_mask/3`；
- 五件核心物品；
- 30 回合倒计时；
- 警报 0 到 5；
- 随机环境事件；
- `check_end/0`；
- 胜利、三种失败和终局冻结；
- `state_snapshot/1`；
- `apply_effect/1`；
- `world_version/1` 或 `state_version/1`。

### 必须测试

- 重复拾取；
- 背包超重；
- 零重量物品；
- 每次物品移动后只有一个 holder；
- 玩家从 Magpie 手中夺回面具；
- Magpie 从玩家手中窃取面具；
- 未使用 UV Lamp 时不能取得 Override Chip；
- 未拿 Access Card 时不能进入 Archive；
- 面具已保存但系统未恢复时游戏继续；
- 系统已恢复但面具未保存时游戏继续；
- 两项都完成时胜利；
- 30 回合耗尽、被抓、Magpie 逃跑分别失败；
- 失败动作不扣回合；
- 终局后继续行动不改变状态；
- 连续 `reset_game/0` 后无旧状态残留。

### 验收标准

- 任意时刻每件物品只有一个 holder；
- 任意时刻背包重量在合法范围；
- 只有 Member 2 直接调用 `assert/retract`；
- `check_end/0` 不被多个模块重复实现；
- 敌人代码只能通过 `apply_effect/1` 应用动作结果；
- 测试命令可以独立触发全部玩家侧结局。

## 12. Member 3：PDDL、Planner、验证与执行

Member 3 负责“计划怎样被正确生成和执行”，不决定游戏什么时候换计划。

### 主要文件

- `museum_planner.pl`
- `adversary_domain.pddl`
- `adversary_problem.pddl`
- `tests/planner_tests.pl`

### 核心职责

- 设计简洁 PDDL Domain；
- 保持 Pyperplan 可处理的 STRIPS 级别；
- 默认和动态 Problem 序列化；
- 从 Member 2 获取快照；
- 从 Member 4 获取阶段 Goal；
- 调用 Pyperplan；
- 解析 `.soln`；
- `validate_action/1`；
- `execute_action/1`；
- 非法动作、超时、空计划和 No Solution；
- 合法后备动作；
- Planner 路径配置；
- 最终 ZIP 打包和干净电脑测试；
- 报告中的 PDDL、Planner、Action Validation 和运行步骤。

### 推荐 PDDL 动作

```text
move
take_mask_from_room
steal_mask_from_player
lock_archive
track_player
patrol
escape
```

每个动作必须有 Actor、前提、效果、实际用途、Prolog 执行规则和至少一个测试样例。

### 动作验证

执行前必须检查：

- Actor 是否有效；
- Actor 是否在动作要求的位置；
- 路径是否可通行；
- Mask Holder 是否正确；
- Archive 门状态是否正确；
- 动作是否属于当前阶段；
- 动作是否会在 `argus_restored` 后继续执行敌对行为。

“Planner 已经生成过该动作”不能代替运行时验证。

### 验收标准

- 默认 Problem 可以生成双 Actor 计划；
- 玩家取得 Mask 后，旧 `take_mask_from_room` 被拒绝；
- `steal_mask_from_player` 在玩家持有 Mask 时合法；
- 玩家移动到别处后，依赖旧房间的偷取动作失效；
- 删除可行路径后进入 fallback 而不是崩溃；
- 所有 PDDL 动作至少各有一个执行样例；
- 从另一个工作目录运行仍能找到模块、Domain 和 Problem；
- 不把敌人阶段写成一串预设 Prolog 动作来冒充 PDDL。

## 13. Member 4：动态敌人、阶段与重规划

Member 4 负责“什么时候应该换一个计划”。

### 主要文件

- `museum_adversaries.pl`
- `tests/acceptance_tests.pl`

### 核心职责

- Magpie 和 ARGUS 行为设计；
- Search、Interdiction、Recovery、Endgame；
- `update_phase/0`；
- `phase_goal/2`；
- 从快照计算阶段；
- 计划失效检测；
- `state_version/1` 和 `plan_version/1`；
- `advance_adversaries/0`；
- 双敌人共享目标；
- 集成测试；
- 失败演示。

### 重规划触发

- 阶段变化；
- Mask Holder 变化；
- Archive 门状态变化；
- ARGUS 恢复；
- 警报跨越策略阈值；
- 当前计划执行完；
- 计划动作被 Member 3 验证为非法；
- Planner 无解或计划格式异常。

普通移动不必每次都重新规划。

### 双敌人协作

同一份 Problem 必须包含 Magpie 和 ARGUS。联合目标需要体现真实依赖：

1. ARGUS 追踪玩家位置；
2. Magpie 根据追踪结果拦截并窃取面具；
3. ARGUS 锁定 Archive 或拖延玩家；
4. Magpie 携带面具前往 Loading Bay。

两个敌人只是被拼在同一份文件里，不能称为 Collaborative Adversaries。

### 验收标准

- 不能只改变阶段名称而不改变 PDDL Goal；
- 关键状态变化后旧计划失效；
- 两个敌人出现在同一份联合计划中；
- 能说明哪条旧动作为什么失效；
- 无解时进入后备计划；
- 终局后不再请求或执行计划；
- 成功和失败演示都能复现。

## 14. 工作量与交叉检查

| 工作 | 主责 | 副责 | 主要证据 |
|---|---|---|---|
| 回合流水线 | Member 1 | Member 2、4 | `turn_tests.pl` |
| 地图与 UI | Member 1 | Member 4 | 启动与地图测试 |
| 状态与效果接口 | Member 2 | Member 1、3 | 状态不变量测试 |
| 物品与时间规则 | Member 2 | Member 1 | 规则测试矩阵 |
| PDDL Domain | Member 3 | Member 4 | Domain 和动作样例 |
| Planner 调用 | Member 3 | Member 1 | 跨电脑测试 |
| 动作验证与执行 | Member 3 | Member 2、4 | 非法动作日志 |
| 动态阶段 | Member 4 | Member 3 | 四阶段测试 |
| 双敌人协作 | Member 4 | Member 3 | 联合计划记录 |
| 重规划 | Member 4 | Member 3 | 旧动作失败日志 |
| 成功 Transcript | Member 2 | Member 4 | 实际运行记录 |
| 失败演示 | Member 4 | Member 2、3 | 可复现失败脚本 |
| 报告整合 | Member 1 | 全员 | 最终 PDF |
| 最终打包 | Member 3 | Member 1 | ZIP 和解压复测 |
| 10 分钟展示 | Member 4 | 全员 | 两次完整排练 |

### 强制联调

- Member 3 和 Member 4 在第 5 周前至少联调两次：
  1. 正常计划从生成到执行；
  2. 一个计划动作失效并触发重规划或 fallback。
- Member 1 和 Member 2 在第一周内至少完成一次回合总线联调，覆盖移动、拿取和失败动作。

## 15. 交付协议

### 15.1 Definition of Ready

开始模块前必须确认：

- 输入状态格式已定义；
- 输出接口已定义；
- 失败时返回方式已定义；
- 依赖模块至少有可运行的临时版本或模拟数据；
- 负责人知道验收标准。

### 15.2 Definition of Done

交付可以合并前必须满足：

- 代码在干净状态可执行；
- 公开接口已写入交接记录；
- 至少一个成功样例；
- 至少一个失败或边界样例；
- 不绕过状态、验证或回合总线；
- 没有未说明的 TODO；
- 对应报告材料已经保存；
- 下一位成员能在自己环境运行验证命令。

### 15.3 交接记录

每次交接必须写清：

```text
交付编号
负责人
版本或日期
阶段目标
修改文件
新增或变更接口
依赖接口
启动或测试命令
已通过测试
已知问题
下一位成员需要做什么
```

### 15.4 接口变更

以下内容属于接口变更：

- 状态事实名称或含义；
- Holder 表示；
- 阶段名称和优先级；
- PDDL 动作格式；
- Planner 返回格式；
- 终局原因；
- 回合调用顺序；
- 模块文件名。

接口变更必须：

1. 写入交接记录；
2. 通知所有受影响成员；
3. 同步更新文档；
4. 增加至少一个回归测试；
5. 由受影响模块负责人确认。

## 16. 报告与展示

### 16.1 报告主责

- Member 1：Game Overview、Architecture、Map/UI、最终格式和 PDF；
- Member 2：Dynamic Facts、Inventory、Arithmetic、Randomness、Win/Loss；
- Member 3：PDDL Domain、Problem、Planner Bridge、Action Validation、运行步骤；
- Member 4：Phase Dynamics、Collaborative Adversaries、Obsolete Plan、测试结果。

### 16.2 报告合规

- 最多 3000 词；
- 报告结尾添加字数；
- 正文两端对齐；
- 不使用摘要；
- 标题层级一致；
- 至少包含一个图或表；
- 若有引用，使用 ACM 格式；
- 写清 SWI-Prolog、Pyperplan 和 PDDL 版本及运行设置；
- 描述实际代码位置。

### 16.3 展示

| 时间 | 主讲 | 内容 |
|---:|---|---|
| 0:00-1:15 | Member 1 | 故事、目标、地图和基本玩法 |
| 1:15-3:00 | Member 2 | 动态知识、背包、随机性和胜负 |
| 3:00-5:30 | Member 3 | PDDL、Planner、验证和执行 |
| 5:30-7:30 | Member 4 | 动态阶段、协作和重规划 |
| 7:30-9:00 | Member 2/4 | 胜利和失败演示 |
| 9:00-10:00 | 全员 | 限制、总结与问答 |

## 17. 推进计划

### M0：契约确认

- 确认游戏机制；
- 确认本分工；
- 填写成员姓名和组号；
- 冻结状态事实、阶段名、动作项和接口；
- 建立目录与测试文件。

退出条件：四人对自己首个交付物和依赖接口没有歧义。

### M1：最小完整闭环

- Member 1：最小地图、`start/0`、`take_turn/1` 骨架；
- Member 2：初始状态、移动、一个物品、回合扣除和快照；
- Member 3：最小 Domain、默认 Problem、Planner 调用和解析；
- Member 4：一个阶段、一个目标、`advance_adversaries/0` 骨架。

退出条件：玩家移动或拿取后，敌人实际执行一个 Planner 生成的合法动作。

### M2：玩家系统完整

- 七房间和地图；
- 全部物品、重量和 Holder；
- 门、时间、警报和随机事件；
- 胜负和终局；
- 回合测试全部通过。

退出条件：不依赖敌人也能通过测试触发完整物品链和全部玩家侧结局。

### M3：PDDL 双敌人执行

- 7 个左右实际使用的动作；
- 默认 Problem 同时包含两个敌人；
- 动作验证；
- 非法计划处理；
- 无解 fallback；
- 跨目录运行。

退出条件：一个合法计划和一个人为破坏的非法计划都能稳定处理。

### M4：动态阶段与协作

- 四阶段；
- 阶段 Goal；
- 旧计划失效；
- 重规划；
- Magpie 窃取和逃跑；
- 玩家夺回；
- ARGUS 追踪和捕获。

退出条件：每个阶段至少有一个真实样例，Member 3 和 Member 4 完成两次联合调试。

### M5：质量、材料和提交

- 完整成功通关；
- 三种失败；
- 固定种子复现；
- 另一台电脑测试；
- 实际 Transcript；
- 报告和 PDF；
- ZIP 打包和解压复测；
- 两次展示排练。

退出条件：提交清单全部勾选。

## 18. 最终验收责任

| 验收项 | 主责 | 复核 |
|---|---|---|
| `start/0` 打印全部命令 | Member 1 | Member 4 |
| 连续重置无旧状态 | Member 2 | Member 1 |
| 每个有效行动只扣一回合 | Member 1 | Member 2 |
| 每回合只执行一个联合计划动作 | Member 4 | Member 1 |
| 物品唯一 Holder | Member 2 | Member 3 |
| 玩家取得 Mask 后敌人可窃取 | Member 4 | Member 3 |
| PDDL 动作全部实际使用 | Member 3 | Member 4 |
| 非法动作被拒绝 | Member 3 | Member 4 |
| 四阶段和重新规划 | Member 4 | Member 3 |
| 胜利与三种失败 | Member 2 | Member 4 |
| 固定种子成功 Transcript | Member 2 | Member 4 |
| 跨电脑运行 | Member 3 | Member 1 |
| 报告版式和硬性要求 | Member 1 | 全员 |
| 最终 ZIP | Member 3 | 全员 |
| 10 分钟展示 | Member 4 | 全员 |

## 19. 成员确认

| 角色 | 姓名 | 主要技术贡献 | 报告章节 | 已确认 |
|---|---|---|---|---|
| Member 1 | 待填写 | 回合控制、世界、UI、集成 | Overview / Architecture / Map | 否 |
| Member 2 | 待填写 | 状态、物品、规则、胜负 | Dynamic Facts / Inventory / Win-Loss | 否 |
| Member 3 | 待填写 | PDDL、Planner、验证、打包 | PDDL / Planner / Run | 否 |
| Member 4 | 待填写 | 阶段、协作、重规划、测试 | Dynamics / Collaboration / Testing | 否 |

```text
PROGRAMME: 待填写
GROUP_NO: 待填写
最终 ZIP: JC4002-[PROGRAMME]-Group-[GROUP_NO].zip
```

## 20. 变更记录

| 版本 | 日期 | 修改内容 | 确认 |
|---|---|---|---|
| 1.0 | 2026-12-01 | 初始分工 | 已由 2.0 取代 |
| 2.0 | 2026-12-01 | 增加模块、交付协议、里程碑和验收 | 已由 3.0 取代 |
| 3.0 | 2026-12-01 | 合并两版，统一 Holder，补齐终局优先级、玩家夺回、ARGUS 捕获和打包规则 | 待四人确认 |
