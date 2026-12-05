# Museum Lockdown: The Aurora Mask

## 玩家手册

这是一款文字冒险解谜游戏。你只通过文字描述了解世界，输入命令进行探索、搬运物品和躲避对手，在备用电源耗尽前完成目标。

---

## 1. 故事背景

你是博物馆的初级文物修复员 Alex。闭馆后，盗贼 Magpie 把一枚恶意芯片插入了安保人工智能 ARGUS，使它得出了三条错误结论：

- Alex 是非法入侵者；
- Magpie 是获授权的运输员；
- Aurora Mask 应该被移出博物馆。

ARGUS 因此开始封锁通道、追踪你，同时给 Magpie 提供便利。你必须在博物馆完全锁死前，夺回 Aurora Mask 并恢复 ARGUS。

## 2. 游戏目标

同时完成两件事才算胜利：

1. 在 Archive 使用 Stabiliser，把 Aurora Mask 安全入库；
2. 使用 Override Chip，移除 ARGUS 的错误指令。

两个条件都满足后，游戏立即结束并显示胜利。

## 3. 地图

游戏包含七个房间：

```text
    Restoration Lab --- Security Office --- Archive
          |                   |
    West Gallery -------- Atrium -------- East Gallery
                                          |
                                     Loading Bay
```

| 房间 | 作用 |
|---|---|
| Atrium | 出生点和中央交通枢纽 |
| West Gallery | Aurora Mask 的初始位置 |
| East Gallery | 通往 Loading Bay，也从南侧进入 Archive |
| Restoration Lab | 存放 UV Lamp 和 Stabiliser |
| Security Office | 存放 Access Card，藏有 Override Chip，并通往 Archive |
| Archive | 面具的最终保存地点 |
| Loading Bay | Magpie 的逃跑出口 |

Archive 有南侧和西侧两个入口，都被同一把锁控制。开局时门是锁住的，只有 Access Card 能打开。

## 4. 启动游戏

先安装 SWI-Prolog 和 Pyperplan，并在终端进入项目根目录：

```bash
cd Museum_Lockdown
PATH="$HOME/.local/bin:$PATH" swipl -f museum_lockdown.pl
```

进入后启动一局：

```prolog
?- start.
```

或使用固定随机种子，保证整局局面可以复现：

```prolog
?- start_with_seed(11).
```

`start/0` 会打印全部可用命令和当前位置。

## 5. 命令表

输入 Prolog 命令就是在执行操作：

```prolog
n.                    % 向北走
s.                    % 向南走
e.                    % 向东走
w.                    % 向西走
look.                 % 查看当前房间、出口和物品
map.                  % 查看 ASCII 地图和你的位置
take(Item).           % 拿起物品
drop(Item).           % 放下物品
use(Item).            % 使用物品
inventory.            % 查看背包和重量
status.               % 查看回合、警报和敌人阶段
wait.                 % 原地等待一回合
instructions.         % 重新显示命令说明
quit.                 % 结束当前会话
```

物品名称统一使用：

```text
access_card
uv_lamp
stabiliser
aurora_mask
override_chip
```

## 6. 回合机制

只有改变世界的命令消耗回合：

- 移动；
- 拿取；
- 放下；
- 使用物品；
- 等待。

`look`、`map`、`inventory`、`status`、`instructions` 不消耗回合。

每个成功动作之后，游戏依次执行：

1. 应用你的动作；
2. 扣除 1 个回合；
3. 可能触发一次随机事件；
4. 敌人执行一个经过验证的计划动作；
5. 检查胜负。

失败的动作不会扣回合，也不会推进敌人。

## 7. 备用电源与警报

### 备用电源

- 每局共 30 个有效行动回合；
- 回合归零且尚未胜利时，游戏失败。

### 警报

- 警报范围是 0 到 5；
- 打开 Archive、移动面具、用 UV Lamp 暴露芯片、接触 ARGUS 和随机灯光故障都会提高警报；
- 警报越高，ARGUS 越可能从巡逻转向追踪；
- 警报达到 4 且 ARGUS 与你在同一房间时，你会被捕获。

### 随机事件

灯光故障、传感器盲区和环境回声会随机出现。随机事件会影响过程，但不会单独决定胜负。使用 `start_with_seed(N)` 可以固定事件序列，便于演示和复现。

## 8. 背包与物品

背包上限是 5 点重量，不是 5 个格子。总重量由所持物品的重量求和得到，超重时无法拿起新物品。

| 物品 | 初始位置 | 重量 | 用途 |
|---|---|---:|---|
| Access Card | Security Office | 1 | 打开锁住的 Archive |
| UV Lamp | Restoration Lab | 1 | 在 Security Office 照出隐藏的 Override Chip |
| Stabiliser | Restoration Lab | 2 | 在 Archive 把面具安全入库，使用后消失 |
| Aurora Mask | West Gallery | 2 | 需要保护的最终目标 |
| Override Chip | Security Office | 0 | 恢复 ARGUS，使用后消失 |

物品规则：

- 每件物品同时只有一个持有者：在某个房间、在玩家身上，或在 Magpie 身上；
- 未使用 UV Lamp 前，Override Chip 不可见，也无法拿起；
- Magpie 抢走面具后，与她同房时输入 `take(aurora_mask).` 可以夺回；
- 面具存入 Archive 后无法再取出。

