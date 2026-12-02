# Member 1 → Member 2 交接文档

| 项目 | 内容 |
|---|---|
| 交付编号 | M1-M2-001 |
| 交班人 | Member 1 |
| 接班人 | Member 2 |
| 日期 | 2026-12-01 |
| 状态 | 待 Member 2 接收 |
| 交接范围 | 入口、世界地图、文字 UI、中央回合控制器 |

## 1. 这份交接解决什么问题

Member 1 的代码已经可以独立运行和测试。Member 2 接手后要做的，是把临时状态桩替换为正式的 `museum_state.pl` 和 `museum_rules.pl`，实现物品、背包、时间、警报、随机事件、胜负和终局冻结，同时保持 Member 1 的入口、地图、UI 和回合控制器不改动。

Member 2 不需要实现：

- 地图和房间连接；
- ASCII 地图和文字界面；
- 中央回合控制器；
- PDDL 和 Planner；
- 敌人阶段与重规划。

这些分别属于 Member 1、Member 3 和 Member 4。

## 2. Member 1 已经交付的文件

| 文件 | 内容 | 状态 |
|---|---|---|
| `museum_lockdown.pl` | 唯一入口、玩家命令、`take_turn/1` 中央回合流水线、模块加载器 | 已实现并测试 |
| `museum_world.pl` | 七房间、`path/3`、方向、房间描述、Archive 两道门 | 已实现并测试 |
| `museum_ui.pl` | 指令、`look`、ASCII 地图、背包、状态栏、同房与相邻敌人提示 | 已实现并测试 |
| `tests/turn_tests.pl` | 11 个地图与回合测试 | 全部通过 |
| `dev/state_stub.pl` | 只供 M1 联调的临时状态桩 | 待 M2 文件就绪后删除 |

## 3. Member 2 需要交付的文件

按照最终分工，Member 2 主责：

| 文件 | 内容 |
|---|---|
| `museum_state.pl` | 动态事实、`reset_game/0`、`apply_effect/1`、`move_item/2`、`state_snapshot/1`、状态不变量 |
| `museum_rules.pl` | 物品规则、`take/1`、`drop/1`、`use/1`、`recover_mask/3`、`consume_turn/0`、`random_event/0`、`check_end/0` |
| `tests/state_tests.pl` | 状态不变量和重置测试 |
| `tests/rule_tests.pl` | 物品、时间、随机和胜负测试 |

`dev/state_stub.pl` 是临时文件。只有当 `museum_state.pl` 和 `museum_rules.pl` 都存在、全部测试通过后，才允许删除它。最终 ZIP 不能包含 `dev/state_stub.pl`。

## 4. 当前入口如何加载文件

`museum_lockdown.pl` 的加载顺序：

1. `museum_world.pl`；
2. `museum_ui.pl`；
3. 如果项目根目录存在 `museum_state.pl`，加载它；
4. 如果项目根目录存在 `museum_rules.pl`，加载它；
5. 如果 `museum_state.pl` 不存在，退而加载 `dev/state_stub.pl`。

重要结论：

- Member 2 请同时交付 `museum_state.pl` 和 `museum_rules.pl`，不要只交其中一个，否则入口不会加载桩，缺的谓词会让 `start.` 报错。
- 目前使用 `consult/1` 加载。如果 Member 2 要把 `museum_state.pl` 写成带 `:- module(museum_state, ...)` 的模块文件，必须提前告知 Member 1，入口需要改为 `use_module` 导入；在确认前，请先写成普通文件。
- 入口通过自身文件路径定位所有文件，因此从其他工作目录运行也可以。

## 5. Member 1 当前调用的 Member 2 接口

以下是已冻结的调用契约。Member 2 实现时必须保持名字和含义一致。

| 谓词 | Member 1 的调用方式 | Member 2 必须保证 |
|---|---|---|
| `reset_game/0` | `start/0` 第一步调用 | 清空全部动态事实并恢复初始状态；可连续调用 |
| `apply_player_action/1` | `take_turn/1` 调用 | 接收 `move(Dir)`、`take(Item)`、`drop(Item)`、`use(Item)`、`wait`；验证并应用效果；**不扣回合、不推进敌人** |
| `apply_effect/1` | 供其他成员使用 | 唯一的状态修改接口；只允许 M2 内部直接 `assert/retract` |
| `move_item/2` | M2 内部和敌人动作共用 | 把物品从旧 holder 移到新 holder |
| `consume_turn/0` | `take_turn/1` 在成功动作后调用 | 只扣一个回合，不再做其他事情 |
| `random_event/0` | `take_turn/1` 调用 | 至多触发一个环境事件；先可保持空实现 |
| `check_end/0` | 玩家动作和敌人动作后调用 | 按第 8 节优先级设置终局并冻结游戏 |
| `state_snapshot/1` | 交给 Member 3、4 | 提供只读世界快照 |
| `game_status/1` | `take_turn/1` 和 UI 查询 | 状态为 `playing`、`won`、`lost(power)`、`lost(escape)`、`lost(capture)` 或 `abandoned` |
| `set_seed/1` | `start_with_seed/1` 调用 | 固定随机种子；SWI 可用 `set_random/1` |
| `debug_set_turn_left/1` | `tests/turn_tests.pl` 使用 | 保留该测试钩子，或与 Member 1 协商修改测试 |