## 9. 两个智能对手

### Magpie

盗贼。目标是取得 Aurora Mask，然后从 Loading Bay 逃离。

她会：

- 搜索面具；
- 从房间拿走面具；
- 从玩家手中窃取面具；
- 带着面具逃向 Loading Bay。

### ARGUS

被篡改的安保 AI。它并不邪恶，而是在错误知识下执行看似正确的安保规则。

它会：

- 巡逻关键通道；
- 追踪玩家位置；
- 锁定 Archive；
- 在高警报时接近并捕获玩家。

Override Chip 生效后，ARGUS 恢复，不再执行敌对动作。

## 10. 四个敌人阶段

敌人的整体计划会随世界状态切换：

| 阶段 | 触发条件 | 敌人目标 |
|---|---|---|
| Search | 面具还在房间 | Magpie 找面具，ARGUS 巡逻和封锁 |
| Interdiction | 玩家持有面具 | ARGUS 追踪位置，Magpie 拦截窃取 |
| Recovery | Magpie 持有面具 | Magpie 逃向 Loading Bay，ARGUS 阻止玩家追击 |
| Endgame | 面具已入库但 ARGUS 未恢复 | 两人合力阻止玩家去 Security Office 完成最后一步 |

敌人的动作由外部 PDDL 规划器 Pyperplan 生成。玩家改变世界后，如果旧计划不再成立，游戏会重新规划；规划器无解或不可用时会使用合法的后备动作。

## 11. 胜负条件

### 胜利

```text
面具已安全存入 Archive 且 ARGUS 已恢复
```

对应代码中的：

```prolog
mask_saved.
argus_restored.
```

### 失败

以下任一情况发生：

- Magpie 带着面具到达 Loading Bay；
- 警报 ≥ 4 时 ARGUS 与玩家同房；
- 30 个回合耗尽。

进入终局后，世界不再改变。只允许查看、重新开始或退出。

## 12. 通关示例

使用固定种子：

```prolog
?- start_with_seed(11).
```

按顺序执行：

```prolog
n.
take(access_card).
use(access_card).
w.
take(uv_lamp).
take(stabiliser).
e.
use(uv_lamp).
take(override_chip).
use(override_chip).
drop(uv_lamp).
w.
s.
take(aurora_mask).
e.
e.
n.
use(stabiliser).
```

逐步解释：

1. 向北进入 Security Office，拿到 Access Card 并打开 Archive；
2. 向西进入 Restoration Lab，拿走 UV Lamp 和 Stabiliser；
3. 回 Security Office，用 UV Lamp 照出并取下 Override Chip；
4. 使用芯片提前恢复 ARGUS，避免后续被捕获；
5. 放下 UV Lamp 腾出重量；
6. 经 Restoration Lab 前往 West Gallery，拿起 Aurora Mask；
7. 如果 Magpie 先拿到面具，就在同房时输入 `take(aurora_mask).` 夺回；
8. 经 Atrium 和 East Gallery 从南侧进入 Archive；
9. 使用 Stabiliser 完成面具入库，达成胜利。

最终输出：

```text
The mask is safe and ARGUS is restored. You win!
```

## 13. 失败演示示例

### Magpie 逃跑

```prolog
?- start_with_seed(11).
?- forall(between(1, 24, _), wait).
```

玩家一直等待，Magpie 自行取得面具并逃到 Loading Bay，触发失败。看到 `You lose.` 后即可停止，不需要继续输入。

### ARGUS 捕获

```prolog
?- start_with_seed(1).
?- apply_effect(set_adversary_at(argus, atrium)).
?- apply_effect(set_player_at(atrium)).
?- apply_effect(add_alarm(4)).
?- wait.
```

玩家与 ARGUS 同房且警报达到 4，触发捕获失败。

### 电源耗尽

```prolog
?- start_with_seed(1).
?- debug_set_turn_left(1).
?- wait.
```

下一回合结束后备用电源归零，触发失败。

## 14. 游玩提示

- 先规划路线再行动，移动、拿取和等待都消耗回合；
- 背包只有 5 点重量，必要时要先放下用过的物品；
- 观察阶段名称和相邻房间的脚步声提示，判断敌人意图；
- 警报高时避免和 ARGUS 同房；
- 面具是敌人唯一争夺的物品，拿到后要尽快入库；
- 使用固定种子可以保证演示和 Transcript 可复现。

## 15. 常见问题

### 输入 `n.` 没反应

确认已输入 `start.` 或 `start_with_seed(N).`，并且提示符是 `?-`。

### 提示找不到 Pyperplan

检查 `planner_self_check.`。如果显示 `not detected`，安装 Pyperplan，或使用：

```prolog
?- set_planner_executable('/完整路径/pyperplan').
```

### 拿不起物品

查看背包总重量是否已满，或该物品是否还在别的房间、被隐藏或已被别人持有。

### Archive 进不去

需要先拿到 Access Card 并在 Security Office 或 Archive 内侧使用它开门。

### 游戏已经结束但还想继续

输入 `start.` 可以重新开始一局。