Member 1 的 UI 只读取以下状态，Member 2 必须提供：

```prolog
player_at(Room).
adversary_at(Agent, Room).
holder(Item, Holder).
door_state(archive_door, open_or_locked).
turn_left(N).
alarm(Level).
chip_visible(Boolean).
mask_saved.
argus_restored.
item_weight(Item, Weight).
current_phase(Phase).
```

UI 永远不会直接修改这些事实，只通过上述谓词查询。

## 6. 状态契约

### 6.1 物品唯一 Holder

物品位置只允许一份事实：

```prolog
holder(Item, Holder).
```

Holder 的标准形式：

```prolog
room(Room).        % 物品在房间中
player.            % 玩家携带
agent(Agent).      % Magpie 携带
```

例子：

```prolog
holder(aurora_mask, room(west_gallery)).
holder(access_card, player).
holder(aurora_mask, agent(magpie)).
holder(aurora_mask, room(archive)).
```

禁止同时维护 `item_at/2`、`inventory/1`、`agent_inventory/2`、`holding/1` 作为第二份可写事实。它们若存在，只能从 `holder/2` 派生。

### 6.2 物品内部名称与重量

```prolog
item_weight(access_card, 1).
item_weight(uv_lamp, 1).
item_weight(stabiliser, 2).
item_weight(aurora_mask, 2).
item_weight(override_chip, 0).
```

最大负重是 5 点，不是 5 个物品槽位。

### 6.3 开局状态

| 项目 | 初始值 |
|---|---|
| 玩家 | `atrium` |
| Magpie | `east_gallery` |
| ARGUS | `archive` |
| Aurora Mask | `room(west_gallery)` |
| Access Card | `room(security_office)` |
| UV Lamp | `room(restoration_lab)` |
| Stabiliser | `room(restoration_lab)` |
| Override Chip | `room(security_office)`，`chip_visible(false)` |
| Archive 门 | `locked` |
| 剩余回合 | 40 |
| 警报 | 0 |
| 游戏状态 | `playing` |
| 事件标志 | 无 |

`mask_saved`、`argus_restored`、`argus_contact` 只在成立时存在事实；`reset_game/0` 必须撤回它们。

### 6.4 建议的动态事实清单

```prolog
player_at(Room).
adversary_at(Agent, Room).
holder(Item, Holder).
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
```

`current_phase/1` 应当由当前事实派生，不要另存一份可能矛盾的事实。Member 4 会接管最终阶段逻辑；在 M4 交付前，请保留 `dev/state_stub.pl` 里那套最简单的派生版本。

## 7. Member 2 需要实现的玩家规则

### 7.1 `take/1`

前提：

- 物品在当前房间，即 `holder(Item, room(PlayerRoom))`；
- 若为 `override_chip`，必须 `chip_visible(true)`；
- 拿取后总重量不超过 5；
- 若 Magpie 正持有 `aurora_mask` 且与玩家同房，允许夺回，权重同样受容量限制。

成功时通过 `move_item/2` 转移；失败时输出原因且 `apply_player_action/1` 失败。

### 7.2 `drop/1`

只能放下玩家持有的物品，持有者改为 `room(PlayerRoom)`。

### 7.3 `use/1`

- `access_card`：在 Security Office 或 Archive 内侧，打开锁住的 Archive 门；首次打开警报 +1，用 `event_flag` 防止重复加分。
- `uv_lamp`：在 Security Office，使 `chip_visible(true)`；首次暴露警报 +1。
- `stabiliser`：在 Archive，门打开，玩家同时持有 Stabiliser 和 Aurora Mask；消耗 Stabiliser，设置 `mask_saved`，Mask 的 Holder 改为 `room(archive)`。
- `override_chip`：在 Security Office，`chip_visible(true)`，设置 `argus_restored`，并从世界移除 Chip。

使用条件不满足时输出原因，不扣回合，不改变任何状态。

### 7.4 `check_end/0` 的固定优先级

只有 `game_status(playing)` 时检查：

1. `mask_saved` 且 `argus_restored` → `won`；
2. 玩家与 ARGUS 同房，警报 ≥ 4，且 ARGUS 未恢复 → `lost(capture)`；
3. Magpie 持有 Mask 且位于 Loading Bay → `lost(escape)`；
4. `turn_left` ≤ 0 → `lost(power)`。

终局后：

- 玩家不能移动、拿取、放下、使用或等待；
- 敌人动作不能继续；
- `look/map/inventory/status/instructions/start` 仍可用。

### 7.5 属于 M3/M4 的占位谓词

当前入口还会调用以下谓词。Member 2 不要实现它们的功能，但为了联调，需要在 `museum_rules.pl` 中先放与桩一致的空实现，并注释清楚归属：

```prolog
update_phase.      % Member 4
enemy_phase.       % Member 3
```

M3/M4 交付后由他们替换。

## 8. Member 2 的测试要求

### 8.1 必须通过的既有测试

在项目根目录运行：

```text
swipl -q -f tests/turn_tests.pl -t halt
```

预期 11 个测试全部通过。如果 Member 2 改动状态语义，这 11 个测试也必须保持绿色。

### 8.2 Member 2 必须新增的测试

`tests/state_tests.pl`：

- 每件物品始终只有一个 Holder；
- 连续 `reset_game/0` 三次后状态一致；
- 物品从房间拿走后不再显示；
- 物品被 Magpie 持有后不再属于房间或玩家；
- 重量为 0 和重量恰好等于 5 的边界；
- 所有玩家侧结局可独立触发。

`tests/rule_tests.pl`：

- 重复拾取；
- 背包超重；
- 未使用 UV Lamp 时不能拿 Override Chip；
- 未使用 Access Card 时不能进入 Archive；
- Archive 被锁后可用 Access Card 从两侧重新打开；
- Mask 已保存但系统未恢复时游戏继续；
- 系统已恢复但 Mask 未保存时游戏继续；
- 两项都完成时胜利；
- 失败动作不扣回合；
- 终局后任何行动都不改变状态。

## 9. 仍然悬而未决的小组问题

Member 2 开始前需要与小组确认，或至少在交付记录中注明：

1. 敌人回合唯一入口。最终分工同时列了 M3 的 `enemy_phase/0` 和 M4 的 `advance_adversaries/0`。当前 `take_turn/1` 只调用 `enemy_phase/0`。建议统一为 M4 的 `advance_adversaries/0`，M3 只提供 `next_plan_action/1`。
2. `museum_state.pl` 是否写成 module。当前入口用 `consult/1`；若改为 module 文件，需同时通知 Member 1 改入口。
3. `debug_set_turn_left/1` 测试钩子的去留。建议 Member 2 保留该谓词作为测试接口，或与 Member 1 一起改测试。
4. `quit/0` 目前只打印提示，不修改 `game_status/1`。课程没有强制语义，可在 Member 2 阶段决定是否把状态设为 `abandoned`。
5. `dev/state_stub.pl` 必须排除在最终 ZIP 之外，最终打包由 Member 3 负责，Member 2 删除桩时也要在交接记录中注明。

## 10. Member 2 的完成定义

以下全部满足才算 Member 2 交付完成：

- [ ] 根目录存在 `museum_state.pl` 和 `museum_rules.pl`；
- [ ] `start.` 在全新 SWI-Prolog 进程中成功运行；
- [ ] 原有 11 个 M1 测试全部通过；
- [ ] `tests/state_tests.pl` 和 `tests/rule_tests.pl` 全部通过；
- [ ] `take/drop/use/wait` 都能进入中央回合流水线并正确扣回合；
- [ ] 胜利和三种失败都能独立复现；
- [ ] 终局后所有改变世界的命令都被拒绝；
- [ ] 没有绕过 `apply_effect/1` 直接修改状态；
- [ ] 从另一个工作目录加载入口仍然成功；
- [ ] 删除 `dev/state_stub.pl` 后一切照常；
- [ ] 填写并向小组提交交接记录。

## 11. 给 Member 1 的回交格式

Member 2 完成后，请按以下格式回交：

```text
交付编号: M2-M1-001
负责人: Member 2
版本或日期:
完成内容:
修改文件:
新增或变更接口:
依赖接口:
测试命令:
测试结果:
已知问题:
Member 1 需要复核的内容:
```

如果任何共享接口发生变化，必须同时更新 `Museum_Lockdown_Team_Roles_Final.md` 的接口表，并通知全部四人。
